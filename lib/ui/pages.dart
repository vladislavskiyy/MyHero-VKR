part of 'app.dart';

class _TodayPage extends StatelessWidget {
  const _TodayPage({required this.controller, required this.onInbox});
  final HeroController controller;
  final VoidCallback onInbox;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.clock();
    final plan = c.data.planFor(c.today);
    final slots =
        plan?.slots.where((s) => c.data.taskById(s.taskId) != null).toList() ??
        [];
    final done = slots.where((s) {
      final task = c.data.taskById(s.taskId)!;
      return task.done && dayKey(task.completedAt!) == c.today;
    }).toList();
    final pending = slots
        .where((s) => !c.data.taskById(s.taskId)!.done)
        .toList();
    final inboxCount = c.data.tasks.where((t) => !t.done && !t.archived).length;
    final minutes = pending.fold<int>(0, (sum, s) => sum + s.end - s.start);
    final missed = c.data.plans.any(
      (p) =>
          p.date.compareTo(c.today) < 0 &&
          p.slots.any((s) {
            final t = c.data.taskById(s.taskId);
            return t != null && !t.done && !t.archived;
          }),
    );
    return _Page(
      title: 'Привет, ${c.data.name}',
      subtitle:
          '${_dateLabel(now)} · ${const ['понедельник', 'вторник', 'среда', 'четверг', 'пятница', 'суббота', 'воскресенье'][now.weekday - 1]}',
      action: OutlinedButton.icon(
        onPressed: () => _editTask(context, c),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: const Text('Добавить задачу'),
      ),
      children: [
        _Panel(
          color: const Color(0xFFF0EDFD),
          padding: 26,
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Tag(
                        plan?.gentle == true
                            ? 'БЕРЕЖНЫЙ РЕЖИМ'
                            : 'ТВОЙ ФОКУС НА СЕГОДНЯ',
                        icon: Icons.bolt_rounded,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        done.isNotEmpty && pending.isEmpty
                            ? 'На сегодня — получилось.'
                            : plan != null && constraints.maxWidth < 500
                            ? 'Твой день уже собран.'
                            : 'Большие дела\nначинаются с малого.',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontSize: constraints.maxWidth < 500 ? 25 : 30,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        plan == null
                            ? 'Начнём с реалистичного плана. Всё остальное подождёт.'
                            : pending.isEmpty && done.isNotEmpty
                            ? 'Ты справился с планом. Теперь можно спокойно отдохнуть.'
                            : 'Выбери один шаг и начни с него. План можно менять.',
                        style: const TextStyle(color: _muted),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            key: const Key('build_today_plan'),
                            onPressed: inboxCount == 0 && plan == null
                                ? onInbox
                                : () => _planDialog(context, c, now),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 17,
                            ),
                            label: Text(
                              inboxCount == 0 && plan == null
                                  ? 'Добавить первые задачи'
                                  : plan == null
                                  ? 'Собрать мой день'
                                  : 'Пересобрать план',
                            ),
                          ),
                          if (plan != null && pending.isNotEmpty)
                            TextButton(
                              onPressed: () =>
                                  _planDialog(context, c, now, gentle: true),
                              child: const Text('Сегодня мало сил'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (constraints.maxWidth > 620) ...[
                  const SizedBox(width: 35),
                  Column(
                    children: [
                      const _HeroBadge(size: 112),
                      const SizedBox(height: 15),
                      if (c.data.gamification)
                        Text(
                          'Уровень ${c.data.level}',
                          style: const TextStyle(
                            color: _purple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (_, constraints) {
            final compact = constraints.maxWidth < 480;
            final width = (constraints.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _StatCard(
                  width: width,
                  label: compact ? 'Задачи' : 'Задачи плана',
                  value: '${done.length} / ${slots.length}',
                  icon: Icons.check_circle_outline_rounded,
                  color: _green,
                ),
                _StatCard(
                  width: width,
                  label: compact ? 'На дела' : 'Осталось времени на дела',
                  value: compact ? '$minutes мин' : _duration(minutes),
                  icon: Icons.schedule_rounded,
                  color: const Color(0xFF578AB5),
                ),
                _StatCard(
                  width: width,
                  label: c.data.gamification
                      ? 'Твой опыт'
                      : compact
                      ? 'Дней побед'
                      : 'Дней с маленькими победами',
                  value: c.data.gamification
                      ? '${c.data.totalXp} XP'
                      : '${c.data.activeDays.length}',
                  icon: Icons.auto_awesome_outlined,
                  color: _purple,
                ),
              ],
            );
          },
        ),
        if (missed && plan?.gentle != true) ...[
          const SizedBox(height: 18),
          _Panel(
            color: const Color(0xFFEEF6F2),
            padding: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Можно вернуться с одного шага',
                  style: TextStyle(fontWeight: FontWeight.w700, color: _green),
                ),
                const SizedBox(height: 6),
                const Text(
                  'В прошлых планах остались дела. Пропуск не отменяет твой прогресс.',
                  style: TextStyle(color: _muted),
                ),
                TextButton(
                  onPressed: () => _planDialog(context, c, now, gentle: true),
                  child: const Text('Собрать лёгкий план'),
                ),
              ],
            ),
          ),
        ],
        _Section(
          plan?.gentle == true ? 'Один шаг на сегодня' : 'Главное на сегодня',
          trailing: pending.isEmpty
              ? null
              : _Tag('${math.min(3, pending.length)} в фокусе'),
        ),
        if (plan == null)
          _Empty(
            icon: Icons.wb_sunny_outlined,
            title: 'Здесь появится твой план',
            text: inboxCount == 0
                ? 'Добавь пару дел во входящие. Не нужно сразу продумывать весь день.'
                : 'У тебя $inboxCount задач. MyHero выберет те, которые поместятся в твой день.',
          ),
        if (plan != null && slots.isEmpty)
          _Empty(
            icon: Icons.air_rounded,
            title: 'Пока ни одна задача не поместилась',
            text:
                'Проверь свободное время и длительность задач. Для лёгкого плана нужен шаг до 45 минут.',
            action: OutlinedButton(
              onPressed: onInbox,
              child: const Text('Посмотреть задачи'),
            ),
          ),
        if (pending.isEmpty && done.isNotEmpty)
          const _Empty(
            icon: Icons.celebration_outlined,
            title: 'План выполнен',
            text:
                'Заметь, что получилось сегодня. Отдых тоже заслуживает места в дне.',
          ),
        for (var i = 0; i < math.min(3, pending.length); i++)
          _TaskTile(
            task: c.data.taskById(pending[i].taskId)!,
            controller: c,
            slot: pending[i],
            date: c.today,
            number: i + 1,
          ),
        if (pending.length > 3) ...[
          const _Section('Остальной план'),
          for (final s in pending.skip(3))
            _TaskTile(
              task: c.data.taskById(s.taskId)!,
              controller: c,
              slot: s,
              date: c.today,
            ),
        ],
        if (done.isNotEmpty) ...[
          _Section('Уже получилось · ${done.length}'),
          for (final s in done)
            _TaskTile(
              task: c.data.taskById(s.taskId)!,
              controller: c,
              slot: s,
              date: c.today,
            ),
        ],
        if (plan != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              'За пределами этого плана: ${c.data.tasks.where((t) => !t.done && !t.archived && !slots.any((s) => s.taskId == t.id)).length} задач. Они сохранены во входящих.',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: _Panel(
      padding: width < 150 ? 12 : 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: width < 150 ? 18 : 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    ),
  );
}

class _InboxPage extends StatefulWidget {
  const _InboxPage({required this.controller});
  final HeroController controller;
  @override
  State<_InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<_InboxPage> {
  final quick = TextEditingController();
  String query = '';
  LifeArea? area;
  bool showDone = false;
  bool adding = false;
  @override
  void dispose() {
    quick.dispose();
    super.dispose();
  }

  Future<void> add() async {
    final text = quick.text.trim();
    if (text.isEmpty || adding) return;
    final lines = text.split('\n').where((s) => s.trim().isNotEmpty).toList();
    if (lines.length > 50 || lines.any((s) => s.trim().length > 200)) {
      _toast(context, 'До 50 задач за раз. Каждая — не длиннее 200 символов.');
      return;
    }
    setState(() => adding = true);
    final ok = await widget.controller.addQuickTasks(text);
    if (!mounted) return;
    setState(() => adding = false);
    if (ok) {
      quick.clear();
      _toast(context, 'Задачи сохранены. Их можно уточнить и включить в план.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final tasks =
        c.data.tasks
            .where(
              (t) =>
                  !t.archived &&
                  t.done == showDone &&
                  (area == null || t.area == area) &&
                  t.title.toLowerCase().contains(query.toLowerCase()),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _Page(
      title: 'Входящие',
      subtitle: 'Всё, что занимает голову, — в одном месте.',
      action: OutlinedButton.icon(
        onPressed: () => _editTask(context, c),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Задача с деталями'),
      ),
      children: [
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('quick_task_input'),
                controller: quick,
                minLines: 1,
                maxLines: 5,
                maxLength: 10000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.add_rounded),
                  counterText: '',
                  hintText:
                      'Что нужно сделать? Можно списком, по задаче на строку',
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    key: const Key('quick_task_save'),
                    onPressed: adding ? null : add,
                    icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                    label: const Text('Сохранить во входящие'),
                  ),
                  const Text(
                    'Детали можно добавить потом',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Найти задачу',
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Все сферы'),
              selected: area == null,
              onSelected: (_) => setState(() => area = null),
            ),
            for (final a in LifeArea.values)
              ChoiceChip(
                label: Text(a.label),
                selected: area == a,
                onSelected: (_) => setState(() => area = a),
              ),
          ],
        ),
        _Section(
          '${showDone ? 'Выполненные' : 'Задачи'} · ${tasks.length}',
          trailing: TextButton(
            onPressed: () => setState(() => showDone = !showDone),
            child: Text(showDone ? 'К активным' : 'Выполненные'),
          ),
        ),
        if (tasks.isEmpty)
          _Empty(
            icon: Icons.inbox_outlined,
            title: query.isNotEmpty || area != null
                ? 'Ничего не найдено'
                : showDone
                ? 'Здесь будут маленькие победы'
                : 'Можно выдохнуть и записать дела',
            text: query.isNotEmpty || area != null
                ? 'Попробуй другой запрос или сферу жизни.'
                : showDone
                ? 'Отмечай задачи по мере выполнения. Они появятся здесь.'
                : 'Добавь первую задачу в поле выше. Одной строки достаточно.',
          ),
        for (final t in tasks) _TaskTile(task: t, controller: c),
      ],
    );
  }
}

class _CalendarPage extends StatefulWidget {
  const _CalendarPage({required this.controller});
  final HeroController controller;
  @override
  State<_CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<_CalendarPage> {
  late DateTime selected;
  @override
  void initState() {
    super.initState();
    selected = dayOnly(widget.controller.clock());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final key = dayKey(selected);
    final start = DateTime(
      selected.year,
      selected.month,
      selected.day - (selected.weekday - 1),
    );
    final plan = c.data.planFor(key);
    final blocks = c.data.blocks.where((b) => b.date == key).toList();
    final timeline = <({int minute, Widget widget})>[
      for (final b in blocks)
        (
          minute: b.start,
          widget: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Panel(
              padding: 16,
              color: const Color(0xFFF0F1F7),
              child: Row(
                children: [
                  const Icon(Icons.event_outlined, color: _muted),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_time(b.start)} – ${_time(b.end)}',
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          b.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => c.removeBlock(b.id),
                    tooltip: 'Убрать встречу',
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      for (final slot in plan?.slots ?? <PlanSlot>[])
        if (c.data.taskById(slot.taskId) != null)
          (
            minute: slot.start,
            widget: _TaskTile(
              task: c.data.taskById(slot.taskId)!,
              controller: c,
              slot: slot,
              date: key,
            ),
          ),
    ]..sort((a, b) => a.minute.compareTo(b.minute));
    return _Page(
      title: 'Календарь',
      subtitle: 'Оставь место для встреч, задач и жизни между ними.',
      action: OutlinedButton.icon(
        onPressed: () => _addBlock(context, c, selected),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Занятое время'),
      ),
      children: [
        _Panel(
          padding: 14,
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Предыдущая неделя',
                    onPressed: () => setState(
                      () => selected = DateTime(
                        selected.year,
                        selected.month,
                        selected.day - 7,
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        final now = c.clock();
                        final date = await showDatePicker(
                          context: context,
                          initialDate: selected,
                          firstDate: DateTime(
                            math.min(now.year - 10, selected.year),
                          ),
                          lastDate: DateTime(
                            math.max(now.year + 10, selected.year + 1),
                          ),
                        );
                        if (date != null && mounted) {
                          setState(() => selected = date);
                        }
                      },
                      child: Text('${_dateLabel(selected)} ${selected.year}'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Следующая неделя',
                    onPressed: () => setState(
                      () => selected = DateTime(
                        selected.year,
                        selected.month,
                        selected.day + 7,
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _CalendarDay(
                          date: DateTime(
                            start.year,
                            start.month,
                            start.day + i,
                          ),
                          selected: selected,
                          controller: c,
                          onTap: (date) => setState(() => selected = date),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() => selected = dayOnly(c.clock())),
                child: const Text('К сегодняшнему дню'),
              ),
            ],
          ),
        ),
        _Section(key == c.today ? 'Сегодня' : _dateLabel(selected)),
        if (key.compareTo(c.today) >= 0) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => _planDialog(context, c, selected),
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: Text(
                plan == null ? 'Собрать план на этот день' : 'Пересобрать план',
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (timeline.isEmpty)
          const _Empty(
            icon: Icons.calendar_month_outlined,
            title: 'Есть место для твоих планов',
            text:
                'Добавь занятое время, затем собери план. Задачи разместятся в свободных интервалах.',
          ),
        ...timeline.map((entry) => entry.widget),
        const SizedBox(height: 14),
        const Text(
          'Встречи добавляются вручную. Между запланированными задачами — перерыв 5 минут.',
          style: TextStyle(fontSize: 12, color: _muted),
        ),
      ],
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.selected,
    required this.controller,
    required this.onTap,
  });
  final DateTime date;
  final DateTime selected;
  final HeroController controller;
  final ValueChanged<DateTime> onTap;
  @override
  Widget build(BuildContext context) {
    final chosen = dayKey(selected) == dayKey(date);
    final occupied =
        controller.data.planFor(dayKey(date))?.slots.isNotEmpty == true ||
        controller.data.blocks.any((b) => b.date == dayKey(date));
    return Semantics(
      label: _dateLabel(date),
      selected: chosen,
      button: true,
      child: Material(
        color: chosen ? _purple : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => onTap(date),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Text(
                  _weekdays[date.weekday - 1],
                  style: TextStyle(
                    color: chosen ? Colors.white70 : _muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: chosen ? Colors.white : _ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 7),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: occupied
                        ? chosen
                              ? Colors.white
                              : _purple
                        : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HabitsPage extends StatelessWidget {
  const _HabitsPage({required this.controller});
  final HeroController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final habits = c.data.habits.where((h) => !h.archived).toList();
    final count = habits.where((h) => h.completedDays.contains(c.today)).length;
    return _Page(
      title: 'Привычки',
      subtitle: 'Регулярность растёт из маленьких повторений.',
      action: FilledButton.icon(
        onPressed: () => _addHabit(context, c),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Новая привычка'),
      ),
      children: [
        _Panel(
          color: const Color(0xFFEEF6F2),
          child: Row(
            children: [
              const Icon(Icons.spa_outlined, color: _green, size: 30),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count из ${habits.length} на сегодня',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Пропустил день? Просто продолжай. Прошлые успехи остаются с тобой.',
                      style: TextStyle(color: _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (habits.isEmpty)
          const _Empty(
            icon: Icons.spa_outlined,
            title: 'Одна привычка — уже начало',
            text:
                'Выбери маленькое ежедневное действие: стакан воды, 5 страниц или короткая прогулка.',
          ),
        for (final h in habits)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _areaColor(h.area).withValues(alpha: .09),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _areaIcon(h.area),
                          color: _areaColor(h.area),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Всего повторений: ${h.completedDays.length}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => c.archiveHabit(h.id),
                        tooltip: 'В архив',
                        icon: const Icon(
                          Icons.archive_outlined,
                          color: _muted,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      for (var i = 6; i >= 0; i--)
                        Expanded(
                          child: Builder(
                            builder: (_) {
                              final now = c.clock();
                              final date = DateTime(
                                now.year,
                                now.month,
                                now.day - i,
                              );
                              final done = h.completedDays.contains(
                                dayKey(date),
                              );
                              return Column(
                                children: [
                                  Text(
                                    _weekdays[date.weekday - 1],
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: done ? _green : _background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: dayKey(date) == c.today
                                            ? _green
                                            : _line,
                                      ),
                                    ),
                                    child: done
                                        ? const Icon(
                                            Icons.check_rounded,
                                            color: Colors.white,
                                            size: 18,
                                          )
                                        : Center(
                                            child: Text(
                                              '${date.day}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: _muted,
                                              ),
                                            ),
                                          ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        key: ValueKey('habit_${h.id}'),
                        onPressed: () => c.completeHabit(
                          h.id,
                          !h.completedDays.contains(c.today),
                        ),
                        icon: Icon(
                          h.completedDays.contains(c.today)
                              ? Icons.check_circle_rounded
                              : Icons.add_rounded,
                          size: 18,
                        ),
                        label: Text(
                          h.completedDays.contains(c.today)
                              ? 'Сегодня получилось · отменить'
                              : 'Получилось сегодня',
                        ),
                      ),
                      if (c.data.gamification)
                        const _Tag('+10 XP за день', color: _green),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ProgressPage extends StatelessWidget {
  const _ProgressPage({required this.controller});
  final HeroController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.clock();
    final done = c.data.tasks.where((t) => t.done).length;
    final streak = currentStreak(c.data.activeDays, now);
    final days = List.generate(
      7,
      (i) => DateTime(now.year, now.month, now.day - 6 + i),
    );
    final counts = [
      for (final d in days)
        c.data.tasks
            .where((t) => t.done && dayKey(t.completedAt!) == dayKey(d))
            .length,
    ];
    final peak = math.max(1, counts.fold<int>(0, math.max));
    final completedPlans = c.data.plans
        .where(
          (p) =>
              p.slots.isNotEmpty &&
              p.slots.every((s) {
                final t = c.data.taskById(s.taskId);
                return t?.completedAt != null &&
                    dayKey(t!.completedAt!) == p.date;
              }),
        )
        .length;
    return _Page(
      title: 'Мой прогресс',
      subtitle: 'Замечай, сколько маленьких шагов уже позади.',
      action: OutlinedButton.icon(
        onPressed: () => _settings(context, c),
        icon: const Icon(Icons.tune_rounded, size: 18),
        label: const Text('Настройки'),
      ),
      children: [
        if (c.data.gamification)
          _Panel(
            color: const Color(0xFFF0EDFD),
            child: Row(
              children: [
                const _HeroBadge(size: 72),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.data.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Уровень ${c.data.level} · ${c.data.totalXp} XP за всё время',
                        style: const TextStyle(color: _purple),
                      ),
                      const SizedBox(height: 15),
                      _XpBar(data: c.data),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (_, constraints) {
            final width = constraints.maxWidth < 480
                ? constraints.maxWidth
                : (constraints.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _StatCard(
                  width: width,
                  label: 'Выполнено задач',
                  value: '$done',
                  icon: Icons.check_circle_outline_rounded,
                  color: _green,
                ),
                _StatCard(
                  width: width,
                  label: 'Текущая серия дней',
                  value: '$streak',
                  icon: Icons.local_fire_department_outlined,
                  color: const Color(0xFFC28B4B),
                ),
                _StatCard(
                  width: width,
                  label: 'Дней с прогрессом',
                  value: '${c.data.activeDays.length}',
                  icon: Icons.wb_sunny_outlined,
                  color: _purple,
                ),
              ],
            );
          },
        ),
        const _Section('Твоя неделя'),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Выполненные задачи за последние 7 дней',
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Semantics(
                          label: '${_dateLabel(days[i])}: ${counts[i]} задач',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${counts[i]}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  height: 8 + 90 * counts[i] / peak,
                                  decoration: BoxDecoration(
                                    color: i == 6
                                        ? _purple
                                        : const Color(0xFFDBD5F8),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _weekdays[days[i].weekday - 1],
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (c.data.gamification) ...[
          const _Section('Маленькие достижения'),
          _Achievement(
            title: 'Первый шаг',
            description: 'Выполнить первую задачу',
            unlocked: done >= 1,
            icon: Icons.flag_outlined,
          ),
          _Achievement(
            title: 'Получилось вернуться',
            description: 'Выполнить задачу из облегчённого плана',
            unlocked: c.data.plans.any(
              (p) =>
                  p.gentle &&
                  p.slots.any((s) {
                    final t = c.data.taskById(s.taskId);
                    return t?.completedAt != null &&
                        dayKey(t!.completedAt!) == p.date &&
                        !t.completedAt!.isBefore(p.generatedAt);
                  }),
            ),
            icon: Icons.favorite_border_rounded,
          ),
          _Achievement(
            title: 'День за днём',
            description: 'Отметить прогресс в 7 разных днях',
            unlocked: c.data.activeDays.length >= 7,
            icon: Icons.wb_sunny_outlined,
          ),
          _Achievement(
            title: 'Дело сделано',
            description: 'Завершить все задачи хотя бы одного плана',
            unlocked: completedPlans >= 1,
            icon: Icons.verified_outlined,
          ),
          const SizedBox(height: 12),
          const Text(
            'Задачи из плана: 20–40 XP по приоритету. Привычка: 10 XP в день. Каждый уровень — 200 XP. Отмена выполнения отменяет и награду.',
            style: TextStyle(fontSize: 12, color: _muted),
          ),
        ],
        const SizedBox(height: 20),
        const Text(
          'Серия показывает дни подряд с задачей или привычкой. После пропуска серия начинается заново, а весь накопленный опыт и история остаются.',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _Achievement extends StatelessWidget {
  const _Achievement({
    required this.title,
    required this.description,
    required this.unlocked,
    required this.icon,
  });
  final String title;
  final String description;
  final bool unlocked;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _Panel(
      padding: 18,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: unlocked ? const Color(0xFFFFF3D7) : _background,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: unlocked ? const Color(0xFFC28B4B) : _muted,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
            size: 20,
            color: unlocked ? _green : _muted,
          ),
        ],
      ),
    ),
  );
}
