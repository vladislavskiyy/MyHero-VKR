import 'dart:convert';

String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

enum LifeArea {
  study('Учёба'),
  work('Работа'),
  personal('Личное'),
  health('Здоровье');

  const LifeArea(this.label);
  final String label;

  static LifeArea suggest(String title) {
    final text = title.toLowerCase();
    if (RegExp(
      r'уч[её]б|лекци|экзамен|диплом|семинар|курсов|вкр',
    ).hasMatch(text)) {
      return study;
    }
    if (RegExp(r'работ|отч[её]т|клиент|созвон|релиз|резюме').hasMatch(text)) {
      return work;
    }
    if (RegExp(r'трениров|прогул|бег|врач|зарядк|спорт').hasMatch(text)) {
      return health;
    }
    return personal;
  }
}

enum TaskPriority {
  low('Можно позже'),
  normal('Обычный'),
  high('Важный');

  const TaskPriority(this.label);
  final String label;
}

class TaskStep {
  const TaskStep(this.title, {this.done = false});
  final String title;
  final bool done;
  Map<String, dynamic> toJson() => {'title': title, 'done': done};
  factory TaskStep.fromJson(Map<String, dynamic> json) =>
      TaskStep(json['title'] as String, done: json['done'] as bool);
}

const _unchanged = Object();

class HeroTask {
  HeroTask({
    required this.id,
    required this.title,
    required this.createdAt,
    this.area = LifeArea.personal,
    this.priority = TaskPriority.normal,
    this.minutes = 25,
    this.dueDate,
    this.completedAt,
    this.earnedXp = 0,
    this.archived = false,
    this.steps = const [],
  }) {
    if (title.trim().isEmpty ||
        title.length > 200 ||
        minutes < 5 ||
        minutes > 480) {
      throw const FormatException('Некорректная задача');
    }
  }

  final String id;
  final String title;
  final DateTime createdAt;
  final LifeArea area;
  final TaskPriority priority;
  final int minutes;
  final String? dueDate;
  final DateTime? completedAt;
  final int earnedXp;
  final bool archived;
  final List<TaskStep> steps;
  bool get done => completedAt != null;
  int get reward => 20 + priority.index * 10;

  HeroTask copyWith({
    String? title,
    LifeArea? area,
    TaskPriority? priority,
    int? minutes,
    Object? dueDate = _unchanged,
    Object? completedAt = _unchanged,
    int? earnedXp,
    bool? archived,
    List<TaskStep>? steps,
  }) => HeroTask(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    area: area ?? this.area,
    priority: priority ?? this.priority,
    minutes: minutes ?? this.minutes,
    dueDate: identical(dueDate, _unchanged) ? this.dueDate : dueDate as String?,
    completedAt: identical(completedAt, _unchanged)
        ? this.completedAt
        : completedAt as DateTime?,
    earnedXp: earnedXp ?? this.earnedXp,
    archived: archived ?? this.archived,
    steps: steps ?? this.steps,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'area': area.name,
    'priority': priority.name,
    'minutes': minutes,
    'dueDate': dueDate,
    'completedAt': completedAt?.toIso8601String(),
    'earnedXp': earnedXp,
    'archived': archived,
    'steps': steps.map((step) => step.toJson()).toList(),
  };

  factory HeroTask.fromJson(Map<String, dynamic> json) => HeroTask(
    id: json['id'] as String,
    title: json['title'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    area: LifeArea.values.byName(json['area'] as String),
    priority: TaskPriority.values.byName(json['priority'] as String),
    minutes: json['minutes'] as int,
    dueDate: json['dueDate'] as String?,
    completedAt: json['completedAt'] == null
        ? null
        : DateTime.parse(json['completedAt'] as String),
    earnedXp: json['earnedXp'] as int,
    archived: json['archived'] as bool,
    steps: (json['steps'] as List)
        .map((e) => TaskStep.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

class Habit {
  Habit({
    required this.id,
    required this.title,
    required this.createdAt,
    this.area = LifeArea.health,
    this.completedDays = const {},
    this.archived = false,
  });
  final String id;
  final String title;
  final DateTime createdAt;
  final LifeArea area;
  final Set<String> completedDays;
  final bool archived;

  Habit copyWith({Set<String>? completedDays, bool? archived}) => Habit(
    id: id,
    title: title,
    createdAt: createdAt,
    area: area,
    completedDays: completedDays ?? this.completedDays,
    archived: archived ?? this.archived,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'area': area.name,
    'completedDays': completedDays.toList()..sort(),
    'archived': archived,
  };

  factory Habit.fromJson(Map<String, dynamic> json) => Habit(
    id: json['id'] as String,
    title: json['title'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    area: LifeArea.values.byName(json['area'] as String),
    completedDays: Set<String>.from(json['completedDays'] as List),
    archived: json['archived'] as bool,
  );
}

class BusyBlock {
  BusyBlock({
    required this.id,
    required this.date,
    required this.title,
    required this.start,
    required this.end,
  }) {
    if (start < 0 || end > 1440 || start >= end) {
      throw const FormatException('Время окончания должно быть позже начала');
    }
  }
  final String id;
  final String date;
  final String title;
  final int start;
  final int end;
  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'title': title,
    'start': start,
    'end': end,
  };
  factory BusyBlock.fromJson(Map<String, dynamic> j) => BusyBlock(
    id: j['id'] as String,
    date: j['date'] as String,
    title: j['title'] as String,
    start: j['start'] as int,
    end: j['end'] as int,
  );
}

class PlanSlot {
  const PlanSlot({
    required this.taskId,
    required this.start,
    required this.end,
  });
  final String taskId;
  final int start;
  final int end;
  Map<String, dynamic> toJson() => {
    'taskId': taskId,
    'start': start,
    'end': end,
  };
  factory PlanSlot.fromJson(Map<String, dynamic> j) => PlanSlot(
    taskId: j['taskId'] as String,
    start: j['start'] as int,
    end: j['end'] as int,
  );
}

class DayPlan {
  const DayPlan({
    required this.date,
    required this.slots,
    required this.generatedAt,
    required this.budget,
    required this.start,
    required this.end,
    this.gentle = false,
  });
  final String date;
  final List<PlanSlot> slots;
  final DateTime generatedAt;
  final int budget;
  final int start;
  final int end;
  final bool gentle;
  Map<String, dynamic> toJson() => {
    'date': date,
    'slots': slots.map((s) => s.toJson()).toList(),
    'generatedAt': generatedAt.toIso8601String(),
    'budget': budget,
    'start': start,
    'end': end,
    'gentle': gentle,
  };
  factory DayPlan.fromJson(Map<String, dynamic> j) => DayPlan(
    date: j['date'] as String,
    slots: (j['slots'] as List)
        .map((s) => PlanSlot.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList(),
    generatedAt: DateTime.parse(j['generatedAt'] as String),
    budget: j['budget'] as int,
    start: j['start'] as int,
    end: j['end'] as int,
    gentle: j['gentle'] as bool,
  );
}

class ProductEvent {
  const ProductEvent(this.name, this.at, [this.properties = const {}]);
  final String name;
  final DateTime at;
  final Map<String, dynamic> properties;
  Map<String, dynamic> toJson() => {
    'name': name,
    'at': at.toIso8601String(),
    'properties': properties,
  };
  factory ProductEvent.fromJson(Map<String, dynamic> j) => ProductEvent(
    j['name'] as String,
    DateTime.parse(j['at'] as String),
    Map<String, dynamic>.from(j['properties'] as Map),
  );
}

class AppData {
  const AppData({
    this.name = '',
    this.onboarded = false,
    this.gamification = true,
    this.dailyBudget = 120,
    this.tasks = const [],
    this.habits = const [],
    this.blocks = const [],
    this.plans = const [],
    this.events = const [],
  });
  final String name;
  final bool onboarded;
  final bool gamification;
  final int dailyBudget;
  final List<HeroTask> tasks;
  final List<Habit> habits;
  final List<BusyBlock> blocks;
  final List<DayPlan> plans;
  final List<ProductEvent> events;

  HeroTask? taskById(String id) {
    for (final task in tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  DayPlan? planFor(String date) {
    for (final plan in plans) {
      if (plan.date == date) return plan;
    }
    return null;
  }

  int get totalXp =>
      tasks.fold(0, (sum, t) => sum + t.earnedXp) +
      habits.fold(0, (sum, h) => sum + h.completedDays.length * 10);
  int get level => 1 + totalXp ~/ 200;
  int get levelXp => totalXp % 200;
  Set<String> get activeDays => {
    for (final t in tasks)
      if (t.done) dayKey(t.completedAt!),
    for (final h in habits) ...h.completedDays,
  };

  AppData copyWith({
    String? name,
    bool? onboarded,
    bool? gamification,
    int? dailyBudget,
    List<HeroTask>? tasks,
    List<Habit>? habits,
    List<BusyBlock>? blocks,
    List<DayPlan>? plans,
    List<ProductEvent>? events,
  }) => AppData(
    name: name ?? this.name,
    onboarded: onboarded ?? this.onboarded,
    gamification: gamification ?? this.gamification,
    dailyBudget: dailyBudget ?? this.dailyBudget,
    tasks: tasks ?? this.tasks,
    habits: habits ?? this.habits,
    blocks: blocks ?? this.blocks,
    plans: plans ?? this.plans,
    events: events ?? this.events,
  );

  Map<String, dynamic> toJson() => {
    'schemaVersion': 1,
    'name': name,
    'onboarded': onboarded,
    'gamification': gamification,
    'dailyBudget': dailyBudget,
    'tasks': tasks.map((t) => t.toJson()).toList(),
    'habits': habits.map((h) => h.toJson()).toList(),
    'blocks': blocks.map((b) => b.toJson()).toList(),
    'plans': plans.map((p) => p.toJson()).toList(),
    'events': events.map((e) => e.toJson()).toList(),
  };

  String encode() => jsonEncode(toJson());

  factory AppData.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['schemaVersion'] != 1) {
      throw const FormatException('Эта версия данных пока не поддерживается');
    }
    List<T> read<T>(String key, T Function(Map<String, dynamic>) parse) =>
        (j[key] as List)
            .map((e) => parse(Map<String, dynamic>.from(e as Map)))
            .toList();
    final data = AppData(
      name: j['name'] as String,
      onboarded: j['onboarded'] as bool,
      gamification: j['gamification'] as bool,
      dailyBudget: j['dailyBudget'] as int,
      tasks: read('tasks', HeroTask.fromJson),
      habits: read('habits', Habit.fromJson),
      blocks: read('blocks', BusyBlock.fromJson),
      plans: read('plans', DayPlan.fromJson),
      events: read('events', ProductEvent.fromJson),
    );
    if (data.tasks.map((t) => t.id).toSet().length != data.tasks.length ||
        data.habits.map((h) => h.id).toSet().length != data.habits.length ||
        data.plans.map((p) => p.date).toSet().length != data.plans.length ||
        data.dailyBudget < 15 ||
        data.dailyBudget > 480) {
      throw const FormatException('Некорректные данные MyHero');
    }
    return data;
  }
}

/// A current streak allows today to remain unfinished until the day ends.
int currentStreak(Set<String> days, DateTime now) {
  var cursor = dayOnly(now);
  if (!days.contains(dayKey(cursor))) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  var count = 0;
  while (days.contains(dayKey(cursor))) {
    count++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return count;
}
