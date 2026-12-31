import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/image_utils.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import 'evobite_model.dart';

String _todayLocalIso() => DateFormat('yyyy-MM-dd').format(DateTime.now());

class AiQuotaStatus {
  const AiQuotaStatus({
    required this.dailyLimit,
    required this.freeDailyLimit,
    required this.proDailyLimit,
    required this.usedToday,
    required this.remainingToday,
    required this.isPro,
    this.quotaDate = '',
  });

  final int dailyLimit;
  final int freeDailyLimit;
  final int proDailyLimit;
  final int usedToday;
  final int remainingToday;
  final bool isPro;
  final String quotaDate;

  AiQuotaStatus withEffectivePro(bool isProActive) {
    final nextLimit = isProActive ? proDailyLimit : freeDailyLimit;
    return AiQuotaStatus(
      dailyLimit: nextLimit,
      freeDailyLimit: freeDailyLimit,
      proDailyLimit: proDailyLimit,
      usedToday: usedToday,
      remainingToday: (nextLimit - usedToday).clamp(0, nextLimit),
      isPro: isProActive,
      quotaDate: quotaDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'dailyLimit': dailyLimit,
        'freeDailyLimit': freeDailyLimit,
        'proDailyLimit': proDailyLimit,
        'usedToday': usedToday,
        'remainingToday': remainingToday,
        'isPro': isPro,
        'quotaDate': quotaDate.isNotEmpty ? quotaDate : _todayLocalIso(),
      };

  factory AiQuotaStatus.fallback(bool isPro, {String? quotaDate}) =>
      AiQuotaStatus(
        dailyLimit: isPro ? 20 : 2,
        freeDailyLimit: 2,
        proDailyLimit: 20,
        usedToday: 0,
        remainingToday: isPro ? 20 : 2,
        isPro: isPro,
        quotaDate: quotaDate ?? _todayLocalIso(),
      );

  factory AiQuotaStatus.fromJson(
    Map<String, dynamic> json,
    bool fallbackIsPro,
  ) {
    final isPro = (json['isPro'] as bool?) ?? fallbackIsPro;
    final freeLimit = (json['freeDailyLimit'] as num?)?.toInt() ?? 2;
    final proLimit = (json['proDailyLimit'] as num?)?.toInt() ?? 20;
    final dailyLimit =
        (json['dailyLimit'] as num?)?.toInt() ?? (isPro ? proLimit : freeLimit);
    final usedToday = (json['usedToday'] as num?)?.toInt() ?? 0;
    final remaining = (json['remainingToday'] as num?)?.toInt() ??
        (dailyLimit - usedToday).clamp(0, dailyLimit);
    return AiQuotaStatus(
      dailyLimit: dailyLimit,
      freeDailyLimit: freeLimit,
      proDailyLimit: proLimit,
      usedToday: usedToday,
      remainingToday: remaining,
      isPro: isPro,
      quotaDate: (json['quotaDate'] as String?) ?? _todayLocalIso(),
    );
  }
}

class AiQuotaNotifier extends AsyncNotifier<AiQuotaStatus> {
  @override
  Future<AiQuotaStatus> build() async {
    final auth = ref.watch(authProvider);
    final isPro = auth.user?.isProActive ?? false;
    final userId = auth.user?.id;
    if (auth.status != AuthStatus.authenticated ||
        userId == null ||
        userId.isEmpty) {
      return AiQuotaStatus.fallback(false);
    }

    final localPrefs = ref.read(localPreferencesServiceProvider);
    final cachedJson = localPrefs.getCachedScopedJson(userId, 'ai_quota');
    final today = _todayLocalIso();

    if (cachedJson != null) {
      final cachedDate = (cachedJson['quotaDate'] as String?) ?? '';
      if (cachedDate == today) {
        final cached =
            AiQuotaStatus.fromJson(cachedJson, isPro).withEffectivePro(isPro);
        unawaited(silentRefresh());
        return cached;
      }
    }

    try {
      return await _fetchAndCache(userId, isPro);
    } catch (_) {
      return AiQuotaStatus.fallback(isPro, quotaDate: today);
    }
  }

  Future<AiQuotaStatus> _fetchAndCache(String userId, bool isPro) async {
    final data = await ref.read(dioClientProvider).get('/food/quota');
    final quotaJson = data['quota'] as Map<String, dynamic>? ?? data;
    final fetched =
        AiQuotaStatus.fromJson(quotaJson, isPro).withEffectivePro(isPro);
    final localPrefs = ref.read(localPreferencesServiceProvider);
    await localPrefs.cacheScopedJson(userId, 'ai_quota', fetched.toJson());
    return fetched;
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    final userId = auth.user?.id;
    final isPro = auth.user?.isProActive ?? false;
    if (auth.status != AuthStatus.authenticated ||
        userId == null ||
        userId.isEmpty) {
      return;
    }
    try {
      final fresh = await _fetchAndCache(userId, isPro);
      final currentAuth = ref.read(authProvider);
      if (currentAuth.status != AuthStatus.authenticated ||
          currentAuth.user?.id != userId) {
        return;
      }
      state = AsyncValue.data(fresh);
    } catch (_) {
      // Keep cached / current value on transient network failure.
    }
  }

  Future<void> applyQuota(AiQuotaStatus quota) async {
    final auth = ref.read(authProvider);
    final isPro = auth.user?.isProActive ?? quota.isPro;
    final normalized = quota.withEffectivePro(isPro);
    state = AsyncValue.data(normalized);
    final userId = auth.user?.id;
    if (userId != null && userId.isNotEmpty) {
      await ref
          .read(localPreferencesServiceProvider)
          .cacheScopedJson(userId, 'ai_quota', normalized.toJson());
    }
  }

  Future<void> incrementUsedOptimistic() async {
    final auth = ref.read(authProvider);
    final isPro = auth.user?.isProActive ?? false;
    final cur = state.valueOrNull ?? AiQuotaStatus.fallback(isPro);
    final nextUsed = (cur.usedToday + 1).clamp(0, cur.dailyLimit);
    final next = AiQuotaStatus(
      dailyLimit: cur.dailyLimit,
      freeDailyLimit: cur.freeDailyLimit,
      proDailyLimit: cur.proDailyLimit,
      usedToday: nextUsed,
      remainingToday: (cur.dailyLimit - nextUsed).clamp(0, cur.dailyLimit),
      isPro: isPro,
      quotaDate: _todayLocalIso(),
    );
    await applyQuota(next);
  }

  Future<void> markExhausted() async {
    final auth = ref.read(authProvider);
    final isPro = auth.user?.isProActive ?? false;
    final cur = state.valueOrNull ?? AiQuotaStatus.fallback(isPro);
    final exhausted = AiQuotaStatus(
      dailyLimit: cur.dailyLimit,
      freeDailyLimit: cur.freeDailyLimit,
      proDailyLimit: cur.proDailyLimit,
      usedToday: cur.dailyLimit,
      remainingToday: 0,
      isPro: isPro,
      quotaDate: _todayLocalIso(),
    );
    await applyQuota(exhausted);
  }
}

final aiQuotaProvider = AsyncNotifierProvider<AiQuotaNotifier, AiQuotaStatus>(
  AiQuotaNotifier.new,
);

enum FoodScanStage { idle, preview, analyzing, result, error }

class FoodScanState {
  const FoodScanState({
    this.stage = FoodScanStage.idle,
    this.capturedFile,
    this.result,
    this.errorMessage,
  });

  final FoodScanStage stage;
  final File? capturedFile;
  final FoodAnalysisResult? result;
  final String? errorMessage;

  FoodScanState copyWith({
    FoodScanStage? stage,
    File? capturedFile,
    bool clearFile = false,
    FoodAnalysisResult? result,
    bool clearResult = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FoodScanState(
      stage: stage ?? this.stage,
      capturedFile: clearFile ? null : (capturedFile ?? this.capturedFile),
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class FoodScanNotifier extends Notifier<FoodScanState> {
  CancelToken? _cancelToken;

  @override
  FoodScanState build() => const FoodScanState();

  void setCapturedImage(File file) {
    state = FoodScanState(
      stage: FoodScanStage.preview,
      capturedFile: file,
    );
  }

  Future<void> analyzeCapturedImage() async {
    final file = state.capturedFile;
    if (file == null || state.stage == FoodScanStage.analyzing) return;

    _cancelToken?.cancel();
    _cancelToken = CancelToken();

    state = state.copyWith(
      stage: FoodScanStage.analyzing,
      clearError: true,
    );

    try {
      final compressed = await ImageUtils.validateAndCompressImage(file);
      final data = await ref.read(dioClientProvider).uploadImage(
        '/food/analyze',
        file: compressed,
        cancelToken: _cancelToken,
        receiveTimeout: const Duration(seconds: 40),
      );
      final result = FoodAnalysisResult.fromJson(data);
      final isPro = ref.read(userProvider)?.isProActive ?? false;
      final rawQuota = data['quota'];
      if (rawQuota is Map<String, dynamic>) {
        await ref
            .read(aiQuotaProvider.notifier)
            .applyQuota(AiQuotaStatus.fromJson(rawQuota, isPro));
      } else {
        await ref.read(aiQuotaProvider.notifier).incrementUsedOptimistic();
        unawaited(ref.read(aiQuotaProvider.notifier).silentRefresh());
      }
      state = state.copyWith(
        stage: FoodScanStage.result,
        capturedFile: compressed,
        result: result,
        clearError: true,
      );
    } catch (e) {
      if (e is AppException && e.code == 'CANCELLED') {
        state = state.copyWith(stage: FoodScanStage.preview);
        return;
      }
      if (e is AppException && e.code == 'USER_AI_QUOTA_EXCEEDED') {
        await ref.read(aiQuotaProvider.notifier).markExhausted();
      }
      state = state.copyWith(
        stage: FoodScanStage.error,
        errorMessage: e is AppException
            ? e.message
            : 'Unable to analyze food photograph.',
      );
    }
  }

  void cancelAnalysis() {
    _cancelToken?.cancel();
    state = state.copyWith(stage: FoodScanStage.preview, clearError: true);
  }

  void updateItem(int index, FoodAnalysisItem updatedItem) {
    final currentResult = state.result;
    if (currentResult == null) return;
    final items = [...currentResult.foodItems];
    if (index < 0 || index >= items.length) return;
    items[index] = updatedItem;
    state = state.copyWith(result: currentResult.copyWithItems(items));
  }

  void removeItem(int index) {
    final currentResult = state.result;
    if (currentResult == null) return;
    final items = [...currentResult.foodItems];
    if (index < 0 || index >= items.length || items.length <= 1) return;
    items.removeAt(index);
    state = state.copyWith(result: currentResult.copyWithItems(items));
  }

  void reset() {
    _cancelToken?.cancel();
    state = const FoodScanState();
  }
}

final foodScanProvider =
    NotifierProvider<FoodScanNotifier, FoodScanState>(FoodScanNotifier.new);
