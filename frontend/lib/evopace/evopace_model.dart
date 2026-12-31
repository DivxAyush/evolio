enum EvoPaceActivityType {
  run,
  walk;

  String get apiValue => this == EvoPaceActivityType.walk ? 'WALK' : 'RUN';
  String get label => this == EvoPaceActivityType.walk ? 'Walk' : 'Run';

  static EvoPaceActivityType fromApi(String? raw) {
    if (raw != null && raw.toUpperCase() == 'WALK') {
      return EvoPaceActivityType.walk;
    }
    return EvoPaceActivityType.run;
  }
}

class RunPoint {
  const RunPoint({
    required this.lat,
    required this.lng,
    required this.ts,
    this.speed = 0,
  });

  final double lat;
  final double lng;
  final int ts;
  final double speed;

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'ts': ts,
        'speed': speed,
      };

  factory RunPoint.fromJson(Map<String, dynamic> json) {
    return RunPoint(
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      ts: (json['ts'] as num).toInt(),
      speed: (json['speed'] as num?)?.toDouble() ?? 0,
    );
  }
}

class RunSplit {
  const RunSplit({
    required this.km,
    required this.durationSeconds,
    required this.paceSecondsPerKm,
  });

  final int km;
  final int durationSeconds;
  final int paceSecondsPerKm;

  Map<String, dynamic> toJson() => {
        'km': km,
        'durationSeconds': durationSeconds,
        'paceSecondsPerKm': paceSecondsPerKm,
      };

  factory RunSplit.fromJson(Map<String, dynamic> json) {
    return RunSplit(
      km: (json['km'] as num).toInt(),
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      paceSecondsPerKm: (json['paceSecondsPerKm'] as num).toInt(),
    );
  }
}

class RunModel {
  const RunModel({
    required this.id,
    required this.clientRunId,
    required this.title,
    this.activityType = EvoPaceActivityType.run,
    this.steps = 0,
    required this.localDate,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.movingSeconds,
    required this.distanceMeters,
    required this.avgPaceSecondsPerKm,
    required this.bestPaceSecondsPerKm,
    required this.caloriesBurned,
    this.elevationGainMeters = 0,
    this.maxElevationMeters = 0,
    this.ignoredVehicleSeconds = 0,
    this.splits = const [],
    this.routePoints = const [],
    this.isPendingSync = false,
  });

  final String id;
  final String clientRunId;
  final String title;
  final EvoPaceActivityType activityType;
  final int steps;
  final String localDate;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationSeconds;
  final int movingSeconds;
  final int distanceMeters;
  final int avgPaceSecondsPerKm;
  final int bestPaceSecondsPerKm;
  final int caloriesBurned;
  final int elevationGainMeters;
  final int maxElevationMeters;
  final int ignoredVehicleSeconds;
  final List<RunSplit> splits;
  final List<RunPoint> routePoints;
  final bool isPendingSync;

  double get distanceKm => distanceMeters / 1000.0;

  static List<RunPoint> _downsamplePoints(
    List<RunPoint> points, {
    required int maxPoints,
  }) {
    if (points.length <= maxPoints || maxPoints < 2) return points;
    final out = <RunPoint>[points.first];
    final innerTarget = maxPoints - 2;
    final span = points.length - 2;
    for (int i = 1; i <= innerTarget; i++) {
      final idx = ((i * span) / (innerTarget + 1)).round();
      out.add(points[idx]);
    }
    out.add(points.last);
    return out;
  }

  Map<String, dynamic> _toPayloadWithPoints(List<RunPoint> points) => {
        'clientRunId': clientRunId,
        'title': title,
        'activityType': activityType.apiValue,
        'steps': steps,
        'localDate': localDate,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'endedAt': endedAt.toUtc().toIso8601String(),
        'durationSeconds': durationSeconds < 1 ? 1 : durationSeconds,
        'movingSeconds': movingSeconds < 1 ? 1 : movingSeconds,
        'distanceMeters': distanceMeters < 10 ? 10 : distanceMeters,
        'avgPaceSecondsPerKm': avgPaceSecondsPerKm,
        'bestPaceSecondsPerKm': bestPaceSecondsPerKm,
        'caloriesBurned': caloriesBurned,
        'elevationGainMeters': elevationGainMeters,
        'maxElevationMeters': maxElevationMeters,
        'ignoredVehicleSeconds': ignoredVehicleSeconds,
        'splits': splits.map((s) => s.toJson()).toList(),
        'routePoints': points.map((p) => p.toJson()).toList(),
      };

  Map<String, dynamic> toApiPayload() =>
      _toPayloadWithPoints(_downsamplePoints(routePoints, maxPoints: 320));

  Map<String, dynamic> toCacheJson() => {
        'id': id,
        ..._toPayloadWithPoints(_downsamplePoints(routePoints, maxPoints: 600)),
        'isPendingSync': isPendingSync,
      };

  factory RunModel.fromJson(Map<String, dynamic> json) {
    final splitsRaw = (json['splits'] as List?) ?? [];
    final ptsRaw = (json['routePoints'] as List?) ?? [];
    return RunModel(
      id: (json['id'] as String?) ?? (json['clientRunId'] as String?) ?? '',
      clientRunId: (json['clientRunId'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Run',
      activityType: EvoPaceActivityType.fromApi(json['activityType'] as String?),
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      localDate: (json['localDate'] as String?) ?? '',
      startedAt: DateTime.tryParse((json['startedAt'] as String?) ?? '') ??
          DateTime.now(),
      endedAt: DateTime.tryParse((json['endedAt'] as String?) ?? '') ??
          DateTime.now(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      avgPaceSecondsPerKm: (json['avgPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      bestPaceSecondsPerKm:
          (json['bestPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      elevationGainMeters: (json['elevationGainMeters'] as num?)?.toInt() ?? 0,
      maxElevationMeters: (json['maxElevationMeters'] as num?)?.toInt() ?? 0,
      ignoredVehicleSeconds:
          (json['ignoredVehicleSeconds'] as num?)?.toInt() ?? 0,
      splits: splitsRaw
          .whereType<Map<String, dynamic>>()
          .map(RunSplit.fromJson)
          .toList(),
      routePoints: ptsRaw
          .whereType<Map<String, dynamic>>()
          .map(RunPoint.fromJson)
          .toList(),
      isPendingSync: (json['isPendingSync'] as bool?) ?? false,
    );
  }
}

class RunSummaryModel {
  const RunSummaryModel({
    this.hasData = false,
    this.todayDistanceMeters = 0,
    this.todayMovingSeconds = 0,
    this.todayRunsCount = 0,
    this.todaySteps = 0,
    this.monthDistanceMeters = 0,
    this.monthMovingSeconds = 0,
    this.monthRunsCount = 0,
    this.monthSteps = 0,
    this.latestRun,
  });

  final bool hasData;
  final int todayDistanceMeters;
  final int todayMovingSeconds;
  final int todayRunsCount;
  final int todaySteps;
  final int monthDistanceMeters;
  final int monthMovingSeconds;
  final int monthRunsCount;
  final int monthSteps;
  final RunModel? latestRun;

  static const empty = RunSummaryModel();

  factory RunSummaryModel.fromJson(Map<String, dynamic> json) {
    final latestRaw = json['latestRun'];
    return RunSummaryModel(
      hasData: (json['hasData'] as bool?) ?? false,
      todayDistanceMeters: (json['todayDistanceMeters'] as num?)?.toInt() ?? 0,
      todayMovingSeconds: (json['todayMovingSeconds'] as num?)?.toInt() ?? 0,
      todayRunsCount: (json['todayRunsCount'] as num?)?.toInt() ?? 0,
      todaySteps: (json['todaySteps'] as num?)?.toInt() ?? 0,
      monthDistanceMeters: (json['monthDistanceMeters'] as num?)?.toInt() ?? 0,
      monthMovingSeconds: (json['monthMovingSeconds'] as num?)?.toInt() ?? 0,
      monthRunsCount: (json['monthRunsCount'] as num?)?.toInt() ?? 0,
      monthSteps: (json['monthSteps'] as num?)?.toInt() ?? 0,
      latestRun: latestRaw is Map<String, dynamic>
          ? RunModel.fromJson(latestRaw)
          : null,
    );
  }
}

class RunCalendarDay {
  const RunCalendarDay({
    required this.localDate,
    required this.isToday,
    required this.isFuture,
    required this.hasRun,
    required this.runsCount,
    required this.distanceMeters,
    required this.movingSeconds,
    required this.caloriesBurned,
    this.steps = 0,
    required this.avgPaceSecondsPerKm,
  });

  final String localDate;
  final bool isToday;
  final bool isFuture;
  final bool hasRun;
  final int runsCount;
  final int distanceMeters;
  final int movingSeconds;
  final int caloriesBurned;
  final int steps;
  final int avgPaceSecondsPerKm;

  factory RunCalendarDay.fromJson(Map<String, dynamic> json) {
    return RunCalendarDay(
      localDate: (json['localDate'] as String?) ?? '',
      isToday: (json['isToday'] as bool?) ?? false,
      isFuture: (json['isFuture'] as bool?) ?? false,
      hasRun: (json['hasRun'] as bool?) ?? false,
      runsCount: (json['runsCount'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      avgPaceSecondsPerKm:
          (json['avgPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
    );
  }
}

class RunCalendarMonthTotals {
  const RunCalendarMonthTotals({
    this.runsCount = 0,
    this.distanceMeters = 0,
    this.movingSeconds = 0,
    this.caloriesBurned = 0,
    this.steps = 0,
    this.avgPaceSecondsPerKm = 0,
  });

  final int runsCount;
  final int distanceMeters;
  final int movingSeconds;
  final int caloriesBurned;
  final int steps;
  final int avgPaceSecondsPerKm;

  factory RunCalendarMonthTotals.fromJson(Map<String, dynamic> json) {
    return RunCalendarMonthTotals(
      runsCount: (json['runsCount'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      avgPaceSecondsPerKm:
          (json['avgPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
    );
  }
}

class RunCalendarModel {
  const RunCalendarModel({
    required this.year,
    required this.month,
    required this.todayLocalDate,
    required this.monthTotals,
    required this.days,
  });

  final int year;
  final int month;
  final String todayLocalDate;
  final RunCalendarMonthTotals monthTotals;
  final List<RunCalendarDay> days;

  factory RunCalendarModel.fromJson(Map<String, dynamic> json) {
    final totalsRaw = json['monthTotals'];
    final daysRaw = (json['days'] as List?) ?? [];
    return RunCalendarModel(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      todayLocalDate: (json['todayLocalDate'] as String?) ?? '',
      monthTotals: totalsRaw is Map<String, dynamic>
          ? RunCalendarMonthTotals.fromJson(totalsRaw)
          : const RunCalendarMonthTotals(),
      days: daysRaw
          .whereType<Map<String, dynamic>>()
          .map(RunCalendarDay.fromJson)
          .toList(),
    );
  }
}

enum StridioRunStatus { idle, running, paused }

class ActiveRunSnapshot {
  const ActiveRunSnapshot({
    this.status = StridioRunStatus.idle,
    this.activityType = EvoPaceActivityType.run,
    this.clientRunId = '',
    this.startedAtMs = 0,
    this.durationSeconds = 0,
    this.movingSeconds = 0,
    this.distanceMeters = 0,
    this.steps = 0,
    this.avgPaceSecondsPerKm = 0,
    this.bestPaceSecondsPerKm = 0,
    this.currentPaceSecondsPerKm = 0,
    this.caloriesBurned = 0,
    this.elevationGainMeters = 0,
    this.maxElevationMeters = 0,
    this.ignoredVehicleSeconds = 0,
    this.vehicleDetected = false,
    this.gpsLocked = false,
    this.gpsAccuracy = 999,
    this.splits = const [],
    this.routePoints = const [],
  });

  final StridioRunStatus status;
  final EvoPaceActivityType activityType;
  final String clientRunId;
  final int startedAtMs;
  final int durationSeconds;
  final int movingSeconds;
  final int distanceMeters;
  final int steps;
  final int avgPaceSecondsPerKm;
  final int bestPaceSecondsPerKm;
  final int currentPaceSecondsPerKm;
  final int caloriesBurned;
  final int elevationGainMeters;
  final int maxElevationMeters;
  final int ignoredVehicleSeconds;
  final bool vehicleDetected;
  final bool gpsLocked;
  final double gpsAccuracy;
  final List<RunSplit> splits;
  final List<RunPoint> routePoints;

  bool get isActive =>
      status == StridioRunStatus.running || status == StridioRunStatus.paused;

  double get distanceKm => distanceMeters / 1000.0;

  factory ActiveRunSnapshot.fromJson(Map<String, dynamic> json) {
    final st = switch (json['status'] as String?) {
      'running' => StridioRunStatus.running,
      'paused' => StridioRunStatus.paused,
      _ => StridioRunStatus.idle,
    };
    final splitsRaw = (json['splits'] as List?) ?? [];
    final ptsRaw = (json['routePoints'] as List?) ?? [];
    return ActiveRunSnapshot(
      status: st,
      activityType: EvoPaceActivityType.fromApi(json['activityType'] as String?),
      clientRunId: (json['clientRunId'] as String?) ?? '',
      startedAtMs: (json['startedAtMs'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      avgPaceSecondsPerKm: (json['avgPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      bestPaceSecondsPerKm:
          (json['bestPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      currentPaceSecondsPerKm:
          (json['currentPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      elevationGainMeters: (json['elevationGainMeters'] as num?)?.toInt() ?? 0,
      maxElevationMeters: (json['maxElevationMeters'] as num?)?.toInt() ?? 0,
      ignoredVehicleSeconds:
          (json['ignoredVehicleSeconds'] as num?)?.toInt() ?? 0,
      vehicleDetected: (json['vehicleDetected'] as bool?) ?? false,
      gpsLocked: (json['gpsLocked'] as bool?) ?? false,
      gpsAccuracy: (json['gpsAccuracy'] as num?)?.toDouble() ?? 999,
      splits: splitsRaw
          .whereType<Map<String, dynamic>>()
          .map(RunSplit.fromJson)
          .toList(),
      routePoints: ptsRaw
          .whereType<Map<String, dynamic>>()
          .map(RunPoint.fromJson)
          .toList(),
    );
  }
}

class StridioFormat {
  StridioFormat._();

  static String distanceKm(int meters) {
    return (meters / 1000.0).toStringAsFixed(2);
  }

  static String duration(int totalSeconds) {
    if (totalSeconds <= 0) return '00:00';
    final hrs = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    if (hrs > 0) {
      return '$hrs:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static String pace(int secondsPerKm) {
    if (secondsPerKm <= 0) return '--:--';
    final mins = secondsPerKm ~/ 60;
    final secs = secondsPerKm % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  static String steps(int count) {
    final s = count.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  static String defaultSessionTitle(String activityType, DateTime startedAt) {
    final hour = startedAt.toLocal().hour;
    final part = hour < 11
        ? 'Morning'
        : hour < 16
            ? 'Afternoon'
            : hour < 20
                ? 'Evening'
                : 'Night';
    return activityType == 'WALK' ? '$part Walk' : '$part Run';
  }
}

class EvoPaceDailyPoint {
  const EvoPaceDailyPoint({
    required this.day,
    required this.localDate,
    this.distanceMeters = 0,
    this.steps = 0,
    this.movingSeconds = 0,
    this.caloriesBurned = 0,
    this.sessionsCount = 0,
  });

  final int day;
  final String localDate;
  final int distanceMeters;
  final int steps;
  final int movingSeconds;
  final int caloriesBurned;
  final int sessionsCount;

  double get distanceKm => distanceMeters / 1000.0;

  factory EvoPaceDailyPoint.fromJson(Map<String, dynamic> json) {
    return EvoPaceDailyPoint(
      day: (json['day'] as num?)?.toInt() ?? 1,
      localDate: (json['localDate'] as String?) ?? '',
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      sessionsCount: (json['sessionsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class EvoPaceDayStats {
  const EvoPaceDayStats({
    this.localDate = '',
    this.distanceMeters = 0,
    this.steps = 0,
    this.movingSeconds = 0,
    this.caloriesBurned = 0,
    this.runsCount = 0,
    this.walksCount = 0,
    this.sessionsCount = 0,
    this.avgPaceSecondsPerKm = 0,
    this.sessions = const [],
  });

  final String localDate;
  final int distanceMeters;
  final int steps;
  final int movingSeconds;
  final int caloriesBurned;
  final int runsCount;
  final int walksCount;
  final int sessionsCount;
  final int avgPaceSecondsPerKm;
  final List<RunModel> sessions;

  factory EvoPaceDayStats.fromJson(Map<String, dynamic> json) {
    final rawSessions = (json['sessions'] as List?) ?? [];
    return EvoPaceDayStats(
      localDate: (json['localDate'] as String?) ?? '',
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      runsCount: (json['runsCount'] as num?)?.toInt() ?? 0,
      walksCount: (json['walksCount'] as num?)?.toInt() ?? 0,
      sessionsCount: (json['sessionsCount'] as num?)?.toInt() ?? 0,
      avgPaceSecondsPerKm: (json['avgPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
      sessions: rawSessions
          .whereType<Map<String, dynamic>>()
          .map(RunModel.fromJson)
          .toList(),
    );
  }
}

class EvoPaceMonthStats {
  const EvoPaceMonthStats({
    required this.year,
    required this.month,
    this.distanceMeters = 0,
    this.steps = 0,
    this.movingSeconds = 0,
    this.caloriesBurned = 0,
    this.runsCount = 0,
    this.walksCount = 0,
    this.sessionsCount = 0,
    this.prevMonthDistanceMeters = 0,
    this.prevMonthSteps = 0,
    this.distanceDeltaPercent,
    this.dailySeries = const [],
  });

  final int year;
  final int month;
  final int distanceMeters;
  final int steps;
  final int movingSeconds;
  final int caloriesBurned;
  final int runsCount;
  final int walksCount;
  final int sessionsCount;
  final int prevMonthDistanceMeters;
  final int prevMonthSteps;
  final double? distanceDeltaPercent;
  final List<EvoPaceDailyPoint> dailySeries;

  factory EvoPaceMonthStats.fromJson(Map<String, dynamic> json) {
    final seriesRaw = (json['dailySeries'] as List?) ?? [];
    return EvoPaceMonthStats(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      movingSeconds: (json['movingSeconds'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      runsCount: (json['runsCount'] as num?)?.toInt() ?? 0,
      walksCount: (json['walksCount'] as num?)?.toInt() ?? 0,
      sessionsCount: (json['sessionsCount'] as num?)?.toInt() ?? 0,
      prevMonthDistanceMeters:
          (json['prevMonthDistanceMeters'] as num?)?.toInt() ?? 0,
      prevMonthSteps: (json['prevMonthSteps'] as num?)?.toInt() ?? 0,
      distanceDeltaPercent: (json['distanceDeltaPercent'] as num?)?.toDouble(),
      dailySeries: seriesRaw
          .whereType<Map<String, dynamic>>()
          .map(EvoPaceDailyPoint.fromJson)
          .toList(),
    );
  }
}

class EvoPaceRecords {
  const EvoPaceRecords({
    this.bestRunDistanceMeters = 0,
    this.bestRunLocalDate,
    this.bestRunTitle,
    this.secondBestRunDistanceMeters = 0,
    this.secondBestRunLocalDate,
    this.bestDaySteps = 0,
    this.bestDayStepsLocalDate,
    this.bestPaceSecondsPerKm = 0,
  });

  final int bestRunDistanceMeters;
  final String? bestRunLocalDate;
  final String? bestRunTitle;
  final int secondBestRunDistanceMeters;
  final String? secondBestRunLocalDate;
  final int bestDaySteps;
  final String? bestDayStepsLocalDate;
  final int bestPaceSecondsPerKm;

  factory EvoPaceRecords.fromJson(Map<String, dynamic> json) {
    return EvoPaceRecords(
      bestRunDistanceMeters:
          (json['bestRunDistanceMeters'] as num?)?.toInt() ?? 0,
      bestRunLocalDate: json['bestRunLocalDate'] as String?,
      bestRunTitle: json['bestRunTitle'] as String?,
      secondBestRunDistanceMeters:
          (json['secondBestRunDistanceMeters'] as num?)?.toInt() ?? 0,
      secondBestRunLocalDate: json['secondBestRunLocalDate'] as String?,
      bestDaySteps: (json['bestDaySteps'] as num?)?.toInt() ?? 0,
      bestDayStepsLocalDate: json['bestDayStepsLocalDate'] as String?,
      bestPaceSecondsPerKm:
          (json['bestPaceSecondsPerKm'] as num?)?.toInt() ?? 0,
    );
  }
}

class EvoPaceLifetimeStats {
  const EvoPaceLifetimeStats({
    this.totalRuns = 0,
    this.totalSessions = 0,
    this.totalDistanceMeters = 0,
    this.totalMovingSeconds = 0,
    this.totalCalories = 0,
    this.totalCompletedTasks = 0,
    this.activeTaskDaysCount = 0,
    this.joinedGroupsCount = 0,
  });

  final int totalRuns;
  final int totalSessions;
  final int totalDistanceMeters;
  final int totalMovingSeconds;
  final int totalCalories;
  final int totalCompletedTasks;
  final int activeTaskDaysCount;
  final int joinedGroupsCount;

  factory EvoPaceLifetimeStats.fromJson(Map<String, dynamic> json) {
    return EvoPaceLifetimeStats(
      totalRuns: (json['totalRuns'] as num?)?.toInt() ?? 0,
      totalSessions: (json['totalSessions'] as num?)?.toInt() ?? 0,
      totalDistanceMeters: (json['totalDistanceMeters'] as num?)?.toInt() ?? 0,
      totalMovingSeconds: (json['totalMovingSeconds'] as num?)?.toInt() ?? 0,
      totalCalories: (json['totalCalories'] as num?)?.toInt() ?? 0,
      totalCompletedTasks:
          (json['totalCompletedTasks'] as num?)?.toInt() ?? 0,
      activeTaskDaysCount:
          (json['activeTaskDaysCount'] as num?)?.toInt() ?? 0,
      joinedGroupsCount: (json['joinedGroupsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class EvoPaceDashboardModel {
  const EvoPaceDashboardModel({
    required this.todayLocalDate,
    required this.selectedDate,
    required this.year,
    required this.month,
    required this.dayStats,
    required this.monthStats,
    required this.personalRecords,
    this.latestSession,
    this.lifetimeStats = const EvoPaceLifetimeStats(),
  });

  final String todayLocalDate;
  final String selectedDate;
  final int year;
  final int month;
  final EvoPaceDayStats dayStats;
  final EvoPaceMonthStats monthStats;
  final EvoPaceRecords personalRecords;
  final RunModel? latestSession;
  final EvoPaceLifetimeStats lifetimeStats;

  factory EvoPaceDashboardModel.fromJson(Map<String, dynamic> json) {
    final latestRaw = json['latestSession'];
    return EvoPaceDashboardModel(
      todayLocalDate: (json['todayLocalDate'] as String?) ?? '',
      selectedDate: (json['selectedDate'] as String?) ?? '',
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      dayStats: json['dayStats'] is Map<String, dynamic>
          ? EvoPaceDayStats.fromJson(json['dayStats'] as Map<String, dynamic>)
          : const EvoPaceDayStats(),
      monthStats: json['monthStats'] is Map<String, dynamic>
          ? EvoPaceMonthStats.fromJson(
              json['monthStats'] as Map<String, dynamic>)
          : EvoPaceMonthStats(
              year: DateTime.now().year,
              month: DateTime.now().month,
            ),
      personalRecords: json['personalRecords'] is Map<String, dynamic>
          ? EvoPaceRecords.fromJson(
              json['personalRecords'] as Map<String, dynamic>)
          : const EvoPaceRecords(),
      latestSession: latestRaw is Map<String, dynamic>
          ? RunModel.fromJson(latestRaw)
          : null,
      lifetimeStats: json['lifetimeStats'] is Map<String, dynamic>
          ? EvoPaceLifetimeStats.fromJson(
              json['lifetimeStats'] as Map<String, dynamic>,
            )
          : const EvoPaceLifetimeStats(),
    );
  }
}
