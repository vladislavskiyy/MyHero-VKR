import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/domain/models.dart';
import 'package:myhero/domain/planner.dart';

void main() {
  final now = DateTime(2026, 9, 11, 9);
  const planner = DayPlanner();
  HeroTask task(
    String id,
    int minutes, {
    TaskPriority priority = TaskPriority.normal,
    String? due,
    DateTime? completed,
  }) => HeroTask(
    id: id,
    title: id,
    createdAt: now,
    minutes: minutes,
    priority: priority,
    dueDate: due,
    completedAt: completed,
  );

  test('urgent work precedes high priority non-urgent work', () {
    final result = planner.build(
      data: AppData(
        tasks: [
          task('later', 30, priority: TaskPriority.high),
          task('urgent', 30, due: '2026-09-11'),
        ],
      ),
      date: now,
      now: now,
      start: 540,
      end: 660,
      budget: 30,
    );
    expect(result.plan.slots.single.taskId, 'urgent');
    expect(result.unscheduled.single.id, 'later');
  });

  test('overlapping meetings are merged and tasks do not cross them', () {
    final data = AppData(
      tasks: [task('long', 45), task('short', 20), task('last', 20)],
      blocks: [
        BusyBlock(
          id: '1',
          date: '2026-09-11',
          title: 'Class',
          start: 560,
          end: 600,
        ),
        BusyBlock(
          id: '2',
          date: '2026-09-11',
          title: 'Meeting',
          start: 590,
          end: 620,
        ),
      ],
    );
    final result = planner.build(
      data: data,
      date: now,
      now: now,
      start: 540,
      end: 700,
      budget: 90,
    );
    for (final slot in result.plan.slots) {
      expect(
        data.blocks.any((b) => slot.start < b.end && slot.end > b.start),
        isFalse,
      );
      expect(slot.end - slot.start, data.taskById(slot.taskId)!.minutes);
    }
    expect(
      result.plan.slots.map((s) => s.taskId).toSet().length,
      result.plan.slots.length,
    );
    expect(
      result.plan.slots.fold<int>(0, (sum, s) => sum + s.end - s.start),
      lessThanOrEqualTo(90),
    );
  });

  test('breaks fit in the window and exact-fit final task is allowed', () {
    final result = planner.build(
      data: AppData(tasks: [task('a', 25), task('b', 25), task('c', 25)]),
      date: now,
      now: now,
      start: 540,
      end: 595,
      budget: 100,
    );
    expect(result.plan.slots.length, 2);
    expect(result.plan.slots.last.end, 595);
    expect(result.plan.slots.last.start - result.plan.slots.first.end, 5);
  });

  test('today starts in the future, not in an elapsed slot', () {
    final late = DateTime(2026, 9, 11, 15, 12);
    final result = planner.build(
      data: AppData(tasks: [task('a', 25)]),
      date: late,
      now: late,
      start: 540,
      end: 1260,
      budget: 120,
    );
    expect(result.plan.slots.single.start, 915);
  });

  test('gentle plan selects at most one task of at most 45 minutes', () {
    final result = planner.build(
      data: AppData(
        tasks: [
          task('big', 90, priority: TaskPriority.high),
          task('small', 15),
          task('other', 20),
        ],
      ),
      date: now,
      now: now,
      start: 540,
      end: 1260,
      budget: 120,
      gentle: true,
    );
    expect(result.plan.slots.length, 1);
    expect(result.plan.slots.single.taskId, 'small');
    expect(result.unscheduled.length, 2);
  });

  test('rebuild preserves completed work and subtracts it from day budget', () {
    final data = AppData(
      tasks: [
        task('done', 30, completed: now),
        task('pending', 30),
      ],
      plans: [
        DayPlan(
          date: '2026-09-11',
          slots: const [PlanSlot(taskId: 'done', start: 540, end: 570)],
          generatedAt: now,
          budget: 30,
          start: 540,
          end: 1260,
        ),
      ],
    );
    final result = planner.build(
      data: data,
      date: now,
      now: now,
      start: 540,
      end: 1260,
      budget: 30,
    );
    expect(result.plan.slots.length, 1);
    expect(result.plan.slots.single.taskId, 'done');
    expect(result.unscheduled.single.id, 'pending');
  });

  test('tasks reserved for another future day are not scheduled twice', () {
    final data = AppData(
      tasks: [task('reserved', 25), task('free', 25)],
      plans: [
        DayPlan(
          date: '2026-09-12',
          slots: const [PlanSlot(taskId: 'reserved', start: 540, end: 565)],
          generatedAt: now,
          budget: 60,
          start: 540,
          end: 1260,
        ),
      ],
    );
    final result = planner.build(
      data: data,
      date: now,
      now: now,
      start: 540,
      end: 1260,
      budget: 60,
    );
    expect(result.plan.slots.map((s) => s.taskId), ['free']);
  });

  test(
    'empty and fully occupied days yield an empty plan without losing tasks',
    () {
      final data = AppData(
        tasks: [task('a', 25)],
        blocks: [
          BusyBlock(
            id: 'busy',
            date: '2026-09-11',
            title: 'Busy',
            start: 540,
            end: 1260,
          ),
        ],
      );
      final result = planner.build(
        data: data,
        date: now,
        now: now,
        start: 540,
        end: 1260,
        budget: 120,
      );
      expect(result.plan.slots, isEmpty);
      expect(result.unscheduled.single.id, 'a');
      expect(
        planner
            .build(
              data: const AppData(),
              date: now,
              now: now,
              start: 540,
              end: 1260,
              budget: 120,
            )
            .plan
            .slots,
        isEmpty,
      );
    },
  );

  test('past dates and reversed windows are rejected', () {
    expect(
      () => planner.build(
        data: const AppData(),
        date: DateTime(2026, 9, 10),
        now: now,
        start: 540,
        end: 1260,
        budget: 120,
      ),
      throwsFormatException,
    );
    expect(
      () => planner.build(
        data: const AppData(),
        date: now,
        now: now,
        start: 700,
        end: 540,
        budget: 120,
      ),
      throwsFormatException,
    );
  });
}
