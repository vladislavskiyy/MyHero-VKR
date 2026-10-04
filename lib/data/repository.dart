import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';

class Mutation {
  const Mutation(this.collection, this.id, this.data);
  final String collection, id;
  final Json data;
}

abstract class HeroRepository {
  Stream<HeroSnapshot> watch();
  Stream<String> get errors;
  Future<void> write(List<Mutation> mutations);
  Future<void> flush();
  Future<void> dispose();
}

class DemoRepository implements HeroRepository {
  DemoRepository({this.preferences, Map<String, Map<String, Json>>? initial})
    : _data = initial ?? {};
  final SharedPreferences? preferences;
  final Map<String, Map<String, Json>> _data;
  final _changes = StreamController<HeroSnapshot>.broadcast();
  @override
  Stream<String> get errors => const Stream.empty();
  static Future<DemoRepository> open() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString('myhero_demo_v1');
    final data = <String, Map<String, Json>>{};
    if (saved != null) {
      final decoded = jsonDecode(saved) as Map;
      for (final entry in decoded.entries) {
        data[entry.key as String] = {
          for (final item in (entry.value as Map).entries)
            item.key as String: Map<String, dynamic>.from(item.value),
        };
      }
    }
    return DemoRepository(preferences: preferences, initial: data);
  }

  HeroSnapshot get snapshot => decodeSnapshot(_data);
  @override
  Stream<HeroSnapshot> watch() async* {
    yield snapshot;
    yield* _changes.stream;
  }

  @override
  Future<void> write(List<Mutation> mutations) async {
    for (final m in mutations) {
      (_data[m.collection] ??= {})[m.id] = m.data;
    }
    final saved = await preferences?.setString(
      'myhero_demo_v1',
      jsonEncode(_data),
    );
    if (saved == false) {
      throw StateError('Не удалось сохранить данные на устройстве');
    }
    if (!_changes.isClosed) _changes.add(snapshot);
  }

  @override
  Future<void> flush() async {}
  @override
  Future<void> dispose() => _changes.close();
}

HeroSnapshot decodeSnapshot(
  Map<String, Map<String, Json>> data, {
  bool pending = false,
}) => HeroSnapshot(
  tasks: (data['tasks'] ?? {}).values.map(HeroTask.fromJson).toList(),
  plans: (data['plans'] ?? {}).values.map(DayPlan.fromJson).toList(),
  completions: (data['completions'] ?? {}).values
      .map(Completion.fromJson)
      .toList(),
  settings: data['settings']?['main'] == null
      ? const UserSettings()
      : UserSettings.fromJson(data['settings']!['main']!),
  pendingWrites: pending,
);

class FirestoreRepository implements HeroRepository {
  FirestoreRepository(this.db, this.uid);
  final FirebaseFirestore db;
  final String uid;
  final _changes = StreamController<HeroSnapshot>.broadcast();
  final _errors = StreamController<String>.broadcast();
  final _subscriptions = <StreamSubscription>[];
  final _data = <String, Map<String, Json>>{};
  final _pending = <String, bool>{};
  bool _started = false;
  @override
  Stream<String> get errors => _errors.stream;
  @override
  Stream<HeroSnapshot> watch() {
    if (!_started) {
      _started = true;
      for (final collection in ['tasks', 'plans', 'completions', 'settings']) {
        _subscriptions.add(
          db
              .collection('users/$uid/$collection')
              .snapshots(includeMetadataChanges: true)
              .listen(
                (snapshot) {
                  _data[collection] = {
                    for (final doc in snapshot.docs) doc.id: doc.data(),
                  };
                  _pending[collection] = snapshot.metadata.hasPendingWrites;
                  if (_data.length == 4 && !_changes.isClosed) {
                    _changes.add(
                      decodeSnapshot(
                        _data,
                        pending: _pending.values.any((p) => p),
                      ),
                    );
                  }
                },
                onError: (Object error) {
                  if (!_errors.isClosed) {
                    _errors.add(
                      'Не удалось прочитать данные. Проверьте подключение и доступ к Firebase.',
                    );
                  }
                },
              ),
        );
      }
    }
    return _changes.stream;
  }

  @override
  Future<void> write(List<Mutation> mutations) async {
    final batch = db.batch();
    for (final mutation in mutations) {
      batch.set(db.doc('users/$uid/${mutation.collection}/${mutation.id}'), {
        ...mutation.data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    // Firestore publishes local snapshots immediately; the commit Future waits for
    // server acknowledgement and must never block offline interaction.
    unawaited(
      batch.commit().catchError((Object error) {
        if (!_errors.isClosed) {
          _errors.add(
            'Сервер не принял изменение. Проверьте доступ; данные будут перечитаны.',
          );
        }
      }),
    );
  }

  @override
  Future<void> flush() =>
      db.waitForPendingWrites().timeout(const Duration(seconds: 15));
  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _data.clear();
    await _changes.close();
    await _errors.close();
  }
}
