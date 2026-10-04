import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myhero/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('capture task, inspect inbox and progress, save settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(414, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: MyHeroApp()));
    await tester.pumpAndSettle();
    expect(find.text('MyHero'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Что нужно сделать?'),
      'Написать введение',
    );
    await tester.tap(find.byTooltip('Быстро добавить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Входящие'));
    await tester.pumpAndSettle();
    expect(find.text('Написать введение'), findsOneWidget);
    await tester.tap(find.text('Прогресс'));
    await tester.pumpAndSettle();
    expect(find.text('Уровень 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Сохранить настройки'), 300);
    await tester.drag(find.byType(ListView).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить настройки'));
    await tester.pumpAndSettle();
    expect(find.text('Начните с малого'), findsNothing);
    expect(find.text('Когда у вас есть время?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('task editor rejects empty title and saves valid input', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(414, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: MyHeroApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Входящие'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Задача'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Название: от 1 до 200 символов'), findsOneWidget);
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .first,
      'Купить продукты',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Входящие'));
    await tester.pumpAndSettle();
    expect(find.text('Купить продукты'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
