import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/payment_support_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final adminUserFilterProvider = StateProvider<String>((ref) => 'ALL');
final adminUserSearchProvider = StateProvider<String>((ref) => '');
final adminPaymentFilterProvider = StateProvider<String>((ref) => 'PENDING');

int _computeProDaysLeft(DateTime? expiry) {
  if (expiry == null) return 0;
  final diffMs = expiry.millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch;
  if (diffMs <= 0) return 0;
  return (diffMs / Duration.millisecondsPerDay).ceil();
}

class AdminDashboardNotifier extends AsyncNotifier<AdminDashboardModel> {
  @override
  Future<AdminDashboardModel> build() async {
    final auth = ref.watch(
      authProvider.select((s) => (status: s.status, isAdmin: s.user?.isAdmin == true)),
    );
    if (auth.status != AuthStatus.authenticated || !auth.isAdmin) {
      return const AdminDashboardModel(
        stats: AdminStatsModel(),
        recentPendingPayments: [],
        recentSupportMessages: [],
      );
    }
    return _fetch();
  }

  Future<AdminDashboardModel> _fetch() async {
    final data = await ref.read(dioClientProvider).get('/admin/dashboard');
    return AdminDashboardModel.fromJson(data);
  }

  Future<void> refresh({bool silent = true}) async {
    if (!silent || !state.hasValue) {
      state = const AsyncValue.loading();
    }
    final next = await AsyncValue.guard(_fetch);
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  void applyProChange({required bool wasPro, required bool isPro}) {
    final current = state.valueOrNull;
    if (current == null || wasPro == isPro) return;
    final s = current.stats;
    final nextPro = isPro ? s.proUsers + 1 : math.max(0, s.proUsers - 1);
    final nextFree = math.max(0, s.totalUsers - nextPro);
    state = AsyncValue.data(
      AdminDashboardModel(
        stats: AdminStatsModel(
          totalUsers: s.totalUsers,
          proUsers: nextPro,
          freeUsers: nextFree,
          pendingPayments: s.pendingPayments,
          approvedPaymentsCount: s.approvedPaymentsCount,
          totalApprovedRevenueInr: s.totalApprovedRevenueInr,
          currentMonthIncomeInr: s.currentMonthIncomeInr,
          currentMonthApprovedCount: s.currentMonthApprovedCount,
          previousMonthIncomeInr: s.previousMonthIncomeInr,
          currentMonthLabel: s.currentMonthLabel,
          openMessages: s.openMessages,
          newSignupsCount: s.newSignupsCount,
          deletedUsersCount: s.deletedUsersCount,
          unreadAlerts: s.unreadAlerts,
        ),
        monthlyIncomeHistory: current.monthlyIncomeHistory,
        recentPendingPayments: current.recentPendingPayments,
        recentSupportMessages: current.recentSupportMessages,
      ),
    );
  }

  void applyPaymentReviewed(PaymentRequestModel updated, {bool userWasPro = false}) {
    final current = state.valueOrNull;
    if (current == null) return;
    final s = current.stats;
    final wasInPending =
        current.recentPendingPayments.any((p) => p.id == updated.id);
    final nextPendingList =
        current.recentPendingPayments.where((p) => p.id != updated.id).toList();
    final isNowPro = updated.isApproved;
    final nextPro = (isNowPro && !userWasPro) ? s.proUsers + 1 : s.proUsers;

    final nextHistory = [...current.monthlyIncomeHistory];
    if (updated.isApproved && nextHistory.isNotEmpty) {
      final last = nextHistory.last;
      nextHistory[nextHistory.length - 1] = MonthlyIncomePoint(
        month: last.month,
        label: last.label,
        incomeInr: last.incomeInr + updated.amountInr,
        count: last.count + 1,
      );
    }

    state = AsyncValue.data(
      AdminDashboardModel(
        stats: AdminStatsModel(
          totalUsers: s.totalUsers,
          proUsers: nextPro,
          freeUsers: math.max(0, s.totalUsers - nextPro),
          pendingPayments: wasInPending || s.pendingPayments > 0
              ? math.max(0, s.pendingPayments - 1)
              : 0,
          approvedPaymentsCount:
              updated.isApproved ? s.approvedPaymentsCount + 1 : s.approvedPaymentsCount,
          totalApprovedRevenueInr: updated.isApproved
              ? s.totalApprovedRevenueInr + updated.amountInr
              : s.totalApprovedRevenueInr,
          currentMonthIncomeInr: updated.isApproved
              ? s.currentMonthIncomeInr + updated.amountInr
              : s.currentMonthIncomeInr,
          currentMonthApprovedCount: updated.isApproved
              ? s.currentMonthApprovedCount + 1
              : s.currentMonthApprovedCount,
          previousMonthIncomeInr: s.previousMonthIncomeInr,
          currentMonthLabel: s.currentMonthLabel,
          openMessages: s.openMessages,
          newSignupsCount: s.newSignupsCount,
          deletedUsersCount: s.deletedUsersCount,
          unreadAlerts: math.max(0, s.unreadAlerts - 1),
        ),
        monthlyIncomeHistory: nextHistory,
        recentPendingPayments: nextPendingList,
        recentSupportMessages: current.recentSupportMessages,
      ),
    );
  }

  void applySupportReplied(SupportMessageModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final s = current.stats;
    final nextMsgs = updated.isResolved
        ? current.recentSupportMessages.where((m) => m.id != updated.id).toList()
        : current.recentSupportMessages
            .map((m) => m.id == updated.id ? updated : m)
            .toList();
    state = AsyncValue.data(
      AdminDashboardModel(
        stats: AdminStatsModel(
          totalUsers: s.totalUsers,
          proUsers: s.proUsers,
          freeUsers: s.freeUsers,
          pendingPayments: s.pendingPayments,
          approvedPaymentsCount: s.approvedPaymentsCount,
          totalApprovedRevenueInr: s.totalApprovedRevenueInr,
          currentMonthIncomeInr: s.currentMonthIncomeInr,
          currentMonthApprovedCount: s.currentMonthApprovedCount,
          previousMonthIncomeInr: s.previousMonthIncomeInr,
          currentMonthLabel: s.currentMonthLabel,
          openMessages:
              updated.isResolved ? math.max(0, s.openMessages - 1) : s.openMessages,
          newSignupsCount: s.newSignupsCount,
          deletedUsersCount: s.deletedUsersCount,
          unreadAlerts: s.unreadAlerts,
        ),
        monthlyIncomeHistory: current.monthlyIncomeHistory,
        recentPendingPayments: current.recentPendingPayments,
        recentSupportMessages: nextMsgs,
      ),
    );
  }

  void applyUserDeleted(String userId) {
    final current = state.valueOrNull;
    if (current == null) return;
    final s = current.stats;
    final nextTotal = math.max(0, s.totalUsers - 1);
    state = AsyncValue.data(
      AdminDashboardModel(
        stats: AdminStatsModel(
          totalUsers: nextTotal,
          proUsers: math.min(s.proUsers, nextTotal),
          freeUsers: math.min(s.freeUsers, nextTotal),
          pendingPayments: s.pendingPayments,
          approvedPaymentsCount: s.approvedPaymentsCount,
          totalApprovedRevenueInr: s.totalApprovedRevenueInr,
          currentMonthIncomeInr: s.currentMonthIncomeInr,
          currentMonthApprovedCount: s.currentMonthApprovedCount,
          previousMonthIncomeInr: s.previousMonthIncomeInr,
          currentMonthLabel: s.currentMonthLabel,
          openMessages: s.openMessages,
          newSignupsCount: s.newSignupsCount,
          deletedUsersCount: s.deletedUsersCount + 1,
          unreadAlerts: s.unreadAlerts + 1,
        ),
        monthlyIncomeHistory: current.monthlyIncomeHistory,
        recentPendingPayments: current.recentPendingPayments
            .where((p) => p.userId != userId)
            .toList(),
        recentSupportMessages: current.recentSupportMessages
            .where((m) => m.userId != userId)
            .toList(),
      ),
    );
  }

  void clearUnreadAlerts() {
    final current = state.valueOrNull;
    if (current == null) return;
    final s = current.stats;
    state = AsyncValue.data(
      AdminDashboardModel(
        stats: AdminStatsModel(
          totalUsers: s.totalUsers,
          proUsers: s.proUsers,
          freeUsers: s.freeUsers,
          pendingPayments: s.pendingPayments,
          approvedPaymentsCount: s.approvedPaymentsCount,
          totalApprovedRevenueInr: s.totalApprovedRevenueInr,
          currentMonthIncomeInr: s.currentMonthIncomeInr,
          currentMonthApprovedCount: s.currentMonthApprovedCount,
          previousMonthIncomeInr: s.previousMonthIncomeInr,
          currentMonthLabel: s.currentMonthLabel,
          openMessages: s.openMessages,
          newSignupsCount: 0,
          deletedUsersCount: 0,
          unreadAlerts: 0,
        ),
        monthlyIncomeHistory: current.monthlyIncomeHistory,
        recentPendingPayments: current.recentPendingPayments,
        recentSupportMessages: current.recentSupportMessages,
      ),
    );
  }
}

final adminDashboardProvider =
    AsyncNotifierProvider<AdminDashboardNotifier, AdminDashboardModel>(
        AdminDashboardNotifier.new);

class AdminUsersNotifier extends AsyncNotifier<List<AdminUserModel>> {
  @override
  Future<List<AdminUserModel>> build() async {
    final auth = ref.watch(
      authProvider.select((s) => (status: s.status, isAdmin: s.user?.isAdmin == true)),
    );
    final filter = ref.watch(adminUserFilterProvider);
    final search = ref.watch(adminUserSearchProvider);
    if (auth.status != AuthStatus.authenticated || !auth.isAdmin) {
      return const [];
    }
    return _fetch(filter: filter, search: search);
  }

  Future<List<AdminUserModel>> _fetch({
    required String filter,
    required String search,
  }) async {
    final data = await ref.read(dioClientProvider).get(
      '/admin/users',
      queryParameters: {
        'filter': filter,
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final raw = (data['users'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(AdminUserModel.fromJson)
        .toList();
  }

  Future<void> refresh({bool silent = true}) async {
    final filter = ref.read(adminUserFilterProvider);
    final search = ref.read(adminUserSearchProvider);
    if (!silent || !state.hasValue) {
      state = const AsyncValue.loading();
    }
    final next = await AsyncValue.guard(() => _fetch(filter: filter, search: search));
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  void applyUpdatedUser(AdminUserModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final filter = ref.read(adminUserFilterProvider);
    final matchesFilter = filter == 'ALL' ||
        (filter == 'PRO' && updated.isPro) ||
        (filter == 'FREE' && !updated.isPro);

    if (!matchesFilter) {
      state = AsyncValue.data(
        current.where((u) => u.id != updated.id).toList(),
      );
      return;
    }

    state = AsyncValue.data(
      current.map((u) => u.id == updated.id ? updated : u).toList(),
    );
  }

  void removeUser(String userId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.where((u) => u.id != userId).toList(),
    );
  }
}

final adminUsersProvider =
    AsyncNotifierProvider<AdminUsersNotifier, List<AdminUserModel>>(
        AdminUsersNotifier.new);

class AdminPaymentsNotifier extends AsyncNotifier<List<PaymentRequestModel>> {
  @override
  Future<List<PaymentRequestModel>> build() async {
    final auth = ref.watch(
      authProvider.select((s) => (status: s.status, isAdmin: s.user?.isAdmin == true)),
    );
    final status = ref.watch(adminPaymentFilterProvider);
    if (auth.status != AuthStatus.authenticated || !auth.isAdmin) {
      return const [];
    }
    return _fetch(status);
  }

  Future<List<PaymentRequestModel>> _fetch(String status) async {
    final data = await ref.read(dioClientProvider).get(
      '/admin/payments',
      queryParameters: {'status': status},
    );
    final raw = (data['payments'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PaymentRequestModel.fromJson)
        .toList();
  }

  Future<void> refresh({bool silent = true}) async {
    final status = ref.read(adminPaymentFilterProvider);
    if (!silent || !state.hasValue) {
      state = const AsyncValue.loading();
    }
    final next = await AsyncValue.guard(() => _fetch(status));
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  void applyUpdatedPayment(PaymentRequestModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final filter = ref.read(adminPaymentFilterProvider);
    final matchesFilter = filter == 'ALL' || updated.status == filter;
    if (!matchesFilter) {
      state = AsyncValue.data(
        current.where((p) => p.id != updated.id).toList(),
      );
      return;
    }
    state = AsyncValue.data(
      current.map((p) => p.id == updated.id ? updated : p).toList(),
    );
  }

  void removeUserPayments(String userId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.where((p) => p.userId != userId).toList(),
    );
  }
}

final adminPaymentsProvider =
    AsyncNotifierProvider<AdminPaymentsNotifier, List<PaymentRequestModel>>(
        AdminPaymentsNotifier.new);

class AdminNotificationsNotifier
    extends AsyncNotifier<AdminNotificationsFeed> {
  @override
  Future<AdminNotificationsFeed> build() async {
    final auth = ref.watch(
      authProvider.select((s) => (status: s.status, isAdmin: s.user?.isAdmin == true)),
    );
    if (auth.status != AuthStatus.authenticated || !auth.isAdmin) {
      return const AdminNotificationsFeed(unreadCount: 0, alerts: []);
    }
    return _fetch();
  }

  Future<AdminNotificationsFeed> _fetch() async {
    final data = await ref.read(dioClientProvider).get('/admin/notifications');
    return AdminNotificationsFeed.fromJson(data);
  }

  Future<void> refresh({bool silent = true}) async {
    if (!silent || !state.hasValue) {
      state = const AsyncValue.loading();
    }
    final next = await AsyncValue.guard(_fetch);
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  void applyPaymentReviewed(PaymentRequestModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final nextAlerts = current.alerts.map((a) {
      if (a.type == 'PAYMENT_REQUEST' && a.payment?.id == updated.id) {
        return AdminAlertItem(
          id: a.id,
          type: a.type,
          unread: false,
          createdAt: a.createdAt,
          payment: updated,
          support: a.support,
          newUser: a.newUser,
          deletedUser: a.deletedUser,
        );
      }
      return a;
    }).toList();
    state = AsyncValue.data(
      AdminNotificationsFeed(
        unreadCount: nextAlerts.where((a) => a.unread).length,
        alerts: nextAlerts,
      ),
    );
  }

  void applySupportReplied(SupportMessageModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final nextAlerts = current.alerts.map((a) {
      if (a.type == 'SUPPORT_MESSAGE' && a.support?.id == updated.id) {
        return AdminAlertItem(
          id: a.id,
          type: a.type,
          unread: false,
          createdAt: a.createdAt,
          payment: a.payment,
          support: updated,
          newUser: a.newUser,
          deletedUser: a.deletedUser,
        );
      }
      return a;
    }).toList();
    state = AsyncValue.data(
      AdminNotificationsFeed(
        unreadCount: nextAlerts.where((a) => a.unread).length,
        alerts: nextAlerts,
      ),
    );
  }

  void removeUserAlerts(String userId) {
    final current = state.valueOrNull;
    if (current == null) return;
    final nextAlerts = current.alerts.where((a) {
      if (a.newUser?.id == userId) return false;
      if (a.payment?.userId == userId) return false;
      if (a.support?.userId == userId) return false;
      return true;
    }).toList();
    state = AsyncValue.data(
      AdminNotificationsFeed(
        unreadCount: nextAlerts.where((a) => a.unread).length,
        alerts: nextAlerts,
      ),
    );
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current != null) {
      final readAlerts = current.alerts
          .map(
            (a) => AdminAlertItem(
              id: a.id,
              type: a.type,
              unread: false,
              createdAt: a.createdAt,
              payment: a.payment,
              support: a.support,
              newUser: a.newUser,
              deletedUser: a.deletedUser,
            ),
          )
          .toList();
      state = AsyncValue.data(
        AdminNotificationsFeed(unreadCount: 0, alerts: readAlerts),
      );
      ref.read(adminDashboardProvider.notifier).clearUnreadAlerts();
    }
    await ref.read(dioClientProvider).post('/admin/notifications/mark-read');
  }
}

final adminNotificationsProvider = AsyncNotifierProvider<
    AdminNotificationsNotifier, AdminNotificationsFeed>(
  AdminNotificationsNotifier.new,
);

class AdminUserDashboardNotifier
    extends FamilyAsyncNotifier<AdminUserDashboardModel, String> {
  @override
  Future<AdminUserDashboardModel> build(String arg) async {
    return _fetch(arg);
  }

  Future<AdminUserDashboardModel> _fetch(String userId) async {
    final data = await ref
        .read(dioClientProvider)
        .get('/admin/users/$userId/dashboard');
    return AdminUserDashboardModel.fromJson(data);
  }

  Future<void> refresh({bool silent = true}) async {
    if (!silent || !state.hasValue) {
      state = const AsyncValue.loading();
    }
    final next = await AsyncValue.guard(() => _fetch(arg));
    if (next.hasValue || !state.hasValue) {
      state = next;
    }
  }

  void applyProStatus({
    required bool isPro,
    required DateTime? proExpiresAt,
  }) {
    final current = state.valueOrNull;
    if (current == null) return;
    final u = current.user;
    final t = current.tracking;
    final nextUser = AdminUserDetailProfile(
      id: u.id,
      fullName: u.fullName,
      email: u.email,
      password: u.password,
      isPro: isPro,
      proExpiresAt: proExpiresAt,
      createdAt: u.createdAt,
      timezone: u.timezone,
      proDaysLeft: isPro ? _computeProDaysLeft(proExpiresAt) : 0,
      fitnessGoal: u.fitnessGoal,
      heightCm: u.heightCm,
      weightKg: u.weightKg,
      age: u.age,
      targetCalories: u.targetCalories,
      targetProteinGrams: u.targetProteinGrams,
    );
    final nextTracking = AdminUserTrackingStats(
      plansCount: t.plansCount,
      activePlansCount: t.activePlansCount,
      tasksCount: t.tasksCount,
      completedTasksCount: t.completedTasksCount,
      totalDailyLogsCount: t.totalDailyLogsCount,
      foodLogsCount: t.foodLogsCount,
      runsCount: t.runsCount,
      totalRunDistanceMeters: t.totalRunDistanceMeters,
      totalRunCalories: t.totalRunCalories,
      aiScansToday: t.aiScansToday,
      aiDailyLimit: isPro ? 20 : 2,
      aiTotalScans: t.aiTotalScans,
    );
    state = AsyncValue.data(
      AdminUserDashboardModel(
        user: nextUser,
        tracking: nextTracking,
        recentPlans: current.recentPlans,
        recentRuns: current.recentRuns,
        paymentRequests: current.paymentRequests,
        supportMessages: current.supportMessages,
      ),
    );
  }

  void applyPaymentUpdate(PaymentRequestModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final nextPayments = current.paymentRequests
        .map((p) => p.id == updated.id ? updated : p)
        .toList();

    final u = current.user;
    final t = current.tracking;
    final nextIsPro = updated.isApproved ? true : u.isPro;
    final nextExpiry = updated.isApproved
        ? (updated.user?.proExpiresAt ?? u.proExpiresAt)
        : u.proExpiresAt;

    state = AsyncValue.data(
      AdminUserDashboardModel(
        user: updated.isApproved
            ? AdminUserDetailProfile(
                id: u.id,
                fullName: u.fullName,
                email: u.email,
                password: u.password,
                isPro: nextIsPro,
                proExpiresAt: nextExpiry,
                createdAt: u.createdAt,
                timezone: u.timezone,
                proDaysLeft: _computeProDaysLeft(nextExpiry),
                fitnessGoal: u.fitnessGoal,
                heightCm: u.heightCm,
                weightKg: u.weightKg,
                age: u.age,
                targetCalories: u.targetCalories,
                targetProteinGrams: u.targetProteinGrams,
              )
            : u,
        tracking: updated.isApproved
            ? AdminUserTrackingStats(
                plansCount: t.plansCount,
                activePlansCount: t.activePlansCount,
                tasksCount: t.tasksCount,
                completedTasksCount: t.completedTasksCount,
                totalDailyLogsCount: t.totalDailyLogsCount,
                foodLogsCount: t.foodLogsCount,
                runsCount: t.runsCount,
                totalRunDistanceMeters: t.totalRunDistanceMeters,
                totalRunCalories: t.totalRunCalories,
                aiScansToday: t.aiScansToday,
                aiDailyLimit: 20,
                aiTotalScans: t.aiTotalScans,
              )
            : t,
        recentPlans: current.recentPlans,
        recentRuns: current.recentRuns,
        paymentRequests: nextPayments,
        supportMessages: current.supportMessages,
      ),
    );
  }

  void applySupportUpdate(SupportMessageModel updated) {
    final current = state.valueOrNull;
    if (current == null) return;
    final nextMsgs = current.supportMessages
        .map((m) => m.id == updated.id ? updated : m)
        .toList();
    state = AsyncValue.data(
      AdminUserDashboardModel(
        user: current.user,
        tracking: current.tracking,
        recentPlans: current.recentPlans,
        recentRuns: current.recentRuns,
        paymentRequests: current.paymentRequests,
        supportMessages: nextMsgs,
      ),
    );
  }
}

final adminUserDashboardProvider = AsyncNotifierProvider.family<
    AdminUserDashboardNotifier, AdminUserDashboardModel, String>(
  AdminUserDashboardNotifier.new,
);

class AdminActionsController {
  AdminActionsController(this._ref);
  final Ref _ref;

  Future<AdminUserModel> toggleUserPro({
    required String userId,
    required bool grant,
    int durationDays = 30,
  }) async {
    final prevUser = _ref
        .read(adminUsersProvider)
        .valueOrNull
        ?.where((u) => u.id == userId)
        .firstOrNull;
    final prevDashUser =
        _ref.read(adminUserDashboardProvider(userId)).valueOrNull?.user;
    final wasPro = prevDashUser?.isPro ?? prevUser?.isPro ?? false;

    final data = await _ref.read(dioClientProvider).post(
      '/admin/users/$userId/pro',
      data: {
        'grant': grant,
        if (grant) 'durationDays': durationDays,
      },
    );
    final updatedUser =
        AdminUserModel.fromJson(data['user'] as Map<String, dynamic>);

    _ref
        .read(adminUserDashboardProvider(userId).notifier)
        .applyProStatus(isPro: updatedUser.isPro, proExpiresAt: updatedUser.proExpiresAt);
    _ref.read(adminUsersProvider.notifier).applyUpdatedUser(updatedUser);
    _ref
        .read(adminDashboardProvider.notifier)
        .applyProChange(wasPro: wasPro, isPro: updatedUser.isPro);
    return updatedUser;
  }

  Future<void> deleteUser(String userId) async {
    await _ref.read(dioClientProvider).delete('/admin/users/$userId');
    _ref.read(adminUsersProvider.notifier).removeUser(userId);
    _ref.read(adminPaymentsProvider.notifier).removeUserPayments(userId);
    _ref.read(adminNotificationsProvider.notifier).removeUserAlerts(userId);
    _ref.read(adminDashboardProvider.notifier).applyUserDeleted(userId);
    unawaited(refreshAll(silent: true));
  }

  Future<PaymentRequestModel> reviewPayment({
    required String paymentId,
    required String action, // APPROVE | REJECT
    String rejectionReason = '',
    String? userId,
  }) async {
    final data = await _ref.read(dioClientProvider).post(
      '/admin/payments/$paymentId/review',
      data: {
        'action': action,
        if (rejectionReason.trim().isNotEmpty)
          'rejectionReason': rejectionReason.trim(),
      },
    );
    final updated = PaymentRequestModel.fromJson(
      data['payment'] as Map<String, dynamic>,
    );

    final targetUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : updated.userId;

    _ref.read(adminPaymentsProvider.notifier).applyUpdatedPayment(updated);
    _ref.read(adminNotificationsProvider.notifier).applyPaymentReviewed(updated);
    _ref.read(adminDashboardProvider.notifier).applyPaymentReviewed(updated);

    if (targetUserId.isNotEmpty) {
      _ref
          .read(adminUserDashboardProvider(targetUserId).notifier)
          .applyPaymentUpdate(updated);
      if (updated.isApproved && updated.user != null) {
        final existingListUser = _ref
            .read(adminUsersProvider)
            .valueOrNull
            ?.where((u) => u.id == targetUserId)
            .firstOrNull;
        if (existingListUser != null) {
          _ref.read(adminUsersProvider.notifier).applyUpdatedUser(
                AdminUserModel(
                  id: existingListUser.id,
                  fullName: existingListUser.fullName,
                  email: existingListUser.email,
                  password: existingListUser.password,
                  isPro: true,
                  proExpiresAt: updated.user!.proExpiresAt,
                  createdAt: existingListUser.createdAt,
                ),
              );
        }
      }
    }
    return updated;
  }

  Future<SupportMessageModel> replySupportMessage({
    required String messageId,
    required String adminReply,
    String status = 'RESOLVED',
    String? userId,
  }) async {
    final data = await _ref.read(dioClientProvider).post(
      '/admin/support/$messageId/reply',
      data: {
        'adminReply': adminReply.trim(),
        'status': status,
      },
    );
    final updated = SupportMessageModel.fromJson(
      data['supportMessage'] as Map<String, dynamic>,
    );

    final targetUserId = (userId != null && userId.isNotEmpty)
        ? userId
        : updated.userId;

    _ref
        .read(adminNotificationsProvider.notifier)
        .applySupportReplied(updated);
    _ref.read(adminDashboardProvider.notifier).applySupportReplied(updated);
    if (targetUserId.isNotEmpty) {
      _ref
          .read(adminUserDashboardProvider(targetUserId).notifier)
          .applySupportUpdate(updated);
    }
    return updated;
  }

  Future<void> refreshAll({bool silent = true}) async {
    await Future.wait([
      _ref.read(adminDashboardProvider.notifier).refresh(silent: silent),
      _ref.read(adminUsersProvider.notifier).refresh(silent: silent),
      _ref.read(adminPaymentsProvider.notifier).refresh(silent: silent),
      _ref.read(adminNotificationsProvider.notifier).refresh(silent: silent),
    ]);
  }
}

final adminActionsProvider = Provider<AdminActionsController>((ref) {
  return AdminActionsController(ref);
});
