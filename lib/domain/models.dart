typedef Json = Map<String, dynamic>;

String dayKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime dayStart(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime dayAt(DateTime day, int minutes) =>
    DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
String clockLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class HeroTask {
  const HeroTask({
    required this.id,
    required this.title,
    required this.createdAt,
    this.category = 'Личное',
    this.deadline,
    this.minutes,
    this.priority = 1,
    this.deferrals = 0,
    this.archived = false,
    this.parentId,
    this.repeatDays = const [],
    this.occurrenceDate,
    this.ruleId,
  });
  final String id, title, category;
  final DateTime createdAt;
  final DateTime? deadline;
  final int? minutes;
  final int priority, deferrals;
  final bool archived;
  final String? parentId, occurrenceDate, ruleId;
  final List<int> repeatDays;
  bool get isTemplate => repeatDays.isNotEmpty && ruleId == null;
  int get estimatedMinutes => minutes ?? 25;

  Json toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'deadline': deadline == null ? null : dayKey(deadline!),
    'minutes': minutes,
    'priority': priority,
    'deferrals': deferrals,
    'archived': archived,
    'parentId': parentId,
    'repeatDays': repeatDays,
    'occurrenceDate': occurrenceDate,
    'ruleId': ruleId,
  };
  factory HeroTask.fromJson(Json j) => HeroTask(
    id: j['id'],
    title: j['title'],
    createdAt: DateTime.parse(j['createdAt']).toLocal(),
    category: j['category'] ?? 'Личное',
    deadline: j['deadline'] == null ? null : DateTime.parse(j['deadline']),
    minutes: j['minutes'],
    priority: j['priority'] ?? 1,
    deferrals: j['deferrals'] ?? 0,
    archived: j['archived'] ?? false,
    parentId: j['parentId'],
    repeatDays: List<int>.from(j['repeatDays'] ?? []),
    occurrenceDate: j['occurrenceDate'],
    ruleId: j['ruleId'],
  );
  HeroTask change(Json changes) => HeroTask.fromJson({...toJson(), ...changes});
}

class FreeWindow {
  const FreeWindow(this.start, this.end);
  final int start, end;
  Json toJson() => {'start': start, 'end': end};
  factory FreeWindow.fromJson(Json j) => FreeWindow(j['start'], j['end']);
}

class UserSettings {
  const UserSettings({
    this.windows = const [
      FreeWindow(9 * 60, 12 * 60),
      FreeWindow(14 * 60, 18 * 60),
    ],
    this.gamification = true,
    this.notifications = false,
    this.planningMinute = 8 * 60 + 30,
    this.quietStart = 22 * 60,
    this.quietEnd = 8 * 60,
    this.onboarded = false,
  });
  final List<FreeWindow> windows;
  final bool gamification, notifications, onboarded;
  final int planningMinute, quietStart, quietEnd;
  Json toJson() => {
    'windows': windows.map((w) => w.toJson()).toList(),
    'gamification': gamification,
    'notifications': notifications,
    'planningMinute': planningMinute,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'onboarded': onboarded,
  };
  factory UserSettings.fromJson(Json j) => UserSettings(
    windows: (j['windows'] as List? ?? [])
        .map((w) => FreeWindow.fromJson(Map<String, dynamic>.from(w)))
        .toList(),
    gamification: j['gamification'] ?? true,
    notifications: j['notifications'] ?? false,
    planningMinute: j['planningMinute'] ?? 510,
    quietStart: j['quietStart'] ?? 1320,
    quietEnd: j['quietEnd'] ?? 480,
    onboarded: j['onboarded'] ?? false,
  );
  UserSettings change(Json values) =>
      UserSettings.fromJson({...toJson(), ...values});
}

class PlanBlock {
  const PlanBlock({
    required this.taskId,
    required this.start,
    required this.end,
    this.pinned = false,
  });
  final String taskId;
  final DateTime start, end;
  final bool pinned;
  int get minutes => end.difference(start).inMinutes;
  Json toJson() => {
    'taskId': taskId,
    'start': start.toUtc().toIso8601String(),
    'end': end.toUtc().toIso8601String(),
    'pinned': pinned,
  };
  factory PlanBlock.fromJson(Json j) => PlanBlock(
    taskId: j['taskId'],
    start: DateTime.parse(j['start']).toLocal(),
    end: DateTime.parse(j['end']).toLocal(),
    pinned: j['pinned'] ?? false,
  );
}

class DayPlan {
  const DayPlan({
    required this.date,
    required this.blocks,
    this.version = 0,
    this.originalTaskIds = const [],
    this.confirmed = false,
    this.recovery = false,
  });
  final String date;
  final List<PlanBlock> blocks;
  final int version;
  final List<String> originalTaskIds;
  final bool confirmed, recovery;
  Json toJson() => {
    'date': date,
    'blocks': blocks.map((b) => b.toJson()).toList(),
    'version': version,
    'originalTaskIds': originalTaskIds,
    'confirmed': confirmed,
    'recovery': recovery,
  };
  factory DayPlan.fromJson(Json j) => DayPlan(
    date: j['date'],
    blocks: (j['blocks'] as List)
        .map((b) => PlanBlock.fromJson(Map<String, dynamic>.from(b)))
        .toList(),
    version: j['version'] ?? 0,
    originalTaskIds: List<String>.from(j['originalTaskIds'] ?? []),
    confirmed: j['confirmed'] ?? false,
    recovery: j['recovery'] ?? false,
  );
}

class Completion {
  const Completion({
    required this.taskId,
    required this.day,
    required this.at,
    this.active = true,
    this.rewarded = true,
  });
  final String taskId, day;
  final DateTime at;
  final bool active, rewarded;
  Json toJson() => {
    'taskId': taskId,
    'day': day,
    'at': at.toUtc().toIso8601String(),
    'active': active,
    'rewarded': rewarded,
  };
  factory Completion.fromJson(Json j) => Completion(
    taskId: j['taskId'],
    day: j['day'],
    at: DateTime.parse(j['at']).toLocal(),
    active: j['active'] ?? true,
    rewarded: j['rewarded'] ?? true,
  );
}

class MicroStep {
  const MicroStep(this.title, this.minutes);
  final String title;
  final int minutes;
}

class HeroSnapshot {
  const HeroSnapshot({
    this.tasks = const [],
    this.plans = const [],
    this.completions = const [],
    this.settings = const UserSettings(),
    this.pendingWrites = false,
  });
  final List<HeroTask> tasks;
  final List<DayPlan> plans;
  final List<Completion> completions;
  final UserSettings settings;
  final bool pendingWrites;
  Set<String> get doneIds =>
      completions.where((c) => c.active).map((c) => c.taskId).toSet();
  Set<String> get parentIds =>
      tasks.where((t) => t.parentId != null).map((t) => t.parentId!).toSet();
}
