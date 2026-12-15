class PlanModel {
  const PlanModel({
    required this.id,
    required this.name,
    required this.description,
    required this.durationDays,
    required this.startDate,
    required this.endDate,
    required this.timezone,
    required this.status,
    required this.currentDay,
    required this.elapsedProgress,
    required this.taskCount,
    required this.achievedDays,
    required this.missedDays,
    required this.currentStreak,
    this.coverMediaId,
    this.coverMediaContentPath,
  });

  final String id;
  final String name;
  final String description;
  final int durationDays;
  final String startDate;
  final String endDate;
  final String timezone;
  final String status; // ACTIVE, UPCOMING, COMPLETED, ARCHIVED
  final int currentDay;
  final int elapsedProgress;
  final int taskCount;
  final int achievedDays;
  final int missedDays;
  final int currentStreak;
  final String? coverMediaId;
  final String? coverMediaContentPath;

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    return PlanModel(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 1,
      startDate: (json['startDate'] as String?) ?? '',
      endDate: (json['endDate'] as String?) ?? '',
      timezone: (json['timezone'] as String?) ?? 'Asia/Kolkata',
      status: (json['status'] as String?) ?? 'ACTIVE',
      currentDay: (json['currentDay'] as num?)?.toInt() ?? 0,
      elapsedProgress: (json['elapsedProgress'] as num?)?.toInt() ?? 0,
      taskCount: (json['taskCount'] as num?)?.toInt() ?? 0,
      achievedDays: (json['achievedDays'] as num?)?.toInt() ?? 0,
      missedDays: (json['missedDays'] as num?)?.toInt() ?? 0,
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      coverMediaId: json['coverMediaId'] as String?,
      coverMediaContentPath: json['coverMediaContentPath'] as String?,
    );
  }
}
