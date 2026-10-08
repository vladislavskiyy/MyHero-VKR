import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/application/session_controller.dart';
import 'package:myhero/data/ai_service.dart';
import 'package:myhero/data/reminders.dart';
import 'package:myhero/data/repository.dart';
import 'package:myhero/ui/home.dart';

Future<SessionController> openEvening(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(414, 920));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final controller = SessionController(
    DemoRepository(),
    UnavailableAiService(),
    clock: () => DateTime(2026, 10, 8, 22, 15, 30),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWithValue(controller)],
      child: MaterialApp(
        home: ListenableBuilder(
          listenable: controller,
          builder: (_, _) =>
              HomeScreen(demo: true, reminders: ReminderService()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await controller.saveTask(controller.newTask('Купить продукты'));
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  await tester.tap(find.text('Собрать план'));
  await tester.pumpAndSettle();
  return controller;
}

Future<void> continueToPlan(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Продолжить к плану'));
  await tester.tap(find.text('Продолжить к плану'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('expired default windows require an explicit evening choice', (
    tester,
  ) async {
    final controller = await openEvening(tester);
    expect(find.text('Когда сегодня есть время?'), findsOneWidget);
    expect(find.textContaining('уже закончились'), findsOneWidget);
    expect(find.text('Показывать XP и уровни'), findsNothing);
    await continueToPlan(tester);
    expect(controller.todayPlan, isNull);
    expect(find.text('Ваш выполнимый день'), findsNothing);
    expect(find.textContaining('позже текущего'), findsOneWidget);

    await tester.ensureVisible(find.text('Я свободен ближайший час'));
    await tester.tap(find.text('Я свободен ближайший час'));
    await tester.pumpAndSettle();
    expect(find.text('22:16'), findsOneWidget);
    expect(find.text('23:16'), findsOneWidget);
    await continueToPlan(tester);
    expect(find.text('Ваш выполнимый день'), findsOneWidget);
    expect(controller.todayPlan, isNull); // Preview still needs confirmation.
    await tester.tap(find.text('Подтвердить план'));
    await tester.pumpAndSettle();
    expect(
      controller.todayPlan!.blocks.single.start,
      DateTime(2026, 10, 8, 22, 16),
    );
    expect(controller.snapshot.settings.windows.single.start, 22 * 60 + 16);

    await tester.ensureVisible(find.text('Пересобрать план'));
    await tester.tap(find.text('Пересобрать план'));
    await tester.pumpAndSettle();
    expect(find.text('Когда сегодня есть время?'), findsNothing);
    expect(find.text('Ваш выполнимый день'), findsOneWidget);
  });

  testWidgets('back discards edited windows and does not generate a plan', (
    tester,
  ) async {
    final controller = await openEvening(tester);
    final original = controller.snapshot.settings.toJson();
    await tester.tap(find.text('Я свободен ближайший час'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(controller.snapshot.settings.toJson(), original);
    expect(controller.todayPlan, isNull);
    expect(find.text('Ваш выполнимый день'), findsNothing);
  });

  testWidgets('removing all windows keeps the user on the time editor', (
    tester,
  ) async {
    final controller = await openEvening(tester);
    await tester.tap(find.byTooltip('Удалить окно').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Удалить окно').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Свободное время не указано. Добавьте окно на сегодня.'),
      findsOneWidget,
    );
    await continueToPlan(tester);
    expect(find.text('Когда сегодня есть время?'), findsOneWidget);
    expect(controller.snapshot.settings.windows.length, 2);
    expect(controller.todayPlan, isNull);
  });
}
