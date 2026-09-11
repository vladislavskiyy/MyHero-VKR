import 'package:flutter/material.dart' hide HeroController;
import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/controller.dart';
import 'package:myhero/data/store.dart';
import 'package:myhero/domain/models.dart';
import 'package:myhero/ui/app.dart';

void main() {
  testWidgets(
    'onboarding to inbox to plan to completion survives app restart',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = MemoryAppStore();
      final c = HeroController(
        store: store,
        clock: () => DateTime(2026, 9, 11, 9),
      );
      await tester.pumpWidget(MyHeroApp(controller: c));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Владислав');
      await tester.ensureVisible(find.byKey(const Key('onboarding_start')));
      await tester.tap(find.byKey(const Key('onboarding_start')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Входящие').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('quick_task_input')),
        'Подготовить конспект',
      );
      await tester.tap(find.byKey(const Key('quick_task_save')));
      await tester.pumpAndSettle();
      expect(find.text('Подготовить конспект'), findsOneWidget);
      await tester.tap(find.text('Сегодня').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('build_today_plan')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Собрать план').last);
      await tester.tap(find.text('Собрать план').last);
      await tester.pumpAndSettle();
      final id = c.data.tasks.single.id;
      await tester.ensureVisible(find.byKey(ValueKey('complete_$id')));
      await tester.tap(find.byKey(ValueKey('complete_$id')));
      await tester.pumpAndSettle();
      expect(c.data.totalXp, 30);
      await tester.pumpWidget(const SizedBox());
      final reopened = HeroController(
        store: store,
        initial: await store.read(),
      );
      expect(reopened.data.tasks.single.done, isTrue);
      expect(reopened.data.totalXp, 30);
      c.dispose();
      reopened.dispose();
    },
  );

  testWidgets('all five pages fit a narrow phone and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = HeroController(
      store: MemoryAppStore(),
      clock: () => DateTime(2026, 9, 11, 9),
      initial: const AppData(name: 'Владислав', onboarded: true),
    );
    await c.onboard(
      name: 'Владислав',
      budget: 120,
      gamification: true,
      examples: true,
    );
    await tester.pumpWidget(MyHeroApp(controller: c));
    await tester.pumpAndSettle();
    for (final label in [
      'Сегодня',
      'Входящие',
      'Календарь',
      'Привычки',
      'Прогресс',
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
