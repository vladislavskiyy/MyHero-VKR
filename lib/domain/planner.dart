import 'models.dart';

class PlanResult {
  const PlanResult(this.plan, this.unscheduled);
  final DayPlan plan;
  final Map<String, String> unscheduled;
}

class DayPlanner {
  const DayPlanner();

  PlanResult generate({
    required DateTime now,
    required List<HeroTask> tasks,
    required List<FreeWindow> windows,
    Set<String> doneIds = const {},
    DayPlan? previous,
    bool recovery = false,
  }) {
    final date = dayKey(now);
    final parents = tasks
        .where((t) => t.parentId != null)
        .map((t) => t.parentId)
        .toSet();
    final preserved =
        previous?.blocks
            .where((b) => b.pinned || doneIds.contains(b.taskId))
            .toList() ??
        <PlanBlock>[];
    final preservedIds = preserved.map((b) => b.taskId).toSet();
    final candidates = tasks
        .where(
          (t) =>
              !t.archived &&
              !t.isTemplate &&
              !doneIds.contains(t.id) &&
              !preservedIds.contains(t.id) &&
              !parents.contains(t.id) &&
              (t.occurrenceDate == null || t.occurrenceDate == date),
        )
        .toList();
    candidates.sort((a, b) {
      if (recovery) {
        final aSmall = a.estimatedMinutes <= 10;
        final bSmall = b.estimatedMinutes <= 10;
        if (aSmall != bSmall) return aSmall ? -1 : 1;
      }
      final aOverdue =
          a.deadline != null && a.deadline!.isBefore(dayStart(now));
      final bOverdue =
          b.deadline != null && b.deadline!.isBefore(dayStart(now));
      if (aOverdue != bOverdue) return aOverdue ? -1 : 1;
      final deadline = (a.deadline ?? DateTime(9999)).compareTo(
        b.deadline ?? DateTime(9999),
      );
      if (deadline != 0) return deadline;
      final priority = b.priority.compareTo(a.priority);
      if (priority != 0) return priority;
      final deferrals = b.deferrals.compareTo(a.deferrals);
      if (deferrals != 0) return deferrals;
      final created = a.createdAt.compareTo(b.createdAt);
      return created != 0 ? created : a.id.compareTo(b.id);
    });
    // Merge windows before reserving capacity; overlapping windows never create extra time.
    final sorted =
        windows
            .where((w) => w.start >= 0 && w.end <= 1440 && w.end > w.start)
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final merged = <FreeWindow>[];
    for (final w in sorted) {
      if (merged.isNotEmpty && w.start <= merged.last.end) {
        final last = merged.removeLast();
        merged.add(FreeWindow(last.start, w.end > last.end ? w.end : last.end));
      } else {
        merged.add(w);
      }
    }
    final free = <(DateTime, DateTime)>[];
    var availableMinutes = 0;
    for (final w in merged) {
      final from = dayAt(now, w.start);
      final until = dayAt(now, w.end);
      var cursor = from.isBefore(now)
          ? DateTime.fromMillisecondsSinceEpoch(
              ((now.millisecondsSinceEpoch + 59999) ~/ 60000) * 60000,
            )
          : from;
      if (!cursor.isBefore(until)) continue;
      availableMinutes += until.difference(cursor).inMinutes;
      final occupied =
          preserved
              .where((b) => b.end.isAfter(cursor) && b.start.isBefore(until))
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      for (final b in occupied) {
        if (b.start.isAfter(cursor)) free.add((cursor, b.start));
        if (b.end.isAfter(cursor)) cursor = b.end;
      }
      if (cursor.isBefore(until)) free.add((cursor, until));
    }
    final freeMinutes = free.fold<int>(
      0,
      (sum, slot) => sum + slot.$2.difference(slot.$1).inMinutes,
    );
    final occupiedMinutes = availableMinutes - freeMinutes;
    // Pinned blocks consume the same 80% capacity as newly placed tasks.
    // Reserving only 20% of the gaps would gradually overfill a rebuilt day.
    var budget = ((availableMinutes * .8).floor() - occupiedMinutes).clamp(
      0,
      freeMinutes,
    );
    final blocks = [...preserved];
    final reasons = <String, String>{};
    var added = 0;
    for (final task in candidates) {
      final minutes = task.estimatedMinutes;
      if (recovery && added > 0) {
        reasons[task.id] = 'Оставили вне минимального плана';
        continue;
      }
      var placed = false;
      if (minutes <= budget) {
        for (var i = 0; i < free.length; i++) {
          final slot = free[i];
          if (slot.$2.difference(slot.$1).inMinutes >= minutes) {
            final end = slot.$1.add(Duration(minutes: minutes));
            blocks.add(PlanBlock(taskId: task.id, start: slot.$1, end: end));
            free[i] = (end, slot.$2);
            budget -= minutes;
            added++;
            placed = true;
            break;
          }
        }
      }
      if (!placed) {
        reasons[task.id] = minutes > budget
            ? 'Не хватает времени с учётом резерва 20%'
            : 'Нет непрерывного окна на $minutes мин';
      }
    }
    blocks.sort((a, b) => a.start.compareTo(b.start));
    return PlanResult(
      DayPlan(
        date: date,
        blocks: blocks,
        version: (previous?.version ?? 0) + 1,
        originalTaskIds: previous?.originalTaskIds ?? [],
        recovery: recovery,
      ),
      reasons,
    );
  }

  static bool overlaps(List<PlanBlock> blocks) {
    final ordered = [...blocks]..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 1; i < ordered.length; i++) {
      if (ordered[i].start.isBefore(ordered[i - 1].end)) return true;
    }
    return false;
  }
}

List<HeroTask> occurrencesFor(DateTime day, List<HeroTask> tasks) {
  final existing = tasks.map((t) => t.id).toSet();
  final date = dayKey(day);
  return tasks
      .where(
        (t) =>
            t.isTemplate &&
            !t.archived &&
            t.repeatDays.contains(day.weekday) &&
            !dayStart(day).isBefore(dayStart(t.createdAt)),
      )
      .map(
        (template) => HeroTask(
          id: '${template.id}_$date',
          title: template.title,
          createdAt: dayStart(day),
          category: template.category,
          minutes: template.minutes,
          priority: template.priority,
          deadline: dayStart(day),
          occurrenceDate: date,
          ruleId: template.id,
        ),
      )
      .where((t) => !existing.contains(t.id))
      .toList();
}

class ProgressStats {
  ProgressStats(List<Completion> completions, DateTime now) {
    final unique = {for (final c in completions) c.taskId: c};
    final active = unique.values.where((c) => c.active && c.rewarded).toList();
    xp = active.length * 10;
    level = xp ~/ 100 + 1;
    final days = active.map((c) => c.day).toSet();
    var cursor = dayStart(now);
    if (!days.contains(dayKey(cursor))) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    while (days.contains(dayKey(cursor))) {
      currentStreak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    final ordered = days.toList()..sort();
    var run = 0;
    DateTime? prev;
    for (final day in ordered) {
      final date = DateTime.parse(day);
      run =
          prev != null &&
              dayKey(DateTime(prev.year, prev.month, prev.day + 1)) == day
          ? run + 1
          : 1;
      if (run > bestStreak) bestStreak = run;
      prev = date;
    }
  }
  int xp = 0, level = 1, currentStreak = 0, bestStreak = 0;
}

bool isQuiet(int minute, UserSettings settings) =>
    settings.quietStart == settings.quietEnd
    ? false
    : settings.quietStart < settings.quietEnd
    ? minute >= settings.quietStart && minute < settings.quietEnd
    : minute >= settings.quietStart || minute < settings.quietEnd;
