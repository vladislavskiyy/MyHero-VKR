import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../application/session_controller.dart';
import '../domain/models.dart';
import 'home.dart';

Future<void> editTask(
  BuildContext context,
  SessionController controller, {
  HeroTask? task,
}) => showDialog<void>(
  context: context,
  builder: (_) => TaskEditor(controller: controller, task: task),
);

class TaskEditor extends StatefulWidget {
  const TaskEditor({super.key, required this.controller, this.task});
  final SessionController controller;
  final HeroTask? task;
  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final title = TextEditingController(text: widget.task?.title);
  late final minutes = TextEditingController(
    text: widget.task?.minutes?.toString(),
  );
  late String category = widget.task?.category ?? 'Личное';
  late int priority = widget.task?.priority ?? 1;
  late DateTime? deadline = widget.task?.deadline;
  late Set<int> repeat = {...?widget.task?.repeatDays};
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    widget.controller.startPlanning();
  }

  @override
  void dispose() {
    title.dispose();
    minutes.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final duration = int.tryParse(minutes.text);
    if (title.text.trim().isEmpty || title.text.trim().length > 200) {
      setState(() => error = 'Название: от 1 до 200 символов');
      return;
    }
    if (minutes.text.isNotEmpty &&
        (duration == null || duration < 5 || duration > 1440)) {
      setState(() => error = 'Длительность: от 5 до 1440 минут');
      return;
    }
    setState(() => busy = true);
    await guarded(context, () async {
      final task = widget.task ?? widget.controller.newTask(title.text);
      await widget.controller.saveTask(
        task.change({
          'title': title.text.trim(),
          'category': category,
          'minutes': duration,
          'priority': priority,
          'deadline': deadline == null ? null : dayKey(deadline!),
          'repeatDays': repeat.toList()..sort(),
        }),
      );
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.task == null ? 'Новое дело' : 'Редактировать задачу'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Что нужно сделать?',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['Учёба', 'Работа', 'Личное']
                  .map(
                    (c) => ChoiceChip(
                      label: Text(c),
                      selected: category == c,
                      onSelected: (_) => setState(() => category = c),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Примерно минут',
                hintText: 'По умолчанию — оценка 25 мин',
              ),
            ),
            const SizedBox(height: 16),
            const Text('Приоритет'),
            Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < 3; i++)
                  ChoiceChip(
                    label: Text(['Невысокий', 'Обычный', 'Высокий'][i]),
                    selected: priority == i,
                    onSelected: (_) => setState(() => priority = i),
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      deadline == null
                          ? 'Добавить дедлайн'
                          : 'До ${deadline!.day}.${deadline!.month}.${deadline!.year}',
                    ),
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: deadline ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (date != null && mounted) {
                        setState(() => deadline = date);
                      }
                    },
                  ),
                ),
                if (deadline != null)
                  IconButton(
                    tooltip: 'Убрать дедлайн',
                    onPressed: () => setState(() => deadline = null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            if (widget.task?.ruleId == null &&
                widget.task?.parentId == null) ...[
              const SizedBox(height: 12),
              const Text('Повторять по дням недели'),
              Wrap(
                spacing: 5,
                children: [
                  for (var i = 1; i <= 7; i++)
                    FilterChip(
                      label: Text(
                        ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i - 1],
                      ),
                      selected: repeat.contains(i),
                      onSelected: (selected) => setState(() {
                        selected ? repeat.add(i) : repeat.remove(i);
                      }),
                    ),
                ],
              ),
              if (repeat.isNotEmpty)
                const Text(
                  'Для каждого выбранного дня создаётся отдельная задача. Пропущенные дни не копятся.',
                ),
            ],
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: const Text('Сохранить'),
      ),
    ],
  );
}

Future<void> showSteps(
  BuildContext context,
  SessionController controller,
  HeroTask task,
) => showDialog<void>(
  context: context,
  builder: (_) => StepsEditor(controller: controller, task: task),
);

class StepsEditor extends StatefulWidget {
  const StepsEditor({super.key, required this.controller, required this.task});
  final SessionController controller;
  final HeroTask task;
  @override
  State<StepsEditor> createState() => _StepsEditorState();
}

class _StepsEditorState extends State<StepsEditor> {
  final clarification = TextEditingController();
  final titles = <TextEditingController>[];
  final durations = <TextEditingController>[];
  bool consent = false, busy = false, fromAi = false;
  String? message;
  @override
  void dispose() {
    clarification.dispose();
    for (final c in [...titles, ...durations]) {
      c.dispose();
    }
    super.dispose();
  }

  void add({String title = '', int minutes = 10}) {
    titles.add(TextEditingController(text: title));
    durations.add(TextEditingController(text: '$minutes'));
  }

  Future<void> generate() async {
    setState(() {
      busy = true;
      message = null;
    });
    final stopwatch = Stopwatch()..start();
    try {
      final steps = await widget.controller.ai.decompose(
        widget.task.title,
        clarification.text.trim(),
        const Uuid().v4(),
      );
      await widget.controller.event('ai_result_received', {
        'duration_ms': stopwatch.elapsedMilliseconds,
        'count': steps.length,
      });
      if (!mounted) return;
      setState(() {
        for (final c in [...titles, ...durations]) {
          c.dispose();
        }
        titles.clear();
        durations.clear();
        for (final step in steps) {
          add(title: step.title, minutes: step.minutes);
        }
        fromAi = true;
      });
    } catch (_) {
      await widget.controller.event('ai_request_failed', {
        'duration_ms': stopwatch.elapsedMilliseconds,
      });
      if (mounted) {
        setState(
          () => message = 'AI недоступен, ответ не прошёл проверку или достигнут лимит 5 запросов в сутки. Исходная задача сохранена. Можно добавить шаги вручную.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    final steps = <MicroStep>[];
    for (var i = 0; i < titles.length; i++) {
      final value = int.tryParse(durations[i].text);
      if (titles[i].text.trim().isEmpty ||
          titles[i].text.length > 200 ||
          value == null ||
          value < 5 ||
          value > 120) {
        setState(
          () => message = 'У каждого шага должно быть название до 200 символов и длительность 5–120 минут.',
        );
        return;
      }
      steps.add(MicroStep(titles[i].text.trim(), value));
    }
    if (steps.isEmpty) return;
    setState(() => busy = true);
    await guarded(context, () async {
      await widget.controller.addSteps(widget.task, steps, fromAi: fromAi);
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Начать с маленького шага'),
    content: SizedBox(
      width: 500,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.task.title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: clarification,
              maxLength: 1000,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Контекст для AI (необязательно)',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: consent,
              onChanged: busy
                  ? null
                  : (v) => setState(() => consent = v ?? false),
              title: const Text(
                'Разрешаю отправить название этой задачи и уточнение внешнему AI-сервису',
                style: TextStyle(fontSize: 13),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: consent && !busy ? generate : null,
              icon: const Icon(Icons.auto_awesome),
              label: Text(busy ? 'Подождите…' : 'Предложить шаги'),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(message!),
              ),
            const SizedBox(height: 16),
            const Text(
              'Проверьте и отредактируйте шаги. В план и XP войдут шаги, а исходная задача станет их заголовком.',
            ),
            for (var i = 0; i < titles.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: titles[i],
                        maxLines: 2,
                        decoration: InputDecoration(labelText: 'Шаг ${i + 1}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 65,
                      child: TextField(
                        controller: durations[i],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Мин'),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Убрать шаг',
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              titles.removeAt(i).dispose();
                              durations.removeAt(i).dispose();
                            }),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: busy || titles.length >= 10
                  ? null
                  : () => setState(() => add()),
              icon: const Icon(Icons.add),
              label: const Text('Добавить шаг вручную'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: busy || titles.isEmpty ? null : save,
        child: const Text('Сохранить шаги'),
      ),
    ],
  );
}
