import 'package:hive_flutter/hive_flutter.dart';

import '../domain/models.dart';

abstract class AppStore {
  Future<AppData?> read();
  Future<void> write(AppData data);
}

/// One versioned snapshot keeps tasks, plan and XP in the same Hive write.
/// Reads never replace corrupt/unsupported data with an empty profile.
class HiveAppStore implements AppStore {
  HiveAppStore(this.box);
  final Box<String> box;

  static Future<HiveAppStore> open() async {
    await Hive.initFlutter();
    return HiveAppStore(await Hive.openBox<String>('myhero_v1'));
  }

  @override
  Future<AppData?> read() async {
    final raw = box.get('snapshot');
    return raw == null ? null : AppData.decode(raw);
  }

  @override
  Future<void> write(AppData data) async {
    await box.put('snapshot', data.encode());
    await box.flush();
  }
}

class MemoryAppStore implements AppStore {
  MemoryAppStore([this.value]);
  AppData? value;
  @override
  Future<AppData?> read() async => value;
  @override
  Future<void> write(AppData data) async =>
      value = AppData.decode(data.encode());
}
