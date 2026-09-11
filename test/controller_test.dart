import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/controller.dart';
import 'package:myhero/data/store.dart';
import 'package:myhero/domain/models.dart';

class FailingStore extends MemoryAppStore {
  bool fail = true;
  @override
  Future<void> write(AppData data) async {
    if (fail) throw StateError('disk full');
    await super.write(data);
  }
}

void main() {
  final now = DateTime(2026, 9, 11, 9);
  HeroController controller([AppStore? store]) =>
      HeroController(store: store ?? MemoryAppStore(), clock: () => now);

  test('rapid additions are serialized and all survive reopening', () async {
    final store = MemoryAppStore();
    final c = controller(store);
    await Future.wait([
      c.addQuickTasks('One'),
      c.addQuickTasks('Two'),
      c.addQuickTasks('Three'),
    ]);
    final reopened = HeroController(
      store: store,
      initial: await store.read(),
      clock: () => now,
    );
    expect(reopened.data.tasks.map((t) => t.title), ['One', 'Two', 'Three']);
    expect(reopened.data.tasks.map((t) => t.id).toSet().length, 3);
  });

  test('completing twice cannot farm XP and undo reverses the award', () async {
    final c = controller();
    await c.addQuickTasks('One');
    await c.buildPlan(date: now, start: 540, end: 1260, budget: 120);
    final id = c.data.tasks.single.id;
    await Future.wait([c.completeTask(id, true), c.completeTask(id, true)]);
    expect(c.data.totalXp, 30);
    await c.completeTask(id, false);
    expect(c.data.totalXp, 0);
    await c.completeTask(id, true);
    expect(c.data.totalXp, 30);
    await c.archiveTask(id);
    expect(c.data.totalXp, 30);
  });

  test('inbox-only completions do not get plan XP', () async {
    final c = controller();
    await c.addQuickTasks('Unscheduled');
    await c.completeTask(c.data.tasks.single.id, true);
    expect(c.data.totalXp, 0);
    expect(c.data.activeDays, {'2026-09-11'});
  });

  test(
    'habit reward is unique per local day and rolls over at midnight',
    () async {
      var clock = now;
      final c = HeroController(store: MemoryAppStore(), clock: () => clock);
      await c.addHabit('Read', LifeArea.personal);
      final id = c.data.habits.single.id;
      await c.completeHabit(id, true);
      await c.completeHabit(id, true);
      expect(c.data.totalXp, 10);
      clock = DateTime(2026, 9, 12, 0, 1);
      await c.completeHabit(id, true);
      expect(c.data.totalXp, 20);
      await c.completeHabit(id, false);
      expect(c.data.totalXp, 10);
    },
  );

  test('failed writes retain committed UI state and queue recovers', () async {
    final store = FailingStore();
    final c = controller(store);
    expect(await c.addQuickTasks('Lost?'), isFalse);
    expect(c.data.tasks, isEmpty);
    expect(c.error, isNotNull);
    store.fail = false;
    expect(await c.addQuickTasks('Saved'), isTrue);
    expect(c.data.tasks.single.title, 'Saved');
    expect(c.error, isNull);
  });

  test('editing task duration releases its pending reservation', () async {
    final c = controller();
    await c.addQuickTasks('One');
    await c.buildPlan(date: now, start: 540, end: 1260, budget: 120);
    await c.saveTask(c.data.tasks.single.copyWith(minutes: 90));
    expect(c.data.plans.single.slots, isEmpty);
    expect(c.data.tasks.single.minutes, 90);
  });

  test(
    'adding a meeting invalidates pending plan but preserves completed work',
    () async {
      final c = controller();
      await c.addQuickTasks('One\nTwo');
      await c.buildPlan(date: now, start: 540, end: 1260, budget: 120);
      final first = c.data.plans.single.slots.first.taskId;
      await c.completeTask(first, true);
      await c.addBlock(
        BusyBlock(
          id: '1',
          date: '2026-09-11',
          title: 'Meeting',
          start: 600,
          end: 660,
        ),
      );
      expect(c.data.plans.single.slots.single.taskId, first);
      expect(c.data.tasks.length, 2);
      expect(c.data.totalXp, 30);
    },
  );

  test(
    'profile round trip retains checklist, deadline, XP and archive',
    () async {
      final c = controller();
      await c.onboard(
        name: 'Владислав',
        budget: 120,
        gamification: false,
        examples: true,
      );
      await c.completeStep(c.data.tasks.first.id, 0, true);
      await c.archiveTask(c.data.tasks.last.id);
      final restored = AppData.decode(c.data.encode());
      expect(restored.toJson(), c.data.toJson());
      expect(restored.tasks.first.steps.first.done, isTrue);
      expect(restored.gamification, isFalse);
      expect(
        () => AppData.decode('{"schemaVersion":999}'),
        throwsFormatException,
      );
    },
  );

  test('streak handles yesterday, month boundaries and missed days', () {
    expect(
      currentStreak({'2026-08-31', '2026-09-01'}, DateTime(2026, 9, 2)),
      2,
    );
    expect(
      currentStreak({'2026-08-31', '2026-09-01'}, DateTime(2026, 9, 3)),
      0,
    );
    expect(currentStreak({}, now), 0);
  });
}
