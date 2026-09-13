import 'dart:math' as math;

import 'models.dart';

class PlanResult {
  const PlanResult(this.plan, this.unscheduled);
  final DayPlan plan;
  final List<HeroTask> unscheduled;
}

/// Deterministic, offline scheduling. Deadlines precede importance; a task is
/// placed whole in the first window it fits. Meetings may overlap each other.
/// Completed slots survive rebuilding and consume the daily effort budget.
class DayPlanner {
  const DayPlanner();
  static const breakMinutes = 5;

  PlanResult build({
    required AppData data,
    required DateTime date,
    required DateTime now,
    required int start,
    required int end,
    required int budget,
    bool gentle = false,
  }) {
    if (start < 0 || end > 1440 || start >= end || budget < 1 || budget > 480) {
      throw const FormatException('Проверь время и нагрузку дня');
    }
    final key = dayKey(date);
    if (key.compareTo(dayKey(now)) < 0) {
      throw const FormatException(
        'План можно собрать на сегодня или будущий день',
      );
    }
    final old = data.planFor(key);
    final completed = <PlanSlot>[
      for (final slot in old?.slots ?? <PlanSlot>[])
        if (data.taskById(slot.taskId)?.done == true) slot,
    ];
    final occupied = <({int start, int end})>[
      for (final block in data.blocks)
        if (block.date == key) (start: block.start, end: block.end),
      for (final slot in completed)
        (start: slot.start, end: slot.end + breakMinutes),
    ]..sort((a, b) => a.start.compareTo(b.start));
    var cursor = start;
    if (key == dayKey(now)) {
      final currentMinute =
          now.hour * 60 + now.minute + (now.second > 0 ? 1 : 0);
      cursor = math.max(cursor, ((currentMinute + 4) ~/ 5) * 5);
    }
    final windows = <({int start, int end})>[];
    for (final block in occupied) {
      if (block.end <= cursor || block.start >= end) continue;
      if (block.start > cursor) {
        windows.add((start: cursor, end: math.min(block.start, end)));
      }
      cursor = math.max(cursor, block.end);
    }
    if (cursor < end) windows.add((start: cursor, end: end));

    final reservedElsewhere = <String>{
      for (final plan in data.plans)
        if (plan.date != key && plan.date.compareTo(dayKey(now)) >= 0)
          for (final slot in plan.slots) slot.taskId,
    };
    final candidates =
        data.tasks
            .where(
              (t) =>
                  !t.archived && !t.done && !reservedElsewhere.contains(t.id),
            )
            .toList()
          ..sort((a, b) => _compare(a, b, key));
    final picked = <PlanSlot>[...completed];
    var remaining = math.max(
      0,
      budget - completed.fold<int>(0, (sum, s) => sum + s.end - s.start),
    );
    if (gentle) remaining = math.min(remaining, 45);
    var added = 0;
    for (final task in candidates) {
      if (task.minutes > remaining || (gentle && added >= 1)) continue;
      for (var i = 0; i < windows.length; i++) {
        final window = windows[i];
        if (window.end - window.start < task.minutes) continue;
        final finish = window.start + task.minutes;
        picked.add(PlanSlot(taskId: task.id, start: window.start, end: finish));
        windows[i] = (
          start: math.min(finish + breakMinutes, window.end),
          end: window.end,
        );
        remaining -= task.minutes;
        added++;
        break;
      }
    }
    picked.sort((a, b) => a.start.compareTo(b.start));
    final ids = picked.map((slot) => slot.taskId).toSet();
    return PlanResult(
      DayPlan(
        date: key,
        slots: picked,
        generatedAt: now,
        budget: budget,
        start: start,
        end: end,
        gentle: gentle,
      ),
      candidates.where((t) => !ids.contains(t.id)).toList(),
    );
  }

  int _compare(HeroTask a, HeroTask b, String date) {
    int urgency(HeroTask task) {
      if (task.dueDate == null) return 2;
      return task.dueDate!.compareTo(date) <= 0 ? 0 : 1;
    }

    var result = urgency(a).compareTo(urgency(b));
    if (result != 0) return result;
    result = b.priority.index.compareTo(a.priority.index);
    if (result != 0) return result;
    result = (a.dueDate ?? '9999').compareTo(b.dueDate ?? '9999');
    if (result != 0) return result;
    result = a.minutes.compareTo(b.minutes);
    if (result != 0) return result;
    result = a.createdAt.compareTo(b.createdAt);
    return result != 0 ? result : a.id.compareTo(b.id);
  }
}
