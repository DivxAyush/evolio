import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/payment_support_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class PaymentStatusNotifier extends AsyncNotifier<PaymentConfigStatus> {
  static const _fallback = PaymentConfigStatus(
    upiVpa: 'trivon@upi',
    payeeName: 'Trivon Evolio',
    amountInr: 1,
    durationDays: 30,
    isPro: false,
  );

  @override
  Future<PaymentConfigStatus> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isAdmin == true) {
      return _fallback;
    }
    return _fetch();
  }

  Future<PaymentConfigStatus> _fetch() async {
    final data = await ref.read(dioClientProvider).get('/payments/config');
    return PaymentConfigStatus.fromJson(data);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final cfg = await _fetch();
      await ref.read(authProvider.notifier).refreshProfile();
      return cfg;
    });
  }

  /// Polls payment config & user profile silently without showing a spinner.
  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user == null ||
        auth.user!.isAdmin) {
      return;
    }
    try {
      final cfg = await _fetch();
      if (ref.read(authProvider).status != AuthStatus.authenticated) return;
      state = AsyncValue.data(cfg);
      await ref.read(authProvider.notifier).silentRefreshProfile();
    } catch (_) {}
  }

  Future<PaymentRequestModel> submitUpiPayment({
    required String utr,
    required String paymentApp,
  }) async {
    final data = await ref.read(dioClientProvider).post(
      '/payments/upi-request',
      data: {
        'utr': utr.trim().toUpperCase(),
        'paymentApp': paymentApp,
      },
    );
    final req = PaymentRequestModel.fromJson(
      data['paymentRequest'] as Map<String, dynamic>,
    );
    final current = state.valueOrNull ?? _fallback;
    state = AsyncValue.data(
      PaymentConfigStatus(
        upiVpa: current.upiVpa,
        payeeName: current.payeeName,
        amountInr: current.amountInr,
        durationDays: current.durationDays,
        isPro: current.isPro,
        proExpiresAt: current.proExpiresAt,
        latestRequest: req,
      ),
    );
    return req;
  }
}

final paymentStatusProvider =
    AsyncNotifierProvider<PaymentStatusNotifier, PaymentConfigStatus>(
        PaymentStatusNotifier.new);

class SupportMessagesNotifier extends AsyncNotifier<List<SupportMessageModel>> {
  @override
  Future<List<SupportMessageModel>> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isAdmin == true) {
      return const [];
    }
    return _fetch();
  }

  Future<List<SupportMessageModel>> _fetch() async {
    final data = await ref.read(dioClientProvider).get('/support/messages');
    final raw = (data['messages'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SupportMessageModel.fromJson)
        .toList();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetch);
  }

  Future<SupportMessageModel> sendMessage({
    required String subject,
    required String message,
  }) async {
    final data = await ref.read(dioClientProvider).post(
      '/support/messages',
      data: {
        'subject': subject.trim(),
        'message': message.trim(),
      },
    );
    final created = SupportMessageModel.fromJson(
      data['supportMessage'] as Map<String, dynamic>,
    );
    final current = state.valueOrNull ?? const [];
    state = AsyncValue.data([created, ...current]);
    return created;
  }
}

final supportMessagesProvider =
    AsyncNotifierProvider<SupportMessagesNotifier, List<SupportMessageModel>>(
        SupportMessagesNotifier.new);
