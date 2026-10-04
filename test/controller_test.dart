import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myhero/application/session_controller.dart';
import 'package:myhero/data/ai_service.dart';
import 'package:myhero/data/repository.dart';
import 'package:myhero/domain/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 5));
  final now = DateTime(2026, 10, 2, 9);
  late SessionController controller;
  setUp(() async {
    controller = SessionController(
      DemoRepository(),
      UnavailableAiService(),
      clock: () => now,
    );
    await tick();
  });
  tearDown(() => controller.dispose());

  test('capture, plan, complete, undo preserves baseline', () async {
    final task = controller.newTask('Подготовить отчёт');
    await controller.saveTask(task);
    await tick();
    await controller.confirm(controller.preview().plan);
    await tick();
    expect(controller.todayPlan!.originalTaskIds, [task.id]);
    await controller.toggleDone(task.id);
    await tick();
    expect(controller.progress.xp, 10);
    await controller.toggleDone(task.id);
    await tick();
    expect(controller.progress.xp, 0);
    await controller.archive(task);
    await tick();
    expect(controller.todayPlan!.originalTaskIds, [task.id]);
    expect(controller.todayPlan!.blocks, isEmpty);
  });
  test('decomposition removes parent reward and schedules children', () async {
    final parent = controller.newTask('Курсовая');
    await controller.saveTask(parent);
    await tick();
    await controller.confirm(controller.preview().plan);
    await tick();
    await controller.toggleDone(parent.id);
    await tick();
    await controller.addSteps(parent, [
      const MicroStep('Собрать материалы', 10),
    ], fromAi: false);
    await tick();
    expect(controller.progress.xp, 0);
    expect(controller.todayPlan!.blocks, isEmpty);
    expect(controller.preview().plan.blocks.single.taskId, isNot(parent.id));
  });
  test('stale plan from a previous day cannot be confirmed', () async {
    await expectLater(
      controller.confirm(const DayPlan(date: '2026-10-01', blocks: [])),
      throwsStateError,
    );
  });
  test('quick capture rejects overlong titles before persistence', () async {
    await expectLater(
      controller.saveTask(controller.newTask('x' * 201)),
      throwsStateError,
    );
    expect(controller.snapshot.tasks, isEmpty);
  });
  test('task outside confirmed plan cannot earn XP', () async {
    final task = controller.newTask('Не запланировано');
    await controller.saveTask(task);
    await tick();
    await controller.toggleDone(task.id);
    await tick();
    expect(controller.progress.xp, 0);
  });
  test('overlapping manual move is rejected', () async {
    for (final name in ['А', 'Б']) {
      await controller.saveTask(controller.newTask(name));
    }
    await tick();
    await controller.confirm(controller.preview().plan);
    await tick();
    final blocks = controller.todayPlan!.blocks;
    await expectLater(
      controller.moveBlock(blocks[1], blocks[0].start),
      throwsStateError,
    );
  });
  test('repeat creation can run repeatedly without duplicates', () async {
    await controller.saveTask(
      controller.newTask('Чтение').change({
        'repeatDays': [5],
      }),
    );
    await tick();
    await controller.materialize();
    await tick();
    await controller.materialize();
    await tick();
    expect(controller.snapshot.tasks.where((t) => t.ruleId != null).length, 1);
  });
  test('demo survives repository reopening', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await DemoRepository.open();
    final task = controller.newTask('Сохранено');
    await first.write([Mutation('tasks', task.id, task.toJson())]);
    await first.dispose();
    final second = await DemoRepository.open();
    expect((await second.watch().first).tasks.single.title, 'Сохранено');
    await second.dispose();
  });
}
