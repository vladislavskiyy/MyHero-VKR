import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:myhero/data/store.dart';
import 'package:myhero/domain/models.dart';

void main() {
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('myhero_hive_test_');
    Hive.init(directory.path);
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test(
    'Hive snapshot persists after closing and reopening the database',
    () async {
      var box = await Hive.openBox<String>('myhero_v1');
      final now = DateTime(2026, 9, 11, 9);
      final data = AppData(
        name: 'Владислав',
        onboarded: true,
        tasks: [
          HeroTask(
            id: '1',
            title: 'Сохранить задачу',
            createdAt: now,
            completedAt: now,
            earnedXp: 30,
          ),
        ],
      );
      await HiveAppStore(box).write(data);
      await box.close();
      box = await Hive.openBox<String>('myhero_v1');
      final reopened = await HiveAppStore(box).read();
      expect(reopened!.toJson(), data.toJson());
    },
  );

  test('unsupported or corrupt snapshot is not silently overwritten', () async {
    final box = await Hive.openBox<String>('myhero_v1');
    const raw = '{"schemaVersion":999}';
    await box.put('snapshot', raw);
    await expectLater(HiveAppStore(box).read(), throwsFormatException);
    expect(box.get('snapshot'), raw);
  });
}
