import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/models.dart';
import '../domain/planner.dart';

class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _signature;
  Future<void> _queue = Future.value();
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> initialize() async {
    if (!supported || _initialized) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(
      tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier),
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await initialize();
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        false;
  }

  Future<void> cancel() {
    _signature = null;
    _queue = _queue.catchError((Object _) {}).then((_) async {
      if (_initialized) await _plugin.cancelAll();
    });
    return _queue;
  }

  Future<void> sync(HeroSnapshot snapshot, DateTime now) {
    if (!supported) return Future.value();
    final signature = jsonEncode([
      snapshot.settings.toJson(),
      snapshot.plans.map((p) => p.toJson()).toList(),
      snapshot.doneIds.toList()..sort(),
      dayKey(now),
      now.timeZoneOffset.inMinutes,
    ]);
    if (_signature == signature) return _queue;
    _signature = signature;
    _queue = _queue
        .catchError((Object _) {})
        .then((_) async {
          await initialize();
          tz.setLocalLocation(
            tz.getLocation(
              (await FlutterTimezone.getLocalTimezone()).identifier,
            ),
          );
          await _plugin.cancelAll();
          if (!snapshot.settings.notifications) return;
          final settings = snapshot.settings;
          const details = NotificationDetails(
            android: AndroidNotificationDetails(
              'myhero_focus',
              'План и фокус',
              channelDescription: 'Мягкие напоминания о плане дня',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          );
          var id = 1;
          Future<void> schedule(
            DateTime when,
            String title,
            String body,
          ) async {
            if (!when.isAfter(now) ||
                isQuiet(when.hour * 60 + when.minute, settings)) {
              return;
            }
            await _plugin.zonedSchedule(
              id: id++,
              title: title,
              body: body,
              scheduledDate: tz.TZDateTime.from(when, tz.local),
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
          }

          for (var offset = 0; offset < 7; offset++) {
            final day = DateTime(now.year, now.month, now.day + offset);
            await schedule(
              dayAt(day, settings.planningMinute),
              'Какой сегодня план?',
              'Выберите главное и оставьте время для себя.',
            );
          }
          final plan = snapshot.plans
              .where((p) => p.date == dayKey(now))
              .firstOrNull;
          for (final block
              in (plan?.blocks ?? <PlanBlock>[])
                  .where((b) => !snapshot.doneIds.contains(b.taskId))
                  .take(3)) {
            await schedule(
              block.start,
              'Время для главного',
              'В вашем плане есть задача. Откройте MyHero, когда будете готовы.',
            );
          }
        })
        .catchError((Object error) {
          _signature = null;
          throw error;
        });
    return _queue;
  }
}
