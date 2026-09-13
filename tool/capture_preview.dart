import 'dart:io';
import 'package:flutter/material.dart' hide HeroController;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myhero/controller.dart';
import 'package:myhero/data/store.dart';
import 'package:myhero/ui/app.dart';

// Reproducible screenshots for visual review, separate from regression tests.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT']!;
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    final regular = File('$fonts/Roboto-Regular.ttf');
    final fallback = File(
      '$root/engine/src/flutter/txt/third_party/fonts/Roboto-Regular.ttf',
    );
    final bytes = await (regular.existsSync() ? regular : fallback)
        .readAsBytes();
    // Replace the test-only fallback too, so explicitly styled buttons remain readable.
    for (final family in ['Roboto', 'Ahem']) {
      final loader = FontLoader(family);
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  for (final entry in {
    'desktop': const Size(1280, 1000),
    'mobile': const Size(390, 844),
  }.entries) {
    testWidgets('Preview ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = HeroController(
        store: MemoryAppStore(),
        clock: () => DateTime(2026, 9, 11, 9),
      );
      await c.onboard(
        name: 'Владислав',
        budget: 120,
        gamification: true,
        examples: true,
      );
      await c.buildPlan(date: c.clock(), start: 540, end: 1260, budget: 120);
      await tester.pumpWidget(MyHeroApp(controller: c));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MyHeroApp),
        matchesGoldenFile('../docs/screenshots/myhero-${entry.key}.png'),
      );
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }
}
