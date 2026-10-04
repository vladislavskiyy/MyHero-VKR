import 'package:flutter/material.dart';

import '../application/session_controller.dart';
import '../data/reminders.dart';
import '../domain/models.dart';
import 'home.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.reminders,
  });
  final SessionController controller;
  final ReminderService reminders;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late UserSettings settings = widget.controller.snapshot.settings;
  late List<FreeWindow> windows = [...settings.windows];
  bool busy = false;
  Future<int?> pick(int minute) async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60 % 24, minute: minute % 60),
    );
    return result == null ? null : result.hour * 60 + result.minute;
  }

  Future<void> save() async {
    final sorted = [...windows]..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i < sorted.length; i++) {
      if (sorted[i].end <= sorted[i].start ||
          (i > 0 && sorted[i].start < sorted[i - 1].end)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Окна должны быть в пределах дня и не пересекаться.'),
          ),
        );
        return;
      }
    }
    setState(() => busy = true);
    await guarded(context, () async {
      await widget.controller.settings(
        settings.change({
          'windows': sorted.map((w) => w.toJson()).toList(),
          'onboarded': true,
        }),
      );
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Мой день')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Когда у вас есть время?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Укажите свободные окна. Планировщик оставит 20% времени на непредвиденное. Изменение окон не меняет уже подтверждённый план — пересоберите его на экране «Сегодня».',
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < windows.length; i++)
              Card(
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final v = await pick(windows[i].start);
                          if (v != null && mounted) {
                            setState(
                              () => windows[i] = FreeWindow(v, windows[i].end),
                            );
                          }
                        },
                        child: Text(clockLabel(windows[i].start)),
                      ),
                    ),
                    const Text('—'),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final v = await pick(windows[i].end);
                          if (v != null && mounted) {
                            setState(
                              () =>
                                  windows[i] = FreeWindow(windows[i].start, v),
                            );
                          }
                        },
                        child: Text(clockLabel(windows[i].end)),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Удалить окно',
                      onPressed: () => setState(() => windows.removeAt(i)),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: windows.length >= 8
                  ? null
                  : () => setState(
                      () => windows.add(const FreeWindow(18 * 60, 20 * 60)),
                    ),
              icon: const Icon(Icons.add),
              label: const Text('Ещё свободное окно'),
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Показывать XP и уровни'),
              subtitle: const Text(
                'Выполненные задачи сохраняются при отключении',
              ),
              value: settings.gamification,
              onChanged: (v) => setState(
                () => settings = settings.change({'gamification': v}),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Мягкие напоминания'),
              subtitle: Text(
                widget.reminders.supported
                    ? 'Планирование и до трёх задач дня'
                    : 'Доступны в Android-приложении',
              ),
              value: settings.notifications,
              onChanged: widget.reminders.supported
                  ? (v) async {
                      var allowed = !v;
                      try {
                        if (v) {
                          allowed = await widget.reminders.requestPermission();
                        }
                      } catch (_) {
                        allowed = false;
                      }
                      if (!mounted || !context.mounted) return;
                      if (!allowed) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Разрешите уведомления в настройках Android.',
                            ),
                          ),
                        );
                      }
                      setState(
                        () => settings = settings.change({
                          'notifications': v && allowed,
                        }),
                      );
                    }
                  : null,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Время планирования'),
              trailing: Text(clockLabel(settings.planningMinute)),
              onTap: () async {
                final v = await pick(settings.planningMinute);
                if (v != null && mounted) {
                  setState(
                    () => settings = settings.change({'planningMinute': v}),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Тихие часы: начало'),
              trailing: Text(clockLabel(settings.quietStart)),
              onTap: () async {
                final v = await pick(settings.quietStart);
                if (v != null && mounted) {
                  setState(() => settings = settings.change({'quietStart': v}));
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Тихие часы: окончание'),
              trailing: Text(clockLabel(settings.quietEnd)),
              onTap: () async {
                final v = await pick(settings.quietEnd);
                if (v != null && mounted) {
                  setState(() => settings = settings.change({'quietEnd': v}));
                }
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : save,
              child: const Text('Сохранить настройки'),
            ),
          ],
        ),
      ),
    ),
  );
}
