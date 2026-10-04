import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/domain/models.dart';
import 'package:myhero/domain/planner.dart';

void main() {
  final now = DateTime(2026, 10, 2, 9);
  HeroTask task(
    String id, {
    int? minutes = 20,
    int priority = 1,
    DateTime? deadline,
    int deferrals = 0,
    String? parent,
  }) => HeroTask(
    id: id,
    title: id,
    createdAt: now,
    minutes: minutes,
    priority: priority,
    deadline: deadline,
    deferrals: deferrals,
    parentId: parent,
  );
  PlanResult generate(
    List<HeroTask> tasks, {
    List<FreeWindow> windows = const [FreeWindow(540, 600)],
    DayPlan? previous,
    bool recovery = false,
    Set<String> done = const {},
  }) => const DayPlanner().generate(
    now: now,
    tasks: tasks,
    windows: windows,
    previous: previous,
    recovery: recovery,
    doneIds: done,
  );

  test(
    'empty inbox produces an empty plan',
    () => expect(generate([]).plan.blocks, isEmpty),
  );
  test('20 percent reserve prevents overload', () {
    final result = generate([task('a'), task('b'), task('c')]);
    expect(result.plan.blocks.map((b) => b.taskId), ['a', 'b']);
    expect(result.unscheduled.keys, contains('c'));
    expect(DayPlanner.overlaps(result.plan.blocks), isFalse);
  });
  test('deadline, priority, deferrals then creation determine order', () {
    final result = generate(
      [
        task('ordinary'),
        task('important', priority: 2),
        task('postponed', priority: 2, deferrals: 3),
        task('today', deadline: dayStart(now)),
        task('overdue', deadline: DateTime(2026, 10, 1)),
      ],
      windows: [const FreeWindow(540, 900)],
    );
    expect(result.plan.blocks.map((b) => b.taskId), [
      'overdue',
      'today',
      'postponed',
      'important',
      'ordinary',
    ]);
  });
  test(
    'unknown duration is 25 minutes',
    () => expect(
      generate([task('a', minutes: null)]).plan.blocks.single.minutes,
      25,
    ),
  );
  test('pinned tasks count against the same 80 percent capacity', () {
    final previous = DayPlan(
      date: dayKey(now),
      blocks: [
        PlanBlock(
          taskId: 'pinned',
          start: now,
          end: now.add(const Duration(minutes: 40)),
          pinned: true,
        ),
      ],
    );
    final result = generate(
      [task('pinned', minutes: 40), task('additional', minutes: 45)],
      windows: [const FreeWindow(540, 640)],
      previous: previous,
    );
    expect(result.plan.blocks.map((b) => b.taskId), ['pinned']);
    expect(result.unscheduled['additional'], isNotNull);
  });
  test('long task remains visible with a reason', () {
    final result = generate([
      task('a', minutes: 90, deadline: DateTime(2026, 10, 1)),
    ]);
    expect(result.plan.blocks, isEmpty);
    expect(result.unscheduled['a'], isNotEmpty);
  });
  test('overlapping windows are merged rather than double-counted', () {
    final result = generate(
      [task('a', minutes: 30), task('b', minutes: 30)],
      windows: [const FreeWindow(540, 600), const FreeWindow(560, 600)],
    );
    expect(result.plan.blocks.length, 1);
  });
  test('task is not split across gaps', () {
    final result = generate(
      [task('a', minutes: 35)],
      windows: [const FreeWindow(540, 570), const FreeWindow(600, 630)],
    );
    expect(result.plan.blocks, isEmpty);
    expect(result.unscheduled['a'], contains('непрерывного'));
  });
  test('pinned and completed blocks are retained exactly', () {
    final pinned = PlanBlock(
      taskId: 'pinned',
      start: now.add(const Duration(minutes: 30)),
      end: now.add(const Duration(minutes: 50)),
      pinned: true,
    );
    final completed = PlanBlock(
      taskId: 'done',
      start: now.subtract(const Duration(hours: 1)),
      end: now.subtract(const Duration(minutes: 40)),
    );
    final previous = DayPlan(
      date: dayKey(now),
      blocks: [completed, pinned],
      originalTaskIds: ['done', 'pinned'],
      confirmed: true,
    );
    final result = generate(
      [task('new'), task('pinned'), task('done')],
      previous: previous,
      done: {'done'},
    );
    expect(result.plan.blocks, containsAll([pinned, completed]));
    expect(result.plan.originalTaskIds, ['done', 'pinned']);
    expect(DayPlanner.overlaps(result.plan.blocks), isFalse);
  });
  test('expired pinned block never creates a negative or past slot', () {
    final previous = DayPlan(
      date: dayKey(now),
      blocks: [
        PlanBlock(
          taskId: 'past',
          start: DateTime(2026, 10, 2, 7),
          end: DateTime(2026, 10, 2, 8),
          pinned: true,
        ),
      ],
    );
    final result = generate([task('a')], previous: previous);
    expect(result.plan.blocks.last.start.isBefore(now), isFalse);
  });
  test('recovery adds at most one fitting task', () {
    final result = generate([
      task('tooLong', minutes: 90),
      task('small', minutes: 5),
      task('other'),
    ], recovery: true);
    expect(result.plan.blocks.map((b) => b.taskId), ['small']);
  });
  test('parents, archived tasks and future habit occurrences are excluded', () {
    final result = generate([
      task('parent'),
      task('child', parent: 'parent'),
      task('archive').change({'archived': true}),
      task('future').change({'occurrenceDate': '2026-10-03'}),
    ]);
    expect(result.plan.blocks.map((b) => b.taskId), ['child']);
  });
  test(
    'nothing is scheduled after all windows end',
    () => expect(
      generate([task('a')], windows: [const FreeWindow(400, 500)]).plan.blocks,
      isEmpty,
    ),
  );
  test('recurrence is deterministic per local date and avoids duplicates', () {
    final template = task('habit').change({
      'repeatDays': [5, 6],
    });
    final first = occurrencesFor(now, [template]);
    expect(first.single.id, 'habit_2026-10-02');
    expect(
      occurrencesFor(now.add(const Duration(hours: 10)), [template, ...first]),
      isEmpty,
    );
    expect(
      occurrencesFor(DateTime(2026, 10, 3), [template, ...first]).single.id,
      'habit_2026-10-03',
    );
    expect(occurrencesFor(DateTime(2026, 10, 4), [template]), isEmpty);
  });
  test('recurrence does not backfill dates before creation', () {
    final template = task('habit').change({
      'repeatDays': [4, 5],
    });
    expect(occurrencesFor(DateTime(2026, 10, 1), [template]), isEmpty);
  });
  test('XP is idempotent and undo removes the reward', () {
    final completion = Completion(taskId: 'a', day: dayKey(now), at: now);
    expect(ProgressStats([completion, completion], now).xp, 10);
    expect(
      ProgressStats([
        completion,
        Completion(taskId: 'a', day: dayKey(now), at: now, active: false),
      ], now).xp,
      0,
    );
    expect(
      ProgressStats([
        Completion(
          taskId: 'parent',
          day: dayKey(now),
          at: now,
          rewarded: false,
        ),
      ], now).xp,
      0,
    );
  });
  test('streak gap keeps best streak and accumulated XP', () {
    final records = [
      for (final date in [DateTime(2026, 9, 28), DateTime(2026, 9, 29), now])
        Completion(taskId: dayKey(date), day: dayKey(date), at: date),
    ];
    final stats = ProgressStats(records, now);
    expect(stats.xp, 30);
    expect(stats.currentStreak, 1);
    expect(stats.bestStreak, 2);
  });
  test('yesterday streak is still alive before today completion', () {
    final yesterday = DateTime(2026, 10, 1);
    expect(
      ProgressStats([
        Completion(taskId: 'a', day: dayKey(yesterday), at: yesterday),
      ], now).currentStreak,
      1,
    );
  });
  test('quiet hours support midnight and disabled interval', () {
    expect(isQuiet(23 * 60, const UserSettings()), isTrue);
    expect(isQuiet(7 * 60, const UserSettings()), isTrue);
    expect(isQuiet(12 * 60, const UserSettings()), isFalse);
    expect(isQuiet(0, const UserSettings(quietStart: 0, quietEnd: 0)), isFalse);
  });
  test('task and plan serialization preserves nullable and date fields', () {
    final original = task('a', minutes: null, deadline: now);
    expect(HeroTask.fromJson(original.toJson()).toJson(), original.toJson());
    final plan = generate([original]).plan;
    expect(DayPlan.fromJson(plan.toJson()).toJson(), plan.toJson());
  });
}
