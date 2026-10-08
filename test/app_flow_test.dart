import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myhero/application/session_controller.dart';
import 'package:myhero/data/ai_service.dart';
import 'package:myhero/data/repository.dart';
import 'package:myhero/data/reminders.dart';
import 'package:myhero/ui/home.dart';

void main() {
  testWidgets('full UI flow: capture, plan, complete, progress and undo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(414, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = SessionController(
      DemoRepository(),
      UnavailableAiService(),
      clock: () => DateTime(2026, 10, 2, 9),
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
    await tester.enterText(
      find.widgetWithText(TextField, 'Что нужно сделать?'),
      'Открыть конспект',
    );
    await tester.tap(find.byTooltip('Быстро добавить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Собрать план'));
    await tester.pumpAndSettle();
    expect(find.text('Когда сегодня есть время?'), findsOneWidget);
    await tester.tap(find.text('Продолжить к плану'));
    await tester.pumpAndSettle();
    expect(find.text('Открыть конспект'), findsOneWidget);
    await tester.tap(find.text('Подтвердить план'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(controller.progress.xp, 10);
    await tester.tap(find.text('Прогресс'));
    await tester.pumpAndSettle();
    expect(find.text('10 XP · 90 до следующего уровня'), findsOneWidget);
    await tester.tap(find.text('Сегодня'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(controller.progress.xp, 0);
    expect(controller.todayPlan!.originalTaskIds.length, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}

