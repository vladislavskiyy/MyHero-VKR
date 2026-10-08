import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:uuid/uuid.dart';

import '../data/ai_service.dart';
import '../data/repository.dart';
import '../domain/models.dart';
import '../domain/planner.dart';

class SessionController extends ChangeNotifier {
  SessionController(
    this.repository,
    this.ai, {
    this.analytics,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now {
    _errorSubscription = repository.errors.listen((message) {
      error = message;
      _notify();
    });
    _subscription = repository.watch().listen((value) {
      snapshot = value;
      loaded = true;
      _notify();
      unawaited(materialize());
    });
  }
  final HeroRepository repository;
  final AiService ai;
  final FirebaseAnalytics? analytics;
  final DateTime Function() clock;
  HeroSnapshot snapshot = const HeroSnapshot();
  bool loaded = false, _disposed = false, _materializing = false;
  String? error;
  DateTime? planningStarted;
  final _uuid = const Uuid();
  late final StreamSubscription _subscription, _errorSubscription;
  final _materialized = <String>{};
  DateTime get now => clock();
  DayPlan? get todayPlan =>
      snapshot.plans.where((p) => p.date == dayKey(now)).firstOrNull;
  ProgressStats get progress => ProgressStats(snapshot.completions, now);
  HeroTask? task(String id) =>
      snapshot.tasks.where((t) => t.id == id).firstOrNull;
  bool get needsRecovery {
    final yesterday = dayKey(DateTime(now.year, now.month, now.day - 1));
    final hadPriorTasks = snapshot.tasks.any(
      (t) => t.createdAt.isBefore(dayStart(now)),
    );
    return hadPriorTasks &&
        !snapshot.completions.any((c) => c.active && c.day == yesterday) &&
        !snapshot.completions.any((c) => c.active && c.day == dayKey(now));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> materialize() async {
    if (_materializing || !loaded) return;
    final occurrences = occurrencesFor(
      now,
      snapshot.tasks,
    ).where((t) => !_materialized.contains(t.id)).toList();
    if (occurrences.isEmpty) return;
    _materializing = true;
    _materialized.addAll(occurrences.map((t) => t.id));
    try {
      await repository.write(
        occurrences.map((t) => Mutation('tasks', t.id, t.toJson())).toList(),
      );
    } catch (_) {
      _materialized.removeAll(occurrences.map((t) => t.id));
      error = 'Не удалось создать повторяющиеся задачи';
      _notify();
    } finally {
      _materializing = false;
    }
  }

  void startPlanning() {
    planningStarted ??= now;
  }

  Future<void> saveTask(HeroTask task) async {
    if (task.title.trim().isEmpty ||
        task.title.length > 200 ||
        (task.minutes != null && (task.minutes! < 5 || task.minutes! > 1440))) {
      throw StateError('Название: 1–200 символов; длительность: 5–1440 минут.');
    }
    startPlanning();
    final isNew = this.task(task.id) == null;
    final writes = [Mutation('tasks', task.id, task.toJson())];
    final previousTask = this.task(task.id);
    final plan = todayPlan;
    if (plan != null &&
        !snapshot.doneIds.contains(task.id) &&
        (task.isTemplate ||
            previousTask?.estimatedMinutes != task.estimatedMinutes)) {
      writes.add(
        Mutation('plans', plan.date, {
          ...plan.toJson(),
          'blocks': plan.blocks
              .where((b) => b.taskId != task.id)
              .map((b) => b.toJson())
              .toList(),
        }),
      );
    }
    await repository.write(writes);
    await event(isNew ? 'task_created' : 'task_edited', {
      'category': task.category,
      'repeating': task.isTemplate ? 1 : 0,
    });
  }

  HeroTask newTask(String title) =>
      HeroTask(id: _uuid.v4(), title: title.trim(), createdAt: now);
  Future<void> archive(HeroTask task) async {
    final updated = task.change({'archived': true});
    final writes = [Mutation('tasks', task.id, updated.toJson())];
    final plan = todayPlan;
    if (plan != null) {
      final blocks = plan.blocks
          .where(
            (b) => b.taskId != task.id || snapshot.doneIds.contains(task.id),
          )
          .toList();
      writes.add(
        Mutation('plans', plan.date, {
          ...plan.toJson(),
          'blocks': blocks.map((b) => b.toJson()).toList(),
        }),
      );
    }
    await repository.write(writes);
    await event('task_archived', {});
  }

  PlanResult preview({bool recovery = false, List<FreeWindow>? windows}) {
    startPlanning();
    final stopwatch = Stopwatch()..start();
    final result = const DayPlanner().generate(
      now: now,
      tasks: snapshot.tasks,
      windows: windows ?? snapshot.settings.windows,
      doneIds: snapshot.doneIds,
      previous: todayPlan,
      recovery: recovery,
    );
    unawaited(
      event('plan_generated', {
        'duration_ms': stopwatch.elapsedMilliseconds,
        'recovery': recovery ? 1 : 0,
      }),
    );
    return result;
  }

  Future<void> confirm(DayPlan draft, {bool adjustment = false}) async {
    if (draft.date != dayKey(now)) {
      throw StateError('Начался новый день. Соберите актуальный план.');
    }
    if (DayPlanner.overlaps(draft.blocks)) {
      throw StateError('Блоки пересекаются. Пересоберите план.');
    }
    final previous = todayPlan;
    final original = previous?.confirmed == true
        ? previous!.originalTaskIds
        : draft.blocks.map((b) => b.taskId).toList();
    final plan = DayPlan(
      date: draft.date,
      blocks: draft.blocks,
      version: (previous?.version ?? 0) + 1,
      originalTaskIds: original,
      confirmed: true,
      recovery: draft.recovery,
    );
    final ids = plan.blocks.map((b) => b.taskId).toSet();
    final removed =
        previous?.blocks.where(
          (b) =>
              !ids.contains(b.taskId) && !snapshot.doneIds.contains(b.taskId),
        ) ??
        <PlanBlock>[];
    await repository.write([
      Mutation('plans', plan.date, plan.toJson()),
      Mutation('planVersions', '${plan.date}_${_uuid.v4()}', plan.toJson()),
      for (final b in removed)
        if (task(b.taskId) != null)
          Mutation(
            'tasks',
            b.taskId,
            task(b.taskId)!
                .change({'deferrals': task(b.taskId)!.deferrals + 1})
                .toJson(),
          ),
    ]);
    if (adjustment) {
      await event('plan_adjusted', {'count': plan.blocks.length});
    } else {
      await event('plan_confirmed', {
        'count': plan.blocks.length,
        'recovery': plan.recovery ? 1 : 0,
        'time_to_plan_ms': now
            .difference(planningStarted ?? now)
            .inMilliseconds,
      });
      planningStarted = null;
    }
  }

  Future<void> moveBlock(PlanBlock block, DateTime start) async {
    final plan = todayPlan;
    if (plan == null || snapshot.doneIds.contains(block.taskId)) return;
    final replacement = PlanBlock(
      taskId: block.taskId,
      start: start,
      end: start.add(Duration(minutes: block.minutes)),
      pinned: true,
    );
    if (start.isBefore(now) ||
        !snapshot.settings.windows.any(
          (w) =>
              !start.isBefore(dayAt(now, w.start)) &&
              !replacement.end.isAfter(dayAt(now, w.end)),
        )) {
      throw StateError('Блок должен помещаться в свободное окно');
    }
    final blocks =
        plan.blocks
            .map((b) => b.taskId == block.taskId ? replacement : b)
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    if (DayPlanner.overlaps(blocks)) {
      throw StateError('Это время уже занято другой задачей');
    }
    await confirm(
      DayPlan(date: plan.date, blocks: blocks, recovery: plan.recovery),
      adjustment: true,
    );
  }

  Future<void> togglePin(PlanBlock block) async {
    final plan = todayPlan!;
    final blocks = plan.blocks
        .map(
          (b) => b.taskId == block.taskId
              ? PlanBlock(
                  taskId: b.taskId,
                  start: b.start,
                  end: b.end,
                  pinned: !b.pinned,
                )
              : b,
        )
        .toList();
    await confirm(
      DayPlan(date: plan.date, blocks: blocks, recovery: plan.recovery),
      adjustment: true,
    );
  }

  Future<void> toggleDone(String taskId) async {
    if (snapshot.parentIds.contains(taskId) ||
        !(todayPlan?.blocks.any((b) => b.taskId == taskId) ?? false)) {
      return;
    }
    final existing = snapshot.completions
        .where((c) => c.taskId == taskId)
        .firstOrNull;
    final completion = Completion(
      taskId: taskId,
      day: existing?.active == true ? existing!.day : dayKey(now),
      at: now,
      active: !(existing?.active ?? false),
    );
    await repository.write([
      Mutation('completions', taskId, completion.toJson()),
    ]);
    await event(completion.active ? 'task_completed' : 'completion_undone', {
      'plan_day': todayPlan!.date,
    });
  }

  Future<void> addSteps(
    HeroTask parent,
    List<MicroStep> steps, {
    required bool fromAi,
  }) async {
    if (steps.isEmpty) return;
    final plan = todayPlan;
    final writes = <Mutation>[
      for (final step in steps)
        Mutation(
          'tasks',
          '${parent.id}_${_uuid.v4()}',
          newTask(step.title).change({
            'parentId': parent.id,
            'category': parent.category,
            'deadline': parent.deadline == null
                ? null
                : dayKey(parent.deadline!),
            'minutes': step.minutes,
            'priority': parent.priority,
          }).toJson(),
        ),
    ];
    // Document id and payload id must be identical for stable completion keys.
    final normalized = writes
        .map((m) => Mutation(m.collection, m.id, {...m.data, 'id': m.id}))
        .toList();
    final completion = snapshot.completions
        .where((c) => c.taskId == parent.id)
        .firstOrNull;
    if (completion != null) {
      normalized.add(
        Mutation('completions', parent.id, {
          ...completion.toJson(),
          'rewarded': false,
        }),
      );
    }
    if (plan != null) {
      normalized.add(
        Mutation('plans', plan.date, {
          ...plan.toJson(),
          'blocks': plan.blocks
              .where((b) => b.taskId != parent.id)
              .map((b) => b.toJson())
              .toList(),
        }),
      );
    }
    await repository.write(normalized);
    await event(fromAi ? 'ai_steps_accepted' : 'manual_steps_added', {
      'count': steps.length,
    });
  }

  Future<void> settings(UserSettings settings) async {
    await repository.write([Mutation('settings', 'main', settings.toJson())]);
  }

  Future<void> event(String name, Map<String, Object> values) async {
    // Only allow controlled metadata; never send user-entered text to analytics.
    try {
      await repository.write([
        Mutation('events', _uuid.v4(), {
          'name': name,
          'at': now.toUtc().toIso8601String(),
          'day': dayKey(now),
          'values': values,
        }),
      ]);
      await analytics?.logEvent(name: name, parameters: values);
    } catch (_) {
      /* Telemetry must not interrupt task capture. */
    }
  }

  void clearError() {
    error = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    unawaited(_errorSubscription.cancel());
    unawaited(repository.dispose());
    super.dispose();
  }
}

