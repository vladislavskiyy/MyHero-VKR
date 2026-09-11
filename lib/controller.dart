import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'data/store.dart';
import 'domain/models.dart';
import 'domain/planner.dart';

class HeroController extends ChangeNotifier {
  HeroController({
    required this.store,
    AppData? initial,
    DateTime Function()? clock,
  }) : data = initial ?? const AppData(),
       clock = clock ?? DateTime.now;
  final AppStore store;
  final DateTime Function() clock;
  AppData data;
  bool saving = false;
  String? error;
  bool _disposed = false;
  Future<void> _queue = Future.value();
  final _random = Random.secure();
  String newId() =>
      '${clock().microsecondsSinceEpoch}-${_random.nextInt(0x7fffffff)}';
  String get today => dayKey(clock());

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void refreshDate() => _notify();
  void dismissError() {
    error = null;
    _notify();
  }

  Future<bool> _update(AppData Function(AppData) change) {
    final result = Completer<bool>();
    // Calculate against the latest committed state, including when taps overlap.
    _queue = _queue.then((_) async {
      saving = true;
      _notify();
      try {
        final next = change(data);
        await store.write(next);
        data = next;
        error = null;
        result.complete(true);
      } catch (_) {
        error =
            'Не удалось сохранить изменения. Повтори действие. Предыдущие данные сохранены.';
        result.complete(false);
      } finally {
        saving = false;
        _notify();
      }
    });
    return result.future;
  }

  AppData _event(
    AppData state,
    String name, [
    Map<String, dynamic> properties = const {},
  ]) {
    final events = [...state.events, ProductEvent(name, clock(), properties)];
    return state.copyWith(
      events: events.length > 2000
          ? events.sublist(events.length - 2000)
          : events,
    );
  }

  Future<bool> onboard({
    required String name,
    required int budget,
    required bool gamification,
    required bool examples,
  }) => _update((state) {
    var next = state.copyWith(
      name: name.trim().isEmpty ? 'Герой' : name.trim(),
      onboarded: true,
      dailyBudget: budget,
      gamification: gamification,
    );
    if (examples && state.tasks.isEmpty) {
      final now = clock();
      next = next.copyWith(
        tasks: [
          HeroTask(
            id: newId(),
            title: 'Сделать первый шаг по своему проекту',
            createdAt: now,
            area: LifeArea.work,
            priority: TaskPriority.high,
            minutes: 25,
            dueDate: dayKey(now),
            steps: const [
              TaskStep('Выбрать один небольшой результат'),
              TaskStep('Поработать над ним 20 минут'),
            ],
          ),
          HeroTask(
            id: newId(),
            title: 'Разобрать конспект лекции',
            createdAt: now,
            area: LifeArea.study,
            minutes: 30,
          ),
          HeroTask(
            id: newId(),
            title: 'Выйти на короткую прогулку',
            createdAt: now,
            area: LifeArea.health,
            minutes: 15,
          ),
        ],
        habits: [
          Habit(
            id: newId(),
            title: 'Прочитать 5 страниц',
            createdAt: now,
            area: LifeArea.personal,
          ),
        ],
      );
    }
    return _event(next, 'onboarding_completed', {'examples': examples});
  });

  Future<bool> settings({
    required String name,
    required int budget,
    required bool gamification,
  }) => _update(
    (s) => s.copyWith(
      name: name.trim().isEmpty ? 'Герой' : name.trim(),
      dailyBudget: budget,
      gamification: gamification,
    ),
  );

  Future<bool> addQuickTasks(String text) => _update((state) {
    final titles = text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (titles.isEmpty ||
        titles.length > 50 ||
        titles.any((s) => s.length > 200)) {
      throw const FormatException('Добавь от 1 до 50 коротких задач');
    }
    final tasks = titles
        .map(
          (title) => HeroTask(
            id: newId(),
            title: title,
            createdAt: clock(),
            area: LifeArea.suggest(title),
          ),
        )
        .toList();
    return _event(
      state.copyWith(tasks: [...state.tasks, ...tasks]),
      'task_created',
      {'count': tasks.length, 'source': 'quick_add'},
    );
  });

  Future<bool> saveTask(HeroTask task) => _update((state) {
    final previous = state.taskById(task.id);
    final tasks = previous == null
        ? [...state.tasks, task]
        : [
            for (final t in state.tasks)
              if (t.id == task.id)
                task.copyWith(
                  completedAt: t.completedAt,
                  earnedXp: t.earnedXp,
                  archived: t.archived,
                )
              else
                t,
          ];
    var next = state.copyWith(tasks: tasks);
    if (previous != null &&
        !previous.done &&
        (previous.minutes != task.minutes ||
            previous.dueDate != task.dueDate ||
            previous.priority != task.priority)) {
      next = _removeFromPendingPlans(next, task.id);
    }
    return _event(next, previous == null ? 'task_created' : 'task_edited', {
      'source': 'editor',
    });
  });

  AppData _removeFromPendingPlans(AppData state, String id) => state.copyWith(
    plans: [
      for (final p in state.plans)
        if (p.date.compareTo(today) >= 0)
          DayPlan(
            date: p.date,
            slots: p.slots.where((s) => s.taskId != id).toList(),
            generatedAt: p.generatedAt,
            budget: p.budget,
            start: p.start,
            end: p.end,
            gentle: p.gentle,
          )
        else
          p,
    ],
  );

  Future<bool> archiveTask(String id) => _update((state) {
    final task = state.taskById(id);
    if (task == null) return state;
    final next = state.copyWith(
      tasks: [
        for (final t in state.tasks)
          if (t.id == id) t.copyWith(archived: true) else t,
      ],
    );
    return task.done ? next : _removeFromPendingPlans(next, id);
  });

  Future<bool> completeTask(String id, bool done) => _update((state) {
    final task = state.taskById(id);
    if (task == null || task.archived || task.done == done) return state;
    final planned =
        state.planFor(today)?.slots.any((s) => s.taskId == id) ?? false;
    final updated = task.copyWith(
      completedAt: done ? clock() : null,
      earnedXp: done && planned ? task.reward : 0,
    );
    return _event(
      state.copyWith(
        tasks: [
          for (final t in state.tasks)
            if (t.id == id) updated else t,
        ],
      ),
      done ? 'task_completed' : 'task_reopened',
      {'planned': planned, 'xp': updated.earnedXp},
    );
  });

  Future<bool> completeStep(String taskId, int index, bool done) => _update((
    state,
  ) {
    final task = state.taskById(taskId);
    if (task == null || index < 0 || index >= task.steps.length) return state;
    final steps = [...task.steps];
    steps[index] = TaskStep(steps[index].title, done: done);
    return state.copyWith(
      tasks: [
        for (final t in state.tasks)
          if (t.id == taskId) t.copyWith(steps: steps) else t,
      ],
    );
  });

  Future<bool> buildPlan({
    required DateTime date,
    required int start,
    required int end,
    required int budget,
    bool gentle = false,
  }) => _update((state) {
    final stopwatch = Stopwatch()..start();
    final result = const DayPlanner().build(
      data: state,
      date: date,
      now: clock(),
      start: start,
      end: end,
      budget: budget,
      gentle: gentle,
    );
    stopwatch.stop();
    return _event(
      state.copyWith(
        plans: [
          for (final plan in state.plans)
            if (plan.date != dayKey(date)) plan,
          result.plan,
        ],
      ),
      gentle ? 'recovery_plan_created' : 'plan_created',
      {
        'date': dayKey(date),
        'tasks': result.plan.slots.length,
        'unscheduled': result.unscheduled.length,
        'generation_ms': stopwatch.elapsedMilliseconds,
      },
    );
  });

  Future<bool> addBlock(BusyBlock block) => _update((state) {
    final plan = state.planFor(block.date);
    // New calendar constraints invalidate pending slots; completed work stays.
    final next = state.copyWith(
      blocks: [...state.blocks, block],
      plans: [
        for (final p in state.plans)
          if (p.date == block.date)
            DayPlan(
              date: p.date,
              slots: [
                for (final slot in p.slots)
                  if (state.taskById(slot.taskId)?.done == true) slot,
              ],
              generatedAt: p.generatedAt,
              budget: p.budget,
              start: p.start,
              end: p.end,
              gentle: p.gentle,
            )
          else
            p,
      ],
    );
    return _event(next, 'calendar_block_created', {
      'plan_invalidated': plan != null,
    });
  });

  Future<bool> removeBlock(String id) => _update(
    (state) =>
        state.copyWith(blocks: state.blocks.where((b) => b.id != id).toList()),
  );

  Future<bool> addHabit(String title, LifeArea area) => _update((state) {
    if (title.trim().isEmpty || title.trim().length > 100) {
      throw const FormatException();
    }
    return state.copyWith(
      habits: [
        ...state.habits,
        Habit(id: newId(), title: title.trim(), createdAt: clock(), area: area),
      ],
    );
  });

  Future<bool> completeHabit(String id, bool done) => _update(
    (state) => _event(
      state.copyWith(
        habits: [
          for (final h in state.habits)
            if (h.id == id && !h.archived)
              h.copyWith(
                completedDays: done
                    ? {...h.completedDays, today}
                    : ({...h.completedDays}..remove(today)),
              )
            else
              h,
        ],
      ),
      done ? 'habit_completed' : 'habit_reopened',
    ),
  );

  Future<bool> archiveHabit(String id) => _update(
    (s) => s.copyWith(
      habits: [
        for (final h in s.habits)
          if (h.id == id) h.copyWith(archived: true) else h,
      ],
    ),
  );

  Future<bool> restoreTask(String id) => _update(
    (s) => s.copyWith(
      tasks: [
        for (final t in s.tasks)
          if (t.id == id) t.copyWith(archived: false) else t,
      ],
    ),
  );

  Future<bool> restoreHabit(String id) => _update(
    (s) => s.copyWith(
      habits: [
        for (final h in s.habits)
          if (h.id == id) h.copyWith(archived: false) else h,
      ],
    ),
  );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
