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
    required this.isPro,
    this.proExpiresAt,
    this.latestRequest,
  });

  final String upiVpa;
  final String payeeName;
  final int amountInr;
  final int durationDays;
  final bool isPro;
  final DateTime? proExpiresAt;
  final PaymentRequestModel? latestRequest;

  String buildUpiUri({required String userEmail}) {
    final note = Uri.encodeComponent('Evolio Pro 1 Month ($userEmail)');
    final pn = Uri.encodeComponent(payeeName);
    final pa = Uri.encodeComponent(upiVpa);
    return 'upi://pay?pa=$pa&pn=$pn&am=$amountInr&cu=INR&tn=$note';
  }

  factory PaymentConfigStatus.fromJson(Map<String, dynamic> json) {
    final rawLatest = json['latestRequest'];
    final rawExpiry = json['proExpiresAt'] as String?;
    return PaymentConfigStatus(
      upiVpa: (json['upiVpa'] as String?) ?? 'trivon@upi',
      payeeName: (json['payeeName'] as String?) ?? 'Trivon Evolio',
      amountInr: (json['amountInr'] as num?)?.toInt() ?? 30,
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 30,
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

class AdminStatsModel {
  const AdminStatsModel({
    this.totalUsers = 0,
    this.proUsers = 0,
    this.freeUsers = 0,
    this.pendingPayments = 0,
    this.approvedPaymentsCount = 0,
    this.totalApprovedRevenueInr = 0,
    this.openMessages = 0,
    this.unreadAlerts = 0,
  });

  final int totalUsers;
  final int proUsers;
  final int freeUsers;
  final int pendingPayments;
  final int approvedPaymentsCount;
  final int totalApprovedRevenueInr;
  final int openMessages;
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
      openMessages: (json['openMessages'] as num?)?.toInt() ?? 0,
      unreadAlerts: (json['unreadAlerts'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminDashboardModel {
  const AdminDashboardModel({
    required this.stats,
    required this.recentPendingPayments,
    required this.recentSupportMessages,
  });

  final AdminStatsModel stats;
  final List<PaymentRequestModel> recentPendingPayments;
  final List<SupportMessageModel> recentSupportMessages;

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    final statsRaw = json['stats'];
    final paysRaw = (json['recentPendingPayments'] as List?) ?? [];
    final msgsRaw = (json['recentSupportMessages'] as List?) ?? [];
    return AdminDashboardModel(
      stats: statsRaw is Map<String, dynamic>
          ? AdminStatsModel.fromJson(statsRaw)
          : const AdminStatsModel(),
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

class AdminAlertItem {
  const AdminAlertItem({
    required this.id,
    required this.type,
    required this.unread,
    this.createdAt,
    this.payment,
    this.support,
  });

  final String id;
  final String type; // PAYMENT_REQUEST | SUPPORT_MESSAGE
  final bool unread;
  final DateTime? createdAt;
  final PaymentRequestModel? payment;
  final SupportMessageModel? support;

  factory AdminAlertItem.fromJson(Map<String, dynamic> json) {
    final rawCreated = json['createdAt'] as String?;
    final rawPayment = json['payment'];
    final rawSupport = json['support'];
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
