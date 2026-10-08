import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/session_controller.dart';
import '../data/reminders.dart';
import '../domain/models.dart';
import 'task_editor.dart';
import 'settings.dart';

final sessionProvider = Provider<SessionController>(
  (ref) => throw StateError('Session not initialized'),
);
Future<void> guarded(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'Не удалось сохранить изменение. Попробуйте ещё раз.',
          ),
        ),
      );
    }
  }
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.demo, required this.reminders});
  final bool demo;
  final ReminderService reminders;
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int tab = 0;
  String query = '', category = 'Все';
  final quick = TextEditingController();
  bool saving = false;
  String? recoveryOfferedDay;
  @override
  void dispose() {
    quick.dispose();
    super.dispose();
  }

  SessionController get controller => ref.read(sessionProvider);
  Future<void> quickAdd() async {
    if (quick.text.trim().isEmpty || saving) return;
    setState(() => saving = true);
    await guarded(context, () async {
      await controller.saveTask(controller.newTask(quick.text));
      quick.clear();
    });
    if (mounted) setState(() => saving = false);
  }

  Future<void> showPlan({bool recovery = false}) async {
    final c = controller;
    List<FreeWindow>? windows;
    if (c.todayPlan == null) {
      c.startPlanning();
      FocusScope.of(context).unfocus();
      windows = await Navigator.of(context).push<List<FreeWindow>>(
        MaterialPageRoute(
          builder: (_) => SettingsScreen(
            controller: c,
            reminders: widget.reminders,
            beforePlanning: true,
          ),
        ),
      );
      if (!mounted || windows == null) return;
    }
    // Use the returned windows immediately, even before the repository stream
    // delivers the settings update.
    final result = c.preview(recovery: recovery, windows: windows);
    if (!mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(recovery ? 'Один небольшой шаг' : 'Ваш выполнимый день'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '20% свободного времени остаётся в резерве. Изменения применятся после подтверждения.',
                ),
                const SizedBox(height: 16),
                if (result.plan.blocks.isEmpty)
                  const Text(
                    'Пока ничего не помещается. Добавьте задачи или измените свободные окна в настройках.',
                  ),
                for (final b in result.plan.blocks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      b.pinned
                          ? Icons.push_pin_outlined
                          : Icons.circle_outlined,
                    ),
                    title: Text(c.task(b.taskId)?.title ?? 'Задача'),
                    subtitle: Text('${timeLabel(b.start)}–${timeLabel(b.end)}'),
                  ),
                if (result.unscheduled.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Остаются во входящих',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                for (final entry in result.unscheduled.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.task(entry.key)?.title ?? ''),
                    subtitle: Text(entry.value),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Назад'),
          ),
          FilledButton(
            onPressed: result.plan.blocks.isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: const Text('Подтвердить план'),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await guarded(context, () => c.confirm(result.plan));
    }
  }

  Future<void> settings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SettingsScreen(controller: controller, reminders: widget.reminders),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(sessionProvider);
    if (!c.loaded) {
      return Scaffold(
        body: Center(
          child: c.error == null
              ? const CircularProgressIndicator()
              : Text(c.error!),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.spa_outlined),
            SizedBox(width: 10),
            Text('MyHero'),
          ],
        ),
        actions: [
          if (c.snapshot.pendingWrites)
            const Tooltip(
              message: 'Изменения ждут синхронизации',
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.cloud_upload_outlined),
              ),
            ),
          IconButton(
            tooltip: 'Настройки',
            onPressed: settings,
            icon: const Icon(Icons.tune_rounded),
          ),
          if (!widget.demo)
            IconButton(
              tooltip: 'Выйти',
              onPressed: () => guarded(context, () async {
                try {
                  await c.repository.flush();
                } catch (_) {
                  throw StateError(
                    'Перед выходом подключитесь к интернету, чтобы сохранить изменения.',
                  );
                }
                await widget.reminders.cancel();
                await FirebaseAuth.instance.signOut();
              }),
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
              children: [
                if (widget.demo)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'ДЕМО · данные на этом устройстве · AI не подключён',
                      style: TextStyle(fontSize: 12, color: Color(0xFF687462)),
                    ),
                  ),
                if (c.error != null)
                  MaterialBanner(
                    content: Text(c.error!),
                    actions: [
                      TextButton(
                        onPressed: c.clearError,
                        child: const Text('Закрыть'),
                      ),
                    ],
                  ),
                if (!c.snapshot.settings.onboarded)
                  Card(
                    color: const Color(0xFFE5EDDC),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Начните с малого',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Добавьте несколько дел и укажите свободное время. MyHero поможет выбрать то, что реально успеть.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: settings,
                            child: const Text('Настроить мой день'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (tab == 0) ...today(c),
                if (tab == 1) ...inbox(c),
                if (tab == 2) ...progress(c),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: tab != 1
          ? null
          : FloatingActionButton.extended(
              onPressed: () => editTask(context, c),
              icon: const Icon(Icons.add),
              label: const Text('Задача'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) {
          FocusScope.of(context).unfocus();
          setState(() => tab = value);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny),
            label: 'Сегодня',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            selectedIcon: Icon(Icons.inbox),
            label: 'Входящие',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Прогресс',
          ),
        ],
      ),
    );
  }

  List<Widget> today(SessionController c) {
    if (c.needsRecovery && recoveryOfferedDay != dayKey(c.now)) {
      recoveryOfferedDay = dayKey(c.now);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(c.event('recovery_offered', {}));
      });
    }
    final plan = c.todayPlan;
    final done = c.snapshot.doneIds;
    final blocks = plan?.blocks ?? <PlanBlock>[];
    final focus = blocks
        .where((b) => !done.contains(b.taskId))
        .take(3)
        .map((b) => b.taskId)
        .toSet();
    return [
      const SizedBox(height: 16),
      Text(
        'Ваш день,\nв вашем темпе.',
        style: Theme.of(context).textTheme.headlineLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        '${c.now.day}.${c.now.month.toString().padLeft(2, '0')} · ${blocks.where((b) => done.contains(b.taskId)).length} из ${blocks.length} задач выполнено',
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('quick-capture'),
              controller: quick,
              onTap: c.startPlanning,
              onSubmitted: (_) => quickAdd(),
              decoration: const InputDecoration(
                hintText: 'Что нужно сделать?',
                prefixIcon: Icon(Icons.add),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Быстро добавить',
            onPressed: saving ? null : quickAdd,
            icon: const Icon(Icons.arrow_upward),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => showPlan(),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(plan == null ? 'Собрать план' : 'Пересобрать план'),
          ),
          OutlinedButton.icon(
            onPressed: () => showPlan(recovery: true),
            icon: const Icon(Icons.eco_outlined),
            label: const Text('Упростить день'),
          ),
        ],
      ),
      if (c.needsRecovery)
        Card(
          color: const Color(0xFFFFEBD1),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Можно начать заново — с одного шага.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Пропущенный день не забирает ваши достижения. Попробуйте небольшой план на сегодня.',
                ),
                TextButton(
                  onPressed: () => showPlan(recovery: true),
                  child: const Text('Выбрать первый шаг'),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 20),
      Text('Фокус и расписание', style: Theme.of(context).textTheme.titleLarge),
      if (blocks.isEmpty)
        emptyState(
          Icons.wb_sunny_outlined,
          'Здесь появится ваш план',
          'Соберите задачи во входящих и нажмите «Собрать план». Свободные окна можно изменить в настройках.',
        ),
      for (final b in blocks)
        if (c.task(b.taskId) != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: done.contains(b.taskId),
                        onChanged: (_) =>
                            guarded(context, () => c.toggleDone(b.taskId)),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () =>
                              editTask(context, c, task: c.task(b.taskId)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (focus.contains(b.taskId))
                                  const Text(
                                    'ГЛАВНОЕ',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.5,
                                      color: Color(0xFF526B47),
                                    ),
                                  ),
                                Text(
                                  c.task(b.taskId)!.title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    decoration: done.contains(b.taskId)
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${timeLabel(b.start)}–${timeLabel(b.end)} · ${c.task(b.taskId)!.category}${c.task(b.taskId)!.minutes == null ? ' · оценка 25 мин' : ''}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: b.pinned ? 'Открепить' : 'Закрепить',
                        onPressed: done.contains(b.taskId)
                            ? null
                            : () => guarded(context, () => c.togglePin(b)),
                        icon: Icon(
                          b.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                        ),
                      ),
                    ],
                  ),
                  if (!done.contains(b.taskId))
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.schedule, size: 16),
                        label: const Text('Изменить время'),
                        onPressed: () async {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(b.start),
                          );
                          if (time != null && mounted) {
                            await guarded(
                              context,
                              () => c.moveBlock(
                                b,
                                dayAt(c.now, time.hour * 60 + time.minute),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
    ];
  }

  List<Widget> inbox(SessionController c) {
    final tasks =
        c.snapshot.tasks
            .where(
              (t) =>
                  !t.archived &&
                  !c.snapshot.doneIds.contains(t.id) &&
                  (t.occurrenceDate == null ||
                      t.occurrenceDate == dayKey(c.now)) &&
                  t.title.toLowerCase().contains(query.toLowerCase()) &&
                  (category == 'Все' || t.category == category),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [
      const SizedBox(height: 16),
      Text(
        'Всё в одном месте',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      const Text('Выгрузите дела из головы. План соберём следующим шагом.'),
      const SizedBox(height: 20),
      TextField(
        key: const ValueKey('inbox-search'),
        onChanged: (value) => setState(() => query = value),
        decoration: const InputDecoration(
          labelText: 'Поиск задач',
          prefixIcon: Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: ['Все', 'Учёба', 'Работа', 'Личное']
            .map(
              (label) => ChoiceChip(
                label: Text(label),
                selected: category == label,
                onSelected: (_) => setState(() => category = label),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 16),
      if (tasks.isEmpty)
        emptyState(
          Icons.inbox_outlined,
          'Пока пусто',
          query.isEmpty
              ? 'Добавьте первое дело кнопкой «Задача».'
              : 'Попробуйте изменить запрос или сферу.',
        ),
      for (final t in tasks)
        Card(
          child: ListTile(
            onTap: () => editTask(context, c, task: t),
            leading: Icon(
              t.isTemplate
                  ? Icons.repeat
                  : t.parentId != null
                  ? Icons.subdirectory_arrow_right
                  : Icons.radio_button_unchecked,
            ),
            title: Text(t.title),
            subtitle: Text(
              '${t.category} · ${t.minutes ?? '≈25'} мин${t.isTemplate ? ' · повторяется' : ''}${t.deadline != null ? ' · до ${t.deadline!.day}.${t.deadline!.month}' : ''}${c.snapshot.parentIds.contains(t.id) ? ' · есть шаги' : ''}',
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'archive') {
                  guarded(context, () => c.archive(t));
                }
                if (value == 'steps') {
                  showSteps(context, c, t);
                }
              },
              itemBuilder: (_) => [
                if (!t.isTemplate && !c.snapshot.parentIds.contains(t.id))
                  const PopupMenuItem(
                    value: 'steps',
                    child: Text('Разбить на шаги'),
                  ),
                const PopupMenuItem(
                  value: 'archive',
                  child: Text('Убрать в архив'),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> progress(SessionController c) {
    final stats = c.progress;
    final completions = c.snapshot.completions.where((e) => e.active).toList();
    final plan = c.todayPlan;
    final baseline = plan?.originalTaskIds ?? <String>[];
    final done = baseline.where(c.snapshot.doneIds.contains).length;
    return [
      const SizedBox(height: 16),
      Text(
        'Маленькие победы\nимеют значение.',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 24),
      if (c.snapshot.settings.gamification)
        Card(
          color: const Color(0xFFE5EDDC),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.workspace_premium_outlined, size: 44),
                const SizedBox(height: 12),
                Text(
                  'Уровень ${stats.level}',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${stats.xp} XP · ${100 - stats.xp % 100} до следующего уровня',
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: stats.xp % 100 / 100),
                const SizedBox(height: 20),
                Text(
                  'Текущая серия: ${stats.currentStreak} дн.  ·  Лучшая: ${stats.bestStreak} дн.',
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      Text('Итог дня', style: Theme.of(context).textTheme.titleLarge),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          '${completions.where((e) => e.day == dayKey(c.now)).length} задач выполнено сегодня',
        ),
        subtitle: Text(
          baseline.isEmpty
              ? 'Подтвердите план, чтобы увидеть долю выполнения.'
              : '$done из ${baseline.length} задач первоначального плана · ${(100 * done / baseline.length).round()}%',
        ),
      ),
      const SizedBox(height: 16),
      Text('Последние 7 дней', style: Theme.of(context).textTheme.titleLarge),
      for (var i = 6; i >= 0; i--)
        Builder(
          builder: (_) {
            final day = DateTime(c.now.year, c.now.month, c.now.day - i);
            final count = completions.where((e) => e.day == dayKey(day)).length;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  SizedBox(width: 60, child: Text('${day.day}.${day.month}')),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (count / 10).clamp(0, 1),
                      minHeight: 12,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('$count', textAlign: TextAlign.right),
                  ),
                ],
              ),
            );
          },
        ),
      const SizedBox(height: 20),
      const Text(
        'Сравнивайте себя с собой. Даже один выполненный шаг — движение вперёд.',
      ),
    ];
  }
}

String timeLabel(DateTime value) => clockLabel(value.hour * 60 + value.minute);
Widget emptyState(IconData icon, String title, String text) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
  child: Column(
    children: [
      Icon(icon, size: 52, color: const Color(0xFF85927C)),
      const SizedBox(height: 18),
      Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Text(text, textAlign: TextAlign.center),
    ],
  ),
);

