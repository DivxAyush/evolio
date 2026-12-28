import '../../evopace/evopace_model.dart';
import 'task_model.dart';

class WeeklyStripDay {
  const WeeklyStripDay({
    required this.localDate,
    required this.weekdayShort,
    required this.dayNumber,
    required this.status,
    required this.isToday,
    required this.isFuture,
    this.runDistanceMeters = 0,
  });

  final String localDate;
  final String weekdayShort;
  final int dayNumber;
  final String status; // ACHIEVED, MISSED, NEUTRAL
  final bool isToday;
  final bool isFuture;
  final int runDistanceMeters;

  double get runDistanceKm => runDistanceMeters / 1000.0;

  factory WeeklyStripDay.fromJson(Map<String, dynamic> json) {
    return WeeklyStripDay(
      localDate: (json['localDate'] as String?) ?? '',
      weekdayShort: (json['weekdayShort'] as String?) ?? '',
      dayNumber: (json['dayNumber'] as num?)?.toInt() ?? 1,
      status: (json['status'] as String?) ?? 'NEUTRAL',
      isToday: (json['isToday'] as bool?) ?? false,
      isFuture: (json['isFuture'] as bool?) ?? false,
      runDistanceMeters: (json['runDistanceMeters'] as num?)?.toInt() ?? 0,
    );
  }
}

class MissedTaskItem {
  const MissedTaskItem({
    required this.taskId,
    required this.name,
    required this.tag,
    required this.category,
  });

  final String taskId;
  final String name;
  final String tag;
  final TaskCategory category;

  factory MissedTaskItem.fromJson(Map<String, dynamic> json) {
    return MissedTaskItem(
      taskId: (json['taskId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      category: TaskCategory.fromApi(json['category'] as String?),
    );
  }
}

class MissedAlertDay {
  const MissedAlertDay({
    required this.localDate,
    required this.missedTasks,
  });

  final String localDate;
  final List<MissedTaskItem> missedTasks;

  factory MissedAlertDay.fromJson(Map<String, dynamic> json) {
    final raw = (json['missedTasks'] as List?) ?? [];
    return MissedAlertDay(
      localDate: (json['localDate'] as String?) ?? '',
      missedTasks: raw
          .whereType<Map<String, dynamic>>()
          .map(MissedTaskItem.fromJson)
          .toList(),
    );
  }
}

class MissedAlertsSummary {
  const MissedAlertsSummary({
    this.unreadCount = 0,
    this.totalMissedTasks = 0,
    this.latestMissedDate,
    this.days = const [],
  });

  final int unreadCount;
  final int totalMissedTasks;
  final String? latestMissedDate;
  final List<MissedAlertDay> days;

  bool get hasUnread => days.isNotEmpty;

  static const empty = MissedAlertsSummary();

  factory MissedAlertsSummary.fromJson(Map<String, dynamic> json) {
    final rawDays = (json['days'] as List?) ?? [];
    return MissedAlertsSummary(
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      totalMissedTasks: (json['totalMissedTasks'] as num?)?.toInt() ?? 0,
      latestMissedDate: json['latestMissedDate'] as String?,
      days: rawDays
          .whereType<Map<String, dynamic>>()
          .map(MissedAlertDay.fromJson)
          .toList(),
    );
  }
}

class QuickNutritionSummary {
  const QuickNutritionSummary({
    this.configured = false,
    this.calories = 0,
    this.proteinGrams = 0,
    this.targetCalories = 2000,
    this.targetProteinGrams = 100,
    this.fitnessGoal,
  });

  final bool configured;
  final int calories;
  final double proteinGrams;
  final int targetCalories;
  final int targetProteinGrams;
  final String? fitnessGoal;

  static const empty = QuickNutritionSummary();

  factory QuickNutritionSummary.fromJson(Map<String, dynamic> json) {
    return QuickNutritionSummary(
      configured: (json['configured'] as bool?) ?? false,
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      targetCalories: (json['targetCalories'] as num?)?.toInt() ?? 2000,
      targetProteinGrams: (json['targetProteinGrams'] as num?)?.toInt() ?? 100,
      fitnessGoal: json['fitnessGoal'] as String?,
    );
  }
}

class DailyProgress {
  const DailyProgress({
    required this.totalTasks,
    required this.completedTasks,
    required this.remainingTasks,
    required this.completionPercentage,
    required this.foodTotal,
    required this.foodCompleted,
    required this.habitTotal,
    required this.habitCompleted,
  });

  final int totalTasks;
  final int completedTasks;
  final int remainingTasks;
  final int completionPercentage;
  final int foodTotal;
  final int foodCompleted;
  final int habitTotal;
  final int habitCompleted;

  static const empty = DailyProgress(
    totalTasks: 0,
    completedTasks: 0,
    remainingTasks: 0,
    completionPercentage: 0,
    foodTotal: 0,
    foodCompleted: 0,
    habitTotal: 0,
    habitCompleted: 0,
  );

  factory DailyProgress.fromJson(Map<String, dynamic> json) {
    return DailyProgress(
      totalTasks: (json['totalTasks'] as num?)?.toInt() ?? 0,
      completedTasks: (json['completedTasks'] as num?)?.toInt() ?? 0,
      remainingTasks: (json['remainingTasks'] as num?)?.toInt() ?? 0,
      completionPercentage: (json['completionPercentage'] as num?)?.toInt() ?? 0,
      foodTotal: (json['foodTotal'] as num?)?.toInt() ?? 0,
      foodCompleted: (json['foodCompleted'] as num?)?.toInt() ?? 0,
      habitTotal: (json['habitTotal'] as num?)?.toInt() ?? 0,
      habitCompleted: (json['habitCompleted'] as num?)?.toInt() ?? 0,
    );
  }
}

class DailyTaskItem {
  const DailyTaskItem({
    required this.taskId,
    required this.planId,
    required this.name,
    required this.tag,
    required this.description,
    required this.category,
    required this.isCompleted,
    required this.reminderEnabled,
    this.reminderTime,
    this.mediaId,
    this.mediaContentPath,
    this.nutrition,
  });

  final String taskId;
  final String planId;
  final String name;
  final String tag;
  final String description;
  final TaskCategory category;
  final bool isCompleted;
  final bool reminderEnabled;
  final String? reminderTime;
  final String? mediaId;
  final String? mediaContentPath;
  final TaskNutrition? nutrition;

  DailyTaskItem copyWith({bool? isCompleted}) {
    return DailyTaskItem(
      taskId: taskId,
      planId: planId,
      name: name,
      tag: tag,
      description: description,
      category: category,
      isCompleted: isCompleted ?? this.isCompleted,
      reminderEnabled: reminderEnabled,
      reminderTime: reminderTime,
      mediaId: mediaId,
      mediaContentPath: mediaContentPath,
      nutrition: nutrition,
    );
  }

  factory DailyTaskItem.fromJson(Map<String, dynamic> json) {
    final nutritionRaw = json['nutrition'];
    return DailyTaskItem(
      taskId: (json['taskId'] as String?) ?? '',
      planId: (json['planId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      category: TaskCategory.fromApi(json['category'] as String?),
      isCompleted: (json['isCompleted'] as bool?) ?? false,
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
      reminderTime: json['reminderTime'] as String?,
      mediaId: json['mediaId'] as String?,
      mediaContentPath: json['mediaContentPath'] as String?,
      nutrition: nutritionRaw is Map<String, dynamic>
          ? TaskNutrition.fromJson(nutritionRaw)
          : null,
    );
  }
}

class DailyPlanBanner {
  const DailyPlanBanner({
    required this.id,
    required this.name,
    required this.durationDays,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.currentDay,
  });

  final String id;
  final String name;
  final int durationDays;
  final String startDate;
  final String endDate;
  final String status;
  final int currentDay;

  factory DailyPlanBanner.fromJson(Map<String, dynamic> json) {
    return DailyPlanBanner(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 1,
      startDate: (json['startDate'] as String?) ?? '',
      endDate: (json['endDate'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'ACTIVE',
      currentDay: (json['currentDay'] as num?)?.toInt() ?? 0,
    );
  }
}

class DailyPlanOption {
  const DailyPlanOption({
    required this.id,
    required this.name,
    required this.status,
  });

  final String id;
  final String name;
  final String status;

  factory DailyPlanOption.fromJson(Map<String, dynamic> json) {
    return DailyPlanOption(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'ACTIVE',
    );
  }
}

class DailyViewModel {
  const DailyViewModel({
    required this.localDate,
    required this.isToday,
    required this.weeklyStrip,
    required this.progress,
    required this.tasks,
    required this.availablePlans,
    this.plan,
    this.missedAlerts = MissedAlertsSummary.empty,
    this.nutritionSummary = QuickNutritionSummary.empty,
    this.runSummary = RunSummaryModel.empty,
    this.isStaleCache = false,
  });

  final DailyPlanBanner? plan;
  final List<DailyPlanOption> availablePlans;
  final String localDate;
  final bool isToday;
  final List<WeeklyStripDay> weeklyStrip;
  final DailyProgress progress;
  final List<DailyTaskItem> tasks;
  final MissedAlertsSummary missedAlerts;
  final QuickNutritionSummary nutritionSummary;
  final RunSummaryModel runSummary;
  final bool isStaleCache;

  DailyViewModel copyWith({
    DailyProgress? progress,
    List<DailyTaskItem>? tasks,
    MissedAlertsSummary? missedAlerts,
    QuickNutritionSummary? nutritionSummary,
    RunSummaryModel? runSummary,
    bool? isStaleCache,
  }) {
    return DailyViewModel(
      plan: plan,
      availablePlans: availablePlans,
      localDate: localDate,
      isToday: isToday,
      weeklyStrip: weeklyStrip,
      progress: progress ?? this.progress,
      tasks: tasks ?? this.tasks,
      missedAlerts: missedAlerts ?? this.missedAlerts,
      nutritionSummary: nutritionSummary ?? this.nutritionSummary,
      runSummary: runSummary ?? this.runSummary,
      isStaleCache: isStaleCache ?? this.isStaleCache,
    );
  }

  factory DailyViewModel.fromJson(
    Map<String, dynamic> json, {
    bool isStaleCache = false,
  }) {
    final planRaw = json['plan'];
    final availRaw = (json['availablePlans'] as List?) ?? [];
    final stripRaw = (json['weeklyStrip'] as List?) ?? [];
    final tasksRaw = (json['tasks'] as List?) ?? [];
    final progRaw = json['progress'];
    final missedRaw = json['missedAlerts'];
    final nutritionRaw = json['nutritionSummary'];
    final runRaw = json['runSummary'];

    return DailyViewModel(
      plan: planRaw is Map<String, dynamic>
          ? DailyPlanBanner.fromJson(planRaw)
          : null,
      availablePlans: availRaw
          .whereType<Map<String, dynamic>>()
          .map(DailyPlanOption.fromJson)
          .toList(),
      localDate: (json['localDate'] as String?) ?? '',
      isToday: (json['isToday'] as bool?) ?? true,
      weeklyStrip: stripRaw
          .whereType<Map<String, dynamic>>()
          .map(WeeklyStripDay.fromJson)
          .toList(),
      progress: progRaw is Map<String, dynamic>
          ? DailyProgress.fromJson(progRaw)
          : DailyProgress.empty,
      tasks: tasksRaw
          .whereType<Map<String, dynamic>>()
          .map(DailyTaskItem.fromJson)
          .toList(),
      missedAlerts: missedRaw is Map<String, dynamic>
          ? MissedAlertsSummary.fromJson(missedRaw)
          : MissedAlertsSummary.empty,
      nutritionSummary: nutritionRaw is Map<String, dynamic>
          ? QuickNutritionSummary.fromJson(nutritionRaw)
          : QuickNutritionSummary.empty,
      runSummary: runRaw is Map<String, dynamic>
          ? RunSummaryModel.fromJson(runRaw)
          : RunSummaryModel.empty,
      isStaleCache: isStaleCache,
    );
  }
}
