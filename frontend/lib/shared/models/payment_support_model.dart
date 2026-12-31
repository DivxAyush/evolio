class PaymentUserSummary {
  const PaymentUserSummary({
    required this.id,
    required this.fullName,
    required this.email,
    this.isPro = false,
    this.proExpiresAt,
  });

  final String id;
  final String fullName;
  final String email;
  final bool isPro;
  final DateTime? proExpiresAt;

  factory PaymentUserSummary.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['proExpiresAt'] as String?;
    return PaymentUserSummary(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      isPro: (json['isPro'] as bool?) ?? false,
      proExpiresAt: rawExpiry != null ? DateTime.tryParse(rawExpiry) : null,
    );
  }
}

class PaymentRequestModel {
  const PaymentRequestModel({
    required this.id,
    required this.userId,
    required this.amountInr,
    required this.durationDays,
    required this.utr,
    required this.paymentApp,
    required this.status,
    this.rejectionReason = '',
    this.adminRead = false,
    this.user,
    this.reviewedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final int amountInr;
  final int durationDays;
  final String utr;
  final String paymentApp;
  final String status; // PENDING, APPROVED, REJECTED
  final String rejectionReason;
  final bool adminRead;
  final PaymentUserSummary? user;
  final DateTime? reviewedAt;
  final DateTime? createdAt;

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  factory PaymentRequestModel.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final rawReviewed = json['reviewedAt'] as String?;
    final rawCreated = json['createdAt'] as String?;
    return PaymentRequestModel(
      id: (json['id'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      amountInr: (json['amountInr'] as num?)?.toInt() ?? 30,
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 30,
      utr: (json['utr'] as String?) ?? '',
      paymentApp: (json['paymentApp'] as String?) ?? 'UPI',
      status: (json['status'] as String?) ?? 'PENDING',
      rejectionReason: (json['rejectionReason'] as String?) ?? '',
      adminRead: (json['adminRead'] as bool?) ?? false,
      user: rawUser is Map<String, dynamic>
          ? PaymentUserSummary.fromJson(rawUser)
          : null,
      reviewedAt: rawReviewed != null ? DateTime.tryParse(rawReviewed) : null,
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated) : null,
    );
  }
}

class PaymentConfigStatus {
  const PaymentConfigStatus({
    required this.upiVpa,
    required this.payeeName,
    required this.amountInr,
    required this.durationDays,
    this.yearlyAmountInr = 299,
    this.yearlyDurationDays = 365,
    this.yearlySavingsLabel,
    this.termsUrl = 'https://evolio.in/terms',
    this.privacyUrl = 'https://evolio.in/privacy',
    required this.isPro,
    this.proExpiresAt,
    this.latestRequest,
  });

  final String upiVpa;
  final String payeeName;
  final int amountInr;
  final int durationDays;
  final int yearlyAmountInr;
  final int yearlyDurationDays;
  final String? yearlySavingsLabel;
  final String termsUrl;
  final String privacyUrl;
  final bool isPro;
  final DateTime? proExpiresAt;
  final PaymentRequestModel? latestRequest;

  /// Computes exact savings percentage vs renewing monthly across the same period
  /// so config overrides (e.g. ₹30 vs ₹299 = 18%) never display a misleading badge.
  String get effectiveSavingsLabel {
    final safeMonthlyDays = durationDays > 0 ? durationDays : 30;
    final annualEquivalent = amountInr * (yearlyDurationDays / safeMonthlyDays);
    if (annualEquivalent <= 0 || yearlyAmountInr >= annualEquivalent) {
      return '';
    }
    final pct =
        (((annualEquivalent - yearlyAmountInr) / annualEquivalent) * 100)
            .round();
    if (pct >= 30) return 'Save 30%+';
    if (pct >= 1) return 'Save $pct%';
    return '';
  }

  int amountForPlan(String planId) =>
      planId.toUpperCase() == 'YEARLY' ? yearlyAmountInr : amountInr;

  int durationForPlan(String planId) =>
      planId.toUpperCase() == 'YEARLY' ? yearlyDurationDays : durationDays;

  String buildUpiUri({
    required String userEmail,
    String planId = 'MONTHLY',
  }) {
    // NPCI UPI Linking 1.6 requires literal '@' in pa (not %40), 2-decimal am,
    // and clean alphanumeric/space tn without email '@' or brackets which cause
    // PhonePe ("Something went wrong") and Paytm ("Invalid UPI ID") rejections.
    final cleanPa = upiVpa.trim();
    final pn = Uri.encodeComponent(payeeName.trim());
    final selectedAmount = amountForPlan(planId);
    final selectedDays = durationForPlan(planId);
    final am = selectedAmount.toStringAsFixed(2);
    final tn = Uri.encodeComponent('Evo Pass $selectedDays Days');
    return 'upi://pay?pa=$cleanPa&pn=$pn&am=$am&cu=INR&tn=$tn';
  }

  factory PaymentConfigStatus.fromJson(Map<String, dynamic> json) {
    final rawLatest = json['latestRequest'];
    final rawExpiry = json['proExpiresAt'] as String?;
    return PaymentConfigStatus(
      upiVpa: (json['upiVpa'] as String?) ?? 'trivon@upi',
      payeeName: (json['payeeName'] as String?) ?? 'Trivon Evolio',
      amountInr: (json['amountInr'] as num?)?.toInt() ?? 39,
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 30,
      yearlyAmountInr: (json['yearlyAmountInr'] as num?)?.toInt() ?? 299,
      yearlyDurationDays: (json['yearlyDurationDays'] as num?)?.toInt() ?? 365,
      yearlySavingsLabel: json['yearlySavingsLabel'] as String?,
      termsUrl: (json['termsUrl'] as String?) ?? 'https://evolio.in/terms',
      privacyUrl: (json['privacyUrl'] as String?) ?? 'https://evolio.in/privacy',
      isPro: (json['isPro'] as bool?) ?? false,
      proExpiresAt: rawExpiry != null ? DateTime.tryParse(rawExpiry) : null,
      latestRequest: rawLatest is Map<String, dynamic>
          ? PaymentRequestModel.fromJson(rawLatest)
          : null,
    );
  }
}

class SupportMessageModel {
  const SupportMessageModel({
    required this.id,
    required this.userId,
    required this.subject,
    required this.message,
    required this.status,
    this.adminReply = '',
    this.adminRead = false,
    this.user,
    this.resolvedAt,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String subject;
  final String message;
  final String status; // OPEN, RESOLVED
  final String adminReply;
  final bool adminRead;
  final PaymentUserSummary? user;
  final DateTime? resolvedAt;
  final DateTime? createdAt;

  bool get isResolved => status == 'RESOLVED';

  factory SupportMessageModel.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final rawResolved = json['resolvedAt'] as String?;
    final rawCreated = json['createdAt'] as String?;
    return SupportMessageModel(
      id: (json['id'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      subject: (json['subject'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'OPEN',
      adminReply: (json['adminReply'] as String?) ?? '',
      adminRead: (json['adminRead'] as bool?) ?? false,
      user: rawUser is Map<String, dynamic>
          ? PaymentUserSummary.fromJson(rawUser)
          : null,
      resolvedAt: rawResolved != null ? DateTime.tryParse(rawResolved) : null,
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated) : null,
    );
  }
}

class MonthlyIncomePoint {
  const MonthlyIncomePoint({
    required this.month,
    required this.label,
    this.incomeInr = 0,
    this.count = 0,
  });

  final String month;
  final String label;
  final int incomeInr;
  final int count;

  factory MonthlyIncomePoint.fromJson(Map<String, dynamic> json) {
    return MonthlyIncomePoint(
      month: (json['month'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      incomeInr: (json['incomeInr'] as num?)?.toInt() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminStatsModel {
  const AdminStatsModel({
    this.totalUsers = 0,
    this.proUsers = 0,
    this.freeUsers = 0,
    this.pendingPayments = 0,
    this.approvedPaymentsCount = 0,
    this.totalApprovedRevenueInr = 0,
    this.currentMonthIncomeInr = 0,
    this.currentMonthApprovedCount = 0,
    this.previousMonthIncomeInr = 0,
    this.currentMonthLabel = '',
    this.openMessages = 0,
    this.newSignupsCount = 0,
    this.deletedUsersCount = 0,
    this.unreadAlerts = 0,
  });

  final int totalUsers;
  final int proUsers;
  final int freeUsers;
  final int pendingPayments;
  final int approvedPaymentsCount;
  final int totalApprovedRevenueInr;
  final int currentMonthIncomeInr;
  final int currentMonthApprovedCount;
  final int previousMonthIncomeInr;
  final String currentMonthLabel;
  final int openMessages;
  final int newSignupsCount;
  final int deletedUsersCount;
  final int unreadAlerts;

  factory AdminStatsModel.fromJson(Map<String, dynamic> json) {
    return AdminStatsModel(
      totalUsers: (json['totalUsers'] as num?)?.toInt() ?? 0,
      proUsers: (json['proUsers'] as num?)?.toInt() ?? 0,
      freeUsers: (json['freeUsers'] as num?)?.toInt() ?? 0,
      pendingPayments: (json['pendingPayments'] as num?)?.toInt() ?? 0,
      approvedPaymentsCount:
          (json['approvedPaymentsCount'] as num?)?.toInt() ?? 0,
      totalApprovedRevenueInr:
          (json['totalApprovedRevenueInr'] as num?)?.toInt() ?? 0,
      currentMonthIncomeInr:
          (json['currentMonthIncomeInr'] as num?)?.toInt() ?? 0,
      currentMonthApprovedCount:
          (json['currentMonthApprovedCount'] as num?)?.toInt() ?? 0,
      previousMonthIncomeInr:
          (json['previousMonthIncomeInr'] as num?)?.toInt() ?? 0,
      currentMonthLabel: (json['currentMonthLabel'] as String?) ?? '',
      openMessages: (json['openMessages'] as num?)?.toInt() ?? 0,
      newSignupsCount: (json['newSignupsCount'] as num?)?.toInt() ?? 0,
      deletedUsersCount: (json['deletedUsersCount'] as num?)?.toInt() ?? 0,
      unreadAlerts: (json['unreadAlerts'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminDashboardModel {
  const AdminDashboardModel({
    required this.stats,
    this.monthlyIncomeHistory = const [],
    required this.recentPendingPayments,
    required this.recentSupportMessages,
  });

  final AdminStatsModel stats;
  final List<MonthlyIncomePoint> monthlyIncomeHistory;
  final List<PaymentRequestModel> recentPendingPayments;
  final List<SupportMessageModel> recentSupportMessages;

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    final statsRaw = json['stats'];
    final historyRaw = (json['monthlyIncomeHistory'] as List?) ?? [];
    final paysRaw = (json['recentPendingPayments'] as List?) ?? [];
    final msgsRaw = (json['recentSupportMessages'] as List?) ?? [];
    return AdminDashboardModel(
      stats: statsRaw is Map<String, dynamic>
          ? AdminStatsModel.fromJson(statsRaw)
          : const AdminStatsModel(),
      monthlyIncomeHistory: historyRaw
          .whereType<Map<String, dynamic>>()
          .map(MonthlyIncomePoint.fromJson)
          .toList(),
      recentPendingPayments: paysRaw
          .whereType<Map<String, dynamic>>()
          .map(PaymentRequestModel.fromJson)
          .toList(),
      recentSupportMessages: msgsRaw
          .whereType<Map<String, dynamic>>()
          .map(SupportMessageModel.fromJson)
          .toList(),
    );
  }
}

class AdminUserModel {
  const AdminUserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.password,
    required this.isPro,
    this.proExpiresAt,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String password;
  final bool isPro;
  final DateTime? proExpiresAt;
  final DateTime? createdAt;

  factory AdminUserModel.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['proExpiresAt'] as String?;
    final rawCreated = json['createdAt'] as String?;
    return AdminUserModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      password: (json['password'] as String?) ?? '',
      isPro: (json['isPro'] as bool?) ?? false,
      proExpiresAt: rawExpiry != null ? DateTime.tryParse(rawExpiry) : null,
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated) : null,
    );
  }
}

class AdminDeletedUserModel {
  const AdminDeletedUserModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.actor = 'SELF',
    this.deletedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String actor; // SELF | ADMIN
  final DateTime? deletedAt;

  bool get isSelfDeleted => actor.toUpperCase() == 'SELF';

  factory AdminDeletedUserModel.fromJson(Map<String, dynamic> json) {
    final rawDeleted = json['deletedAt'] as String?;
    return AdminDeletedUserModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? 'Deleted User',
      email: (json['email'] as String?) ?? '',
      actor: (json['actor'] as String?) ?? 'SELF',
      deletedAt: rawDeleted != null ? DateTime.tryParse(rawDeleted) : null,
    );
  }
}

class AdminAlertItem {
  const AdminAlertItem({
    required this.id,
    required this.type,
    required this.unread,
    this.createdAt,
    this.payment,
    this.support,
    this.newUser,
    this.deletedUser,
  });

  final String id;
  final String type; // PAYMENT_REQUEST | SUPPORT_MESSAGE | NEW_USER | DELETED_USER
  final bool unread;
  final DateTime? createdAt;
  final PaymentRequestModel? payment;
  final SupportMessageModel? support;
  final AdminUserModel? newUser;
  final AdminDeletedUserModel? deletedUser;

  factory AdminAlertItem.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['createdAt'] as String?;
    final rawPayment = json['payment'];
    final rawSupport = json['support'];
    final rawNewUser = json['newUser'];
    final rawDeleted = json['deletedUser'];
    return AdminAlertItem(
      id: (json['id'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'PAYMENT_REQUEST',
      unread: (json['unread'] as bool?) ?? false,
      createdAt: rawCreated != null ? DateTime.tryParse(rawCreated) : null,
      payment: rawPayment is Map<String, dynamic>
          ? PaymentRequestModel.fromJson(rawPayment)
          : null,
      support: rawSupport is Map<String, dynamic>
          ? SupportMessageModel.fromJson(rawSupport)
          : null,
      newUser: rawNewUser is Map<String, dynamic>
          ? AdminUserModel.fromJson(rawNewUser)
          : null,
      deletedUser: rawDeleted is Map<String, dynamic>
          ? AdminDeletedUserModel.fromJson(rawDeleted)
          : null,
    );
  }
}

class AdminNotificationsFeed {
  const AdminNotificationsFeed({
    required this.unreadCount,
    required this.alerts,
  });

  final int unreadCount;
  final List<AdminAlertItem> alerts;

  factory AdminNotificationsFeed.fromJson(Map<String, dynamic> json) {
    final rawList = (json['alerts'] as List?) ?? [];
    return AdminNotificationsFeed(
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      alerts: rawList
          .whereType<Map<String, dynamic>>()
          .map(AdminAlertItem.fromJson)
          .toList(),
    );
  }
}

class AdminUserDetailProfile extends AdminUserModel {
  const AdminUserDetailProfile({
    required super.id,
    required super.fullName,
    required super.email,
    required super.password,
    required super.isPro,
    super.proExpiresAt,
    super.createdAt,
    this.timezone = 'Asia/Kolkata',
    this.proDaysLeft = 0,
    this.fitnessGoal,
    this.heightCm,
    this.weightKg,
    this.age,
    this.targetCalories = 0,
    this.targetProteinGrams = 0,
  });

  final String timezone;
  final int proDaysLeft;
  final String? fitnessGoal;
  final double? heightCm;
  final double? weightKg;
  final int? age;
  final int targetCalories;
  final int targetProteinGrams;

  factory AdminUserDetailProfile.fromJson(Map<String, dynamic> json) {
    final base = AdminUserModel.fromJson(json);
    final rawTargets = json['nutritionTargets'];
    final targetsMap = rawTargets is Map<String, dynamic>
        ? rawTargets
        : const <String, dynamic>{};
    return AdminUserDetailProfile(
      id: base.id,
      fullName: base.fullName,
      email: base.email,
      password: base.password,
      isPro: base.isPro,
      proExpiresAt: base.proExpiresAt,
      createdAt: base.createdAt,
      timezone: (json['timezone'] as String?) ?? 'Asia/Kolkata',
      proDaysLeft: (json['proDaysLeft'] as num?)?.toInt() ?? 0,
      fitnessGoal: json['fitnessGoal'] as String?,
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      targetCalories: (targetsMap['targetCalories'] as num?)?.toInt() ?? 0,
      targetProteinGrams:
          (targetsMap['targetProteinGrams'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminUserTrackingStats {
  const AdminUserTrackingStats({
    this.plansCount = 0,
    this.activePlansCount = 0,
    this.tasksCount = 0,
    this.completedTasksCount = 0,
    this.totalDailyLogsCount = 0,
    this.foodLogsCount = 0,
    this.runsCount = 0,
    this.totalRunDistanceMeters = 0,
    this.totalRunCalories = 0,
    this.aiScansToday = 0,
    this.aiDailyLimit = 2,
    this.aiTotalScans = 0,
  });

  final int plansCount;
  final int activePlansCount;
  final int tasksCount;
  final int completedTasksCount;
  final int totalDailyLogsCount;
  final int foodLogsCount;
  final int runsCount;
  final int totalRunDistanceMeters;
  final int totalRunCalories;
  final int aiScansToday;
  final int aiDailyLimit;
  final int aiTotalScans;

  factory AdminUserTrackingStats.fromJson(Map<String, dynamic> json) {
    return AdminUserTrackingStats(
      plansCount: (json['plansCount'] as num?)?.toInt() ?? 0,
      activePlansCount: (json['activePlansCount'] as num?)?.toInt() ?? 0,
      tasksCount: (json['tasksCount'] as num?)?.toInt() ?? 0,
      completedTasksCount:
          (json['completedTasksCount'] as num?)?.toInt() ?? 0,
      totalDailyLogsCount:
          (json['totalDailyLogsCount'] as num?)?.toInt() ?? 0,
      foodLogsCount: (json['foodLogsCount'] as num?)?.toInt() ?? 0,
      runsCount: (json['runsCount'] as num?)?.toInt() ?? 0,
      totalRunDistanceMeters:
          (json['totalRunDistanceMeters'] as num?)?.toInt() ?? 0,
      totalRunCalories: (json['totalRunCalories'] as num?)?.toInt() ?? 0,
      aiScansToday: (json['aiScansToday'] as num?)?.toInt() ?? 0,
      aiDailyLimit: (json['aiDailyLimit'] as num?)?.toInt() ?? 2,
      aiTotalScans: (json['aiTotalScans'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminPlanSummary {
  const AdminPlanSummary({
    required this.id,
    required this.name,
    required this.durationDays,
    required this.startDate,
    required this.endDate,
    this.isPersonalRoutine = false,
  });

  final String id;
  final String name;
  final int durationDays;
  final String startDate;
  final String endDate;
  final bool isPersonalRoutine;

  factory AdminPlanSummary.fromJson(Map<String, dynamic> json) {
    return AdminPlanSummary(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Plan',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 0,
      startDate: (json['startDate'] as String?) ?? '',
      endDate: (json['endDate'] as String?) ?? '',
      isPersonalRoutine: (json['isPersonalRoutine'] as bool?) ?? false,
    );
  }
}

class AdminRunSummary {
  const AdminRunSummary({
    required this.id,
    required this.title,
    required this.localDate,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.caloriesBurned,
  });

  final String id;
  final String title;
  final String localDate;
  final int durationSeconds;
  final int distanceMeters;
  final int caloriesBurned;

  factory AdminRunSummary.fromJson(Map<String, dynamic> json) {
    return AdminRunSummary(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Run',
      localDate: (json['localDate'] as String?) ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminUserDashboardModel {
  const AdminUserDashboardModel({
    required this.user,
    required this.tracking,
    required this.recentPlans,
    required this.recentRuns,
    required this.paymentRequests,
    required this.supportMessages,
  });

  final AdminUserDetailProfile user;
  final AdminUserTrackingStats tracking;
  final List<AdminPlanSummary> recentPlans;
  final List<AdminRunSummary> recentRuns;
  final List<PaymentRequestModel> paymentRequests;
  final List<SupportMessageModel> supportMessages;

  factory AdminUserDashboardModel.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'] as Map<String, dynamic>? ?? const {};
    final trackingRaw = json['tracking'] as Map<String, dynamic>? ?? const {};
    final plansRaw = (json['recentPlans'] as List?) ?? const [];
    final runsRaw = (json['recentRuns'] as List?) ?? const [];
    final paymentsRaw = (json['paymentRequests'] as List?) ?? const [];
    final supportRaw = (json['supportMessages'] as List?) ?? const [];

    return AdminUserDashboardModel(
      user: AdminUserDetailProfile.fromJson(userRaw),
      tracking: AdminUserTrackingStats.fromJson(trackingRaw),
      recentPlans: plansRaw
          .whereType<Map<String, dynamic>>()
          .map(AdminPlanSummary.fromJson)
          .toList(),
      recentRuns: runsRaw
          .whereType<Map<String, dynamic>>()
          .map(AdminRunSummary.fromJson)
          .toList(),
      paymentRequests: paymentsRaw
          .whereType<Map<String, dynamic>>()
          .map(PaymentRequestModel.fromJson)
          .toList(),
      supportMessages: supportRaw
          .whereType<Map<String, dynamic>>()
          .map(SupportMessageModel.fromJson)
          .toList(),
    );
  }
}
