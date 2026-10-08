import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:myhero/application/session_controller.dart';
import 'package:myhero/data/ai_service.dart';
import 'package:myhero/data/repository.dart';
import 'package:myhero/data/reminders.dart';
import 'package:myhero/ui/home.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('inbox to confirmed plan to XP to undo', (tester) async {
    final controller = SessionController(
      DemoRepository(),
      UnavailableAiService(),
      clock: () => DateTime(2026, 10, 2, 9),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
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
    await tester.tap(find.text('Подтвердить план'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(Checkbox), 250);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(controller.progress.xp, 10);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(controller.progress.xp, 0);
    expect(controller.todayPlan!.originalTaskIds.length, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}

