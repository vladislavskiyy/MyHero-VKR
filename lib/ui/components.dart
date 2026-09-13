part of 'app.dart';

String _time(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
String _duration(int minutes) => minutes < 60
    ? '$minutes мин'
    : '${minutes ~/ 60} ч${minutes % 60 == 0 ? '' : ' ${minutes % 60} мин'}';
const _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];
const _weekdays = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];
String _dateLabel(DateTime date) => '${date.day} ${_months[date.month - 1]}';
Color _areaColor(LifeArea area) => switch (area) {
  LifeArea.study => const Color(0xFF8170D5),
  LifeArea.work => const Color(0xFF5387BF),
  LifeArea.personal => const Color(0xFFC28B4B),
  LifeArea.health => _green,
};
IconData _areaIcon(LifeArea area) => switch (area) {
  LifeArea.study => Icons.school_outlined,
  LifeArea.work => Icons.work_outline_rounded,
  LifeArea.personal => Icons.coffee_outlined,
  LifeArea.health => Icons.favorite_border_rounded,
};
void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class _Brand extends StatelessWidget {
  const _Brand({this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: small ? 30 : 36,
          height: small ? 30 : 36,
          decoration: BoxDecoration(
            color: _purple,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            Icons.bolt_rounded,
            color: Colors.white,
            size: small ? 22 : 27,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'MyHero',
          style: TextStyle(
            fontSize: small ? 21 : 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
      ],
    ),
  );
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({this.size = 70});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Эмблема героя',
    image: true,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB6A8F9), Color(0xFF6C5ACB)],
        ),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: .15),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.shield_rounded,
            size: size * .71,
            color: Colors.white.withValues(alpha: .28),
          ),
          Icon(
            Icons.bolt_rounded,
            size: size * .48,
            color: const Color(0xFFFFE9A3),
          ),
        ],
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.color = Colors.white,
    this.padding = 22,
  });
  final Widget child;
  final Color color;
  final double padding;
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: _line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: EdgeInsets.all(padding), child: child),
  );
}

class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.subtitle,
    required this.children,
    this.action,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        wide ? 36 : 20,
        wide ? 36 : 24,
        wide ? 36 : 20,
        32,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(subtitle, style: const TextStyle(color: _muted)),
                ],
              ),
            ),
            if (wide && action != null) ...[const SizedBox(width: 16), action!],
          ],
        ),
        if (!wide && action != null) ...[
          const SizedBox(height: 16),
          Align(alignment: Alignment.centerLeft, child: action!),
        ],
        const SizedBox(height: 26),
        ...children,
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.color = _purple, this.icon});
  final String text;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => _Panel(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF1EEFF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, color: _purple, size: 30),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 370),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted),
              ),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    ),
  );
}

class _XpBar extends StatelessWidget {
  const _XpBar({required this.data});
  final AppData data;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LinearProgressIndicator(
          value: data.levelXp / 200,
          minHeight: 7,
          backgroundColor: const Color(0xFFE8E3FB),
        ),
      ),
      const SizedBox(height: 7),
      Text(
        '${data.levelXp} / 200 XP до уровня ${data.level + 1}',
        style: const TextStyle(fontSize: 11, color: _muted),
      ),
    ],
  );
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.controller,
    this.slot,
    this.date,
    this.number,
  });
  final HeroTask task;
  final HeroController controller;
  final PlanSlot? slot;
  final String? date;
  final int? number;
  @override
  Widget build(BuildContext context) {
    final doneHere =
        task.done && (date == null || dayKey(task.completedAt!) == date);
    final canToggle =
        !task.archived && (date == null || date == controller.today);
    final overdue =
        !task.done &&
        task.dueDate != null &&
        task.dueDate!.compareTo(controller.today) < 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Panel(
        padding: 14,
        color: doneHere ? const Color(0xFFFAFBFA) : Colors.white,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Checkbox(
                key: ValueKey('complete_${task.id}'),
                value: doneHere,
                semanticLabel:
                    '${doneHere ? 'Вернуть' : 'Выполнить'} ${task.title}',
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                onChanged: canToggle
                    ? (v) async {
                        final ok = await controller.completeTask(
                          task.id,
                          v ?? false,
                        );
                        if (context.mounted && ok && v == true) {
                          final xp =
                              controller.data.taskById(task.id)?.earnedXp ?? 0;
                          _toast(
                            context,
                            controller.data.gamification && xp > 0
                                ? 'Маленькая победа! +$xp XP'
                                : 'Готово. Ещё одно дело позади.',
                          );
                        }
                      }
                    : null,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _taskDetails(context, controller, task.id),
                child: Padding(
                  padding: const EdgeInsets.only(top: 7, bottom: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (slot != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            '${_time(slot!.start)} – ${_time(slot!.end)}${number == null ? '' : '   ·   Фокус $number'}',
                            style: TextStyle(
                              color: number == null ? _muted : _purple,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: doneHere
                              ? TextDecoration.lineThrough
                              : null,
                          color: doneHere ? _muted : _ink,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _Tag(
                            task.area.label,
                            color: _areaColor(task.area),
                            icon: _areaIcon(task.area),
                          ),
                          _Tag(
                            _duration(task.minutes),
                            color: _muted,
                            icon: Icons.schedule_rounded,
                          ),
                          if (task.priority == TaskPriority.high)
                            const _Tag('Важно', color: Color(0xFFC68B41)),
                          if (task.dueDate != null)
                            _Tag(
                              '${overdue ? 'Просрочено · ' : 'До '}${_dateLabel(DateTime.parse(task.dueDate!))}',
                              color: overdue ? const Color(0xFFB96A5A) : _muted,
                            ),
                          if (task.steps.isNotEmpty)
                            _Tag(
                              '${task.steps.where((s) => s.done).length}/${task.steps.length} шагов',
                              color: _muted,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Действия с задачей',
              icon: const Icon(Icons.more_horiz_rounded, color: _muted),
              onSelected: (value) async {
                if (value == 'edit') {
                  _editTask(context, controller, task: task);
                }
                if (value == 'archive') {
                  final ok = await controller.archiveTask(task.id);
                  if (context.mounted && ok) {
                    _toast(
                      context,
                      'Задача в архиве. Её можно вернуть в настройках.',
                    );
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Редактировать')),
                PopupMenuItem(value: 'archive', child: Text('В архив')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
