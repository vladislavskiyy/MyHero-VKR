part of 'app.dart';

class _DialogBody extends StatelessWidget {
  const _DialogBody({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(18),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Закрыть',
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    ),
  );
}

Future<void> _editTask(
  BuildContext context,
  HeroController c, {
  HeroTask? task,
}) => showDialog<void>(
  context: context,
  builder: (_) => _TaskEditor(controller: c, task: task),
);

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.controller, this.task});
  final HeroController controller;
  final HeroTask? task;
  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title;
  late final TextEditingController minutes;
  late final TextEditingController steps;
  late LifeArea area;
  late TaskPriority priority;
  String? dueDate;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.task?.title);
    minutes = TextEditingController(text: '${widget.task?.minutes ?? 25}');
    steps = TextEditingController(
      text: widget.task?.steps.map((s) => s.title).join('\n'),
    );
    area = widget.task?.area ?? LifeArea.personal;
    priority = widget.task?.priority ?? TaskPriority.normal;
    dueDate = widget.task?.dueDate;
  }

  @override
  void dispose() {
    title.dispose();
    minutes.dispose();
    steps.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final labels = steps.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final task = HeroTask(
      id: widget.task?.id ?? widget.controller.newId(),
      title: title.text.trim(),
      createdAt: widget.task?.createdAt ?? widget.controller.clock(),
      minutes: int.parse(minutes.text),
      area: area,
      priority: priority,
      dueDate: dueDate,
      steps: [
        for (final label in labels)
          TaskStep(
            label,
            done:
                widget.task?.steps.any((s) => s.title == label && s.done) ??
                false,
          ),
      ],
    );
    final ok = await widget.controller.saveTask(task);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        error = widget.controller.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _DialogBody(
    title: widget.task == null ? 'Новая задача' : 'Редактировать задачу',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: title,
              autofocus: true,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Что нужно сделать?',
                hintText: 'Один понятный результат',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Напиши название задачи'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<LifeArea>(
              initialValue: area,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Сфера жизни'),
              items: [
                for (final a in LifeArea.values)
                  DropdownMenuItem(value: a, child: Text(a.label)),
              ],
              onChanged: (v) => setState(() => area = v!),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: minutes,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Время, мин'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 5 || n > 480
                          ? 'От 5 до 480 мин'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<TaskPriority>(
                    initialValue: priority,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Приоритет'),
                    items: [
                      for (final p in TaskPriority.values)
                        DropdownMenuItem(value: p, child: Text(p.label)),
                    ],
                    onChanged: (v) => setState(() => priority = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = widget.controller.clock();
                    final current = dueDate == null
                        ? now
                        : DateTime.parse(dueDate!);
                    final date = await showDatePicker(
                      context: context,
                      initialDate: current,
                      firstDate: DateTime(math.min(now.year - 1, current.year)),
                      lastDate: DateTime(
                        math.max(now.year + 10, current.year + 1),
                      ),
                    );
                    if (date != null && mounted)
                      setState(() => dueDate = dayKey(date));
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    dueDate == null
                        ? 'Добавить дедлайн'
                        : 'До ${_dateLabel(DateTime.parse(dueDate!))}',
                  ),
                ),
                if (dueDate != null)
                  IconButton(
                    onPressed: () => setState(() => dueDate = null),
                    tooltip: 'Убрать дедлайн',
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: steps,
              minLines: 3,
              maxLines: 6,
              maxLength: 4000,
              decoration: const InputDecoration(
                labelText: 'Маленькие шаги',
                hintText: 'Каждый шаг с новой строки\nНеобязательно',
              ),
              validator: (v) => (v ?? '').split('\n').any((s) => s.length > 200)
                  ? 'Сократи каждый шаг до 200 символов'
                  : null,
            ),
            if (widget.task != null && !widget.task!.done)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Если изменишь время, дедлайн или приоритет, задачу нужно будет включить в план заново.',
                  style: TextStyle(fontSize: 12, color: _muted),
                ),
              ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy ? null : save,
                child: Text(busy ? 'Сохраняем…' : 'Сохранить задачу'),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Future<void> _taskDetails(BuildContext context, HeroController c, String id) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AnimatedBuilder(
        animation: c,
        builder: (_, _) {
          final task = c.data.taskById(id);
          if (task == null) return const SizedBox.shrink();
          return _DialogBody(
            title: task.title,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Tag(task.area.label, color: _areaColor(task.area)),
                  _Tag(_duration(task.minutes), color: _muted),
                  _Tag(task.priority.label),
                ],
              ),
              const SizedBox(height: 22),
              if (task.steps.isEmpty)
                const Text(
                  'Большую задачу легче начать с маленького шага. Добавь свой список в редакторе.',
                  style: TextStyle(color: _muted),
                ),
              for (var i = 0; i < task.steps.length; i++)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: task.steps[i].done,
                  onChanged: (v) => c.completeStep(task.id, i, v ?? false),
                  title: Text(task.steps[i].title),
                ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _editTask(context, c, task: c.data.taskById(id));
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Редактировать и добавить шаги'),
              ),
            ],
          );
        },
      ),
    );

Future<void> _planDialog(
  BuildContext context,
  HeroController c,
  DateTime date, {
  bool gentle = false,
}) => showDialog<void>(
  context: context,
  builder: (_) => _PlanEditor(controller: c, date: date, gentle: gentle),
);

class _PlanEditor extends StatefulWidget {
  const _PlanEditor({
    required this.controller,
    required this.date,
    required this.gentle,
  });
  final HeroController controller;
  final DateTime date;
  final bool gentle;
  @override
  State<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<_PlanEditor> {
  late int start;
  late int end;
  late int budget;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final now = widget.controller.clock();
    final current = now.hour * 60 + now.minute;
    start = dayKey(widget.date) == dayKey(now)
        ? math.min(1439, math.max(540, ((current + 4) ~/ 5) * 5))
        : 540;
    end = math.max(21 * 60, math.min(1439, start + 60));
    budget = widget.controller.data.dailyBudget;
  }

  Future<void> pick(bool first) async {
    final value = first ? start : end;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time != null && mounted)
      setState(() {
        if (first) {
          start = time.hour * 60 + time.minute;
        } else {
          end = time.hour * 60 + time.minute;
        }
      });
  }

  Future<void> save() async {
    if (start >= end) {
      setState(
        () => error = 'Окончание должно быть позже начала. Можно выбрать завтрашний день в календаре.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final ok = await widget.controller.buildPlan(
      date: widget.date,
      start: start,
      end: end,
      budget: budget,
      gentle: widget.gentle,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        busy = false;
        error = widget.controller.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _DialogBody(
    title: widget.gentle ? 'Вернёмся с одного шага' : 'Соберём посильный план',
    children: [
      Text(
        _dateLabel(widget.date),
        style: const TextStyle(color: _purple, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 18),
      Text(
        widget.gentle
            ? 'Выберем одну задачу до 45 минут. Выполненные дела и заработанный прогресс сохранятся.'
            : 'Сначала срочные и важные задачи. Между делами оставим по 5 минут на перерыв.',
        style: const TextStyle(color: _muted),
      ),
      const SizedBox(height: 22),
      const Text(
        'Когда можно заниматься делами?',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          OutlinedButton.icon(
            onPressed: () => pick(true),
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text('С ${_time(start)}'),
          ),
          OutlinedButton(
            onPressed: () => pick(false),
            child: Text('До ${_time(end)}'),
          ),
        ],
      ),
      const SizedBox(height: 22),
      Text(
        'Нагрузка на весь день: ${_duration(budget)}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      Slider(
        value: budget.toDouble(),
        min: 15,
        max: 480,
        divisions: 31,
        label: _duration(budget),
        onChanged: (v) => setState(() => budget = v.round()),
      ),
      const Text(
        'Встречи берём из календаря. Уже выполненные задачи тоже входят в нагрузку дня. Непоместившиеся дела останутся во входящих.',
        style: TextStyle(color: _muted, fontSize: 12),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.red)),
        ),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: busy ? null : save,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: Text(
            busy
                ? 'Собираем…'
                : widget.gentle
                ? 'Найти один шаг'
                : 'Собрать план',
          ),
        ),
      ),
    ],
  );
}

Future<void> _addHabit(BuildContext context, HeroController c) async {
  final title = TextEditingController();
  var area = LifeArea.health;
  var busy = false;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setLocal) => _DialogBody(
        title: 'Маленькая привычка',
        children: [
          const Text(
            'Начни с действия, которое получится повторить даже в загруженный день.',
            style: TextStyle(color: _muted),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: title,
            autofocus: true,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Что будем повторять?',
              hintText: 'Например, читать 5 страниц',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<LifeArea>(
            initialValue: area,
            decoration: const InputDecoration(labelText: 'Сфера жизни'),
            items: [
              for (final a in LifeArea.values)
                DropdownMenuItem(value: a, child: Text(a.label)),
            ],
            onChanged: (v) => setLocal(() => area = v!),
          ),
          const SizedBox(height: 18),
          const Text(
            'Ежедневная привычка. За пропуски нет штрафов.',
            style: TextStyle(fontSize: 12, color: _muted),
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (title.text.trim().isEmpty) {
                      setLocal(() => error = 'Напиши название привычки');
                      return;
                    }
                    setLocal(() => busy = true);
                    final ok = await c.addHabit(title.text, area);
                    if (!context.mounted) return;
                    if (ok) {
                      Navigator.pop(context);
                    } else {
                      setLocal(() {
                        busy = false;
                        error = c.error;
                      });
                    }
                  },
            child: const Text('Добавить привычку'),
          ),
        ],
      ),
    ),
  );
  // Route animations can briefly retain text fields after the dialog Future resolves.
  await Future<void>.delayed(const Duration(milliseconds: 300));
  title.dispose();
}

Future<void> _addBlock(
  BuildContext context,
  HeroController c,
  DateTime date,
) async {
  final title = TextEditingController();
  var start = 600;
  var end = 660;
  var busy = false;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setLocal) => _DialogBody(
        title: 'Занятое время',
        children: [
          Text(_dateLabel(date), style: const TextStyle(color: _purple)),
          const SizedBox(height: 16),
          TextField(
            controller: title,
            autofocus: true,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Встреча или занятие',
              hintText: 'Например, лекция или дорога',
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final first in [true, false])
                OutlinedButton(
                  onPressed: () async {
                    final value = first ? start : end;
                    final t = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: value ~/ 60,
                        minute: value % 60,
                      ),
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(alwaysUse24HourFormat: true),
                        child: child!,
                      ),
                    );
                    if (t != null && context.mounted)
                      setLocal(() {
                        if (first) {
                          start = t.hour * 60 + t.minute;
                        } else {
                          end = t.hour * 60 + t.minute;
                        }
                      });
                  },
                  child: Text(
                    '${first ? 'С' : 'До'} ${_time(first ? start : end)}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'MyHero оставит этот интервал свободным от задач. После добавления пересобери план дня.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (title.text.trim().isEmpty || start >= end) {
                      setLocal(
                        () => error =
                            'Добавь название и выбери окончание позже начала',
                      );
                      return;
                    }
                    setLocal(() => busy = true);
                    final ok = await c.addBlock(
                      BusyBlock(
                        id: c.newId(),
                        date: dayKey(date),
                        title: title.text.trim(),
                        start: start,
                        end: end,
                      ),
                    );
                    if (!context.mounted) return;
                    if (ok) {
                      Navigator.pop(context);
                    } else {
                      setLocal(() {
                        busy = false;
                        error = c.error;
                      });
                    }
                  },
            child: const Text('Сохранить встречу'),
          ),
        ],
      ),
    ),
  );
  await Future<void>.delayed(const Duration(milliseconds: 300));
  title.dispose();
}

Future<void> _settings(BuildContext context, HeroController c) async {
  final name = TextEditingController(text: c.data.name);
  var budget = c.data.dailyBudget;
  var game = c.data.gamification;
  var busy = false;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setLocal) => _DialogBody(
        title: 'Настройки',
        children: [
          TextField(
            controller: name,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Твоё имя'),
          ),
          const SizedBox(height: 12),
          Text('Обычная нагрузка: ${_duration(budget)}'),
          Slider(
            value: budget.toDouble(),
            min: 15,
            max: 480,
            divisions: 31,
            onChanged: (v) => setLocal(() => budget = v.round()),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: game,
            onChanged: (v) => setLocal(() => game = v),
            title: const Text('Показывать XP и уровни'),
            subtitle: const Text('Прогресс продолжит сохраняться'),
          ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.archive_outlined),
            title: const Text('Архив задач и привычек'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _archive(context, c),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.copy_all_outlined),
            title: const Text('Скопировать данные'),
            subtitle: const Text('Задачи, прогресс и локальные события в JSON'),
            onTap: () async {
              try {
                await Clipboard.setData(
                  ClipboardData(
                    text: const JsonEncoder.withIndent('  ')
                        .convert(c.data.toJson()),
                  ),
                );
                if (context.mounted)
                  _toast(
                    context,
                    'Данные скопированы. Сохрани их в текстовый файл.',
                  );
              } catch (_) {
                if (context.mounted)
                  setLocal(
                    () => error =
                        'Браузер не разрешил копирование. Попробуй ещё раз.',
                  );
              }
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Версия 0.1.0 · Данные на этом устройстве\nУдаление данных приложения или сайта удалит локальную историю. Автосборка плана работает по правилам.',
            style: TextStyle(fontSize: 12, color: _muted),
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setLocal(() => busy = true);
                      final ok = await c.settings(
                        name: name.text,
                        budget: budget,
                        gamification: game,
                      );
                      if (!context.mounted) return;
                      if (ok) {
                        Navigator.pop(context);
                      } else {
                        setLocal(() {
                          busy = false;
                          error = c.error;
                        });
                      }
                    },
              child: const Text('Сохранить настройки'),
            ),
          ),
        ],
      ),
    ),
  );
  await Future<void>.delayed(const Duration(milliseconds: 300));
  name.dispose();
}

Future<void> _archive(BuildContext context, HeroController c) =>
    showDialog<void>(
      context: context,
      builder: (_) => AnimatedBuilder(
        animation: c,
        builder: (context, _) => _DialogBody(
          title: 'Архив',
          children: [
            if (!c.data.tasks.any((t) => t.archived) &&
                !c.data.habits.any((h) => h.archived))
              const Text(
                'В архиве пока ничего нет.',
                style: TextStyle(color: _muted),
              ),
            for (final task in c.data.tasks.where((t) => t.archived))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(task.title),
                subtitle: const Text('Задача'),
                trailing: IconButton(
                  tooltip: 'Вернуть задачу',
                  onPressed: () => c.restoreTask(task.id),
                  icon: const Icon(Icons.unarchive_outlined),
                ),
              ),
            for (final habit in c.data.habits.where((h) => h.archived))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(habit.title),
                subtitle: const Text('Привычка'),
                trailing: IconButton(
                  tooltip: 'Вернуть привычку',
                  onPressed: () => c.restoreHabit(habit.id),
                  icon: const Icon(Icons.unarchive_outlined),
                ),
              ),
          ],
        ),
      ),
    );
