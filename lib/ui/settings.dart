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
    this.beforePlanning = false,
  });
  final SessionController controller;
  final ReminderService reminders;
  final bool beforePlanning;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late UserSettings settings = widget.controller.snapshot.settings;
  late List<FreeWindow> windows = [...settings.windows];
  bool busy = false;
  String? planningError;

  int nextMinute(DateTime now) =>
      now.hour * 60 +
      now.minute +
      (now.second > 0 || now.millisecond > 0 || now.microsecond > 0 ? 1 : 0);

  int remainingMinutes(DateTime now) {
    final start = nextMinute(now);
    return windows.fold(0, (total, window) {
      final from = window.start > start ? window.start : start;
      return total + (window.end > from ? window.end - from : 0);
    });
  }

  void useNextHour() {
    final start = nextMinute(widget.controller.now);
    if (start >= 1440) return;
    setState(() {
      windows = [FreeWindow(start, start + 60 > 1440 ? 1440 : start + 60)];
      planningError = null;
    });
  }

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
      if (sorted[i].start < 0 ||
          sorted[i].end > 1440 ||
          sorted[i].end <= sorted[i].start ||
          (i > 0 && sorted[i].start < sorted[i - 1].end)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Окна должны быть в пределах дня и не пересекаться.'),
          ),
        );
        return;
      }
    }
    if (widget.beforePlanning && remainingMinutes(widget.controller.now) == 0) {
      setState(() {
        planningError =
            'Для плана на сегодня добавьте свободное время позже текущего.';
      });
      return;
    }
    setState(() => busy = true);
    await guarded(context, () async {
      final currentSettings = widget.beforePlanning
          ? widget.controller.snapshot.settings
          : settings;
      await widget.controller.settings(
        currentSettings.change({
          'windows': sorted.map((w) => w.toJson()).toList(),
          'onboarded': true,
        }),
      );
      if (mounted) {
        Navigator.pop(context, widget.beforePlanning ? sorted : null);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.beforePlanning ? 'Время для плана' : 'Мой день'),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.beforePlanning
                  ? 'Когда сегодня есть время?'
                  : 'Когда у вас есть время?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              widget.beforePlanning
                  ? 'Проверьте свободные окна перед сборкой. Учтём только оставшееся время и оставим 20% в резерве. Окна сохранятся в настройках; перед первым планом следующего дня вы сможете их изменить.'
                  : 'Укажите свободные окна. Планировщик оставит 20% времени на непредвиденное. Изменение окон не меняет уже подтверждённый план — пересоберите его на экране «Сегодня».',
            ),
            if (widget.beforePlanning) ...[
              const SizedBox(height: 12),
              Text(
                'Сейчас ${clockLabel(widget.controller.now.hour * 60 + widget.controller.now.minute)}',
              ),
              if (remainingMinutes(widget.controller.now) == 0) ...[
                const SizedBox(height: 8),
                Text(
                  windows.isEmpty
                      ? 'Свободное время не указано. Добавьте окно на сегодня.'
                      : 'Указанные окна на сегодня уже закончились. Измените время или добавьте новое окно.',
                ),
                TextButton(
                  onPressed: busy || nextMinute(widget.controller.now) >= 1440
                      ? null
                      : useNextHour,
                  child: const Text('Я свободен ближайший час'),
                ),
              ],
              if (planningError != null)
                Text(
                  planningError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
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
            if (!widget.beforePlanning) ...[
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
            ],
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(
                widget.beforePlanning
                    ? 'Продолжить к плану'
                    : 'Сохранить настройки',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
