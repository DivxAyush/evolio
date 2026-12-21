import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

/// Pro-unlocked icons that display an unseen red indicator dot until clicked.
enum ProFeatureDot {
  aiFoodScan('ai_food_scan'),
  nutritionDashboard('nutrition_dashboard'),
  smartAthletics('smart_athletics'),
  photoFlex('photo_flex'),
  evolioPro('evolio_pro');

  const ProFeatureDot(this.storageKey);
  final String storageKey;
}

String proActivationKeyForUser(UserModel user) {
  return user.proExpiresAt?.toUtc().toIso8601String() ?? 'unlimited';
}

class ProUnlockState {
  const ProUnlockState({
    required this.isProActive,
    required this.pendingWelcome,
    required this.activationKey,
    required this.unseenDots,
  });

  const ProUnlockState.inactive()
      : isProActive = false,
        pendingWelcome = false,
        activationKey = null,
        unseenDots = const <ProFeatureDot>{};

  final bool isProActive;
  final bool pendingWelcome;
  final String? activationKey;
  final Set<ProFeatureDot> unseenDots;

  bool hasDot(ProFeatureDot dot) => isProActive && unseenDots.contains(dot);

  ProUnlockState copyWith({
    bool? isProActive,
    bool? pendingWelcome,
    String? activationKey,
    Set<ProFeatureDot>? unseenDots,
  }) {
    return ProUnlockState(
      isProActive: isProActive ?? this.isProActive,
      pendingWelcome: pendingWelcome ?? this.pendingWelcome,
      activationKey: activationKey ?? this.activationKey,
      unseenDots: unseenDots ?? this.unseenDots,
    );
  }
}

class ProUnlockNotifier extends Notifier<ProUnlockState> {
  @override
  ProUnlockState build() {
    final auth = ref.watch(authProvider);
    final prefs = ref.watch(localPreferencesServiceProvider);
    final user = auth.user;

    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      return const ProUnlockState.inactive();
    }

    if (!user.isProActive) {
      if (prefs.getProCelebratedKey(user.id) != null ||
          prefs.getProActivationKey(user.id) != null ||
          prefs.getProSeenFeatures(user.id).isNotEmpty) {
        unawaited(prefs.clearProUnlockTracking(user.id));
      }
      return const ProUnlockState.inactive();
    }

    final currentKey = proActivationKeyForUser(user);
    final storedActivationKey = prefs.getProActivationKey(user.id);
    final isNewCycle = storedActivationKey != currentKey;

    if (isNewCycle) {
      unawaited(prefs.setProActivationKey(user.id, currentKey));
      unawaited(prefs.setProSeenFeatures(user.id, <String>{}));
    }

    final seenKeys =
        isNewCycle ? <String>{} : prefs.getProSeenFeatures(user.id);
    final unseen = ProFeatureDot.values
        .where((dot) => !seenKeys.contains(dot.storageKey))
        .toSet();
    final pendingWelcome = prefs.getProCelebratedKey(user.id) != currentKey;

    return ProUnlockState(
      isProActive: true,
      pendingWelcome: pendingWelcome,
      activationKey: currentKey,
      unseenDots: unseen,
    );
  }

  Future<void> acknowledgeWelcome() async {
    final user = ref.read(userProvider);
    final currentKey = state.activationKey;
    if (user == null || currentKey == null) return;

    state = state.copyWith(pendingWelcome: false);
    final prefs = ref.read(localPreferencesServiceProvider);
    await prefs.setProActivationKey(user.id, currentKey);
    await prefs.setProCelebratedKey(user.id, currentKey);
  }

  Future<void> markFeatureSeen(ProFeatureDot dot) async {
    if (!state.isProActive || !state.unseenDots.contains(dot)) return;
    final user = ref.read(userProvider);
    if (user == null) return;

    final nextUnseen = {...state.unseenDots}..remove(dot);
    state = state.copyWith(unseenDots: nextUnseen);

    final prefs = ref.read(localPreferencesServiceProvider);
    final seenKeys = ProFeatureDot.values
        .where((d) => !nextUnseen.contains(d))
        .map((d) => d.storageKey)
        .toSet();
    await prefs.setProSeenFeatures(user.id, seenKeys);
  }
}

final proUnlockProvider =
    NotifierProvider<ProUnlockNotifier, ProUnlockState>(ProUnlockNotifier.new);
