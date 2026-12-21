import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/payment_support_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final adminUserFilterProvider = StateProvider<String>((ref) => 'ALL');
final adminUserSearchProvider = StateProvider<String>((ref) => '');
final adminPaymentFilterProvider = StateProvider<String>((ref) => 'PENDING');

class AdminDashboardNotifier extends AsyncNotifier<AdminDashboardModel> {
  @override
  Future<AdminDashboardModel> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin != true) {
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

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetch);
  }
}

final adminDashboardProvider =
    AsyncNotifierProvider<AdminDashboardNotifier, AdminDashboardModel>(
        AdminDashboardNotifier.new);

class AdminUsersNotifier extends AsyncNotifier<List<AdminUserModel>> {
  @override
  Future<List<AdminUserModel>> build() async {
    final auth = ref.watch(authProvider);
    final filter = ref.watch(adminUserFilterProvider);
    final search = ref.watch(adminUserSearchProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin != true) {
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

  Future<void> refresh() async {
    final filter = ref.read(adminUserFilterProvider);
    final search = ref.read(adminUserSearchProvider);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetch(filter: filter, search: search));
  }
}

final adminUsersProvider =
    AsyncNotifierProvider<AdminUsersNotifier, List<AdminUserModel>>(
        AdminUsersNotifier.new);

class AdminPaymentsNotifier extends AsyncNotifier<List<PaymentRequestModel>> {
  @override
  Future<List<PaymentRequestModel>> build() async {
    final auth = ref.watch(authProvider);
    final status = ref.watch(adminPaymentFilterProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin != true) {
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

  Future<void> refresh() async {
    final status = ref.read(adminPaymentFilterProvider);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetch(status));
  }
}

final adminPaymentsProvider =
    AsyncNotifierProvider<AdminPaymentsNotifier, List<PaymentRequestModel>>(
        AdminPaymentsNotifier.new);

class AdminNotificationsNotifier
    extends AsyncNotifier<AdminNotificationsFeed> {
  @override
  Future<AdminNotificationsFeed> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin != true) {
      return const AdminNotificationsFeed(unreadCount: 0, alerts: []);
    }
    return _fetch();
  }

  Future<AdminNotificationsFeed> _fetch() async {
    final data = await ref.read(dioClientProvider).get('/admin/notifications');
    return AdminNotificationsFeed.fromJson(data);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetch);
  }

  Future<void> markAllRead() async {
    await ref.read(dioClientProvider).post('/admin/notifications/mark-read');
    await Future.wait([
      refresh(),
      ref.read(adminDashboardProvider.notifier).refresh(),
    ]);
  }
}

final adminNotificationsProvider = AsyncNotifierProvider<
    AdminNotificationsNotifier, AdminNotificationsFeed>(
  AdminNotificationsNotifier.new,
);

class AdminActionsController {
  AdminActionsController(this._ref);
  final Ref _ref;

  Future<void> toggleUserPro({
    required String userId,
    required bool grant,
    int durationDays = 30,
  }) async {
    await _ref.read(dioClientProvider).post(
      '/admin/users/$userId/pro',
      data: {
        'grant': grant,
        if (grant) 'durationDays': durationDays,
      },
    );
    _ref.invalidate(adminUserDashboardProvider(userId));
    await refreshAll();
  }

  Future<void> reviewPayment({
    required String paymentId,
    required String action, // APPROVE | REJECT
    String rejectionReason = '',
    String? userId,
  }) async {
    await _ref.read(dioClientProvider).post(
      '/admin/payments/$paymentId/review',
      data: {
        'action': action,
        if (rejectionReason.trim().isNotEmpty)
          'rejectionReason': rejectionReason.trim(),
      },
    );
    if (userId != null && userId.isNotEmpty) {
      _ref.invalidate(adminUserDashboardProvider(userId));
    }
    await refreshAll();
  }

  Future<void> replySupportMessage({
    required String messageId,
    required String adminReply,
    String status = 'RESOLVED',
    String? userId,
  }) async {
    await _ref.read(dioClientProvider).post(
      '/admin/support/$messageId/reply',
      data: {
        'adminReply': adminReply.trim(),
        'status': status,
      },
    );
    if (userId != null && userId.isNotEmpty) {
      _ref.invalidate(adminUserDashboardProvider(userId));
    }
    await refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      _ref.read(adminDashboardProvider.notifier).refresh(),
      _ref.read(adminUsersProvider.notifier).refresh(),
      _ref.read(adminPaymentsProvider.notifier).refresh(),
      _ref.read(adminNotificationsProvider.notifier).refresh(),
    ]);
  }
}

final adminActionsProvider = Provider<AdminActionsController>((ref) {
  return AdminActionsController(ref);
});

final adminUserDashboardProvider =
    FutureProvider.family<AdminUserDashboardModel, String>((ref, userId) async {
  final data = await ref
      .read(dioClientProvider)
      .get('/admin/users/$userId/dashboard');
  return AdminUserDashboardModel.fromJson(data);
});
