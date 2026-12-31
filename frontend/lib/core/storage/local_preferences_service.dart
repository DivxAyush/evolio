import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalPreferencesService {
  LocalPreferencesService(this._prefs);

  final SharedPreferences _prefs;

  static const _themeKey = 'evolio_theme_mode';
  static const _onboardingKey = 'evolio_onboarding_completed';
  static const _selectedPlanIdKey = 'evolio_selected_plan_id';
  static const _cachedUserKey = 'evolio_cached_user_profile';
  static const _cachedDailyPrefix = 'evolio_cached_daily_';
  static const _appTourPrefix = 'evolio_app_tour_seen_';
  static const _appTourPendingPrefix = 'evolio_app_tour_pending_';
  static const _proCelebratedKeyPrefix = 'evolio_pro_celebrated_key_';
  static const _proActivationKeyPrefix = 'evolio_pro_activation_key_';
  static const _proSeenFeaturesPrefix = 'evolio_pro_seen_features_';
  static const _permPromptDismissedPrefix = 'evolio_perm_prompt_dismissed_';
  static const _proExpiryPopupPrefix = 'evolio_pro_expiry_popup_';
  static const _proExpiryNotifPrefix = 'evolio_pro_expiry_notif_';

  bool hasExplicitThemePreference() => _prefs.containsKey(_themeKey);

  ThemeMode getThemeMode() {
    final value = _prefs.getString(_themeKey);
    return switch (value) {
      'LIGHT' => ThemeMode.light,
      'SYSTEM' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  String getThemePreferenceCode() {
    return _prefs.getString(_themeKey) ?? 'DARK';
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final code = switch (mode) {
      ThemeMode.light => 'LIGHT',
      ThemeMode.dark => 'DARK',
      ThemeMode.system => 'SYSTEM',
    };
    await _prefs.setString(_themeKey, code);
  }

  bool isOnboardingCompleted() => _prefs.getBool(_onboardingKey) ?? false;

  Future<void> setOnboardingCompleted(bool completed) async {
    await _prefs.setBool(_onboardingKey, completed);
  }

  bool isAppTourCompleted(String userId) =>
      _prefs.getBool('$_appTourPrefix$userId') ?? false;

  Future<void> setAppTourCompleted(String userId, bool completed) async {
    await _prefs.setBool('$_appTourPrefix$userId', completed);
  }

  bool isAppTourPending(String userId) =>
      _prefs.getBool('$_appTourPendingPrefix$userId') ?? false;

  Future<void> setAppTourPending(String userId, bool pending) async {
    await _prefs.setBool('$_appTourPendingPrefix$userId', pending);
  }

  bool shouldAutoStartAppTour(String userId) =>
      isAppTourPending(userId) && !isAppTourCompleted(userId);

  bool isPermissionPromptDismissed(String key) =>
      _prefs.getBool('$_permPromptDismissedPrefix$key') ?? false;

  Future<void> setPermissionPromptDismissed(String key, bool dismissed) async {
    await _prefs.setBool('$_permPromptDismissedPrefix$key', dismissed);
  }

  String? getProCelebratedKey(String userId) =>
      _prefs.getString('$_proCelebratedKeyPrefix$userId');

  Future<void> setProCelebratedKey(String userId, String? key) async {
    final fullKey = '$_proCelebratedKeyPrefix$userId';
    if (key == null) {
      await _prefs.remove(fullKey);
    } else {
      await _prefs.setString(fullKey, key);
    }
  }

  String? getProActivationKey(String userId) =>
      _prefs.getString('$_proActivationKeyPrefix$userId');

  Future<void> setProActivationKey(String userId, String? key) async {
    final fullKey = '$_proActivationKeyPrefix$userId';
    if (key == null) {
      await _prefs.remove(fullKey);
    } else {
      await _prefs.setString(fullKey, key);
    }
  }

  Set<String> getProSeenFeatures(String userId) {
    final list = _prefs.getStringList('$_proSeenFeaturesPrefix$userId');
    return list != null ? list.toSet() : <String>{};
  }

  Future<void> setProSeenFeatures(String userId, Set<String> features) async {
    await _prefs.setStringList(
      '$_proSeenFeaturesPrefix$userId',
      features.toList(),
    );
  }

  Future<void> clearProUnlockTracking(String userId) async {
    await _prefs.remove('$_proCelebratedKeyPrefix$userId');
    await _prefs.remove('$_proActivationKeyPrefix$userId');
    await _prefs.remove('$_proSeenFeaturesPrefix$userId');
  }

  String? getSelectedPlanId() => _prefs.getString(_selectedPlanIdKey);

  Future<void> setSelectedPlanId(String? planId) async {
    if (planId == null) {
      await _prefs.remove(_selectedPlanIdKey);
    } else {
      await _prefs.setString(_selectedPlanIdKey, planId);
    }
  }

  Future<void> cacheDailySnapshot(String userId, Map<String, dynamic> json) async {
    await _prefs.setString('$_cachedDailyPrefix$userId', jsonEncode(json));
  }

  Map<String, dynamic>? getCachedDailySnapshot(String userId) {
    final raw = _prefs.getString('$_cachedDailyPrefix$userId');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheScopedJson(
    String userId,
    String name,
    Map<String, dynamic> json,
  ) async {
    await _prefs.setString('evolio_cache_${userId}_$name', jsonEncode(json));
  }

  Map<String, dynamic>? getCachedScopedJson(String userId, String name) {
    final raw = _prefs.getString('evolio_cache_${userId}_$name');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheScopedList(
    String userId,
    String name,
    List<dynamic> list,
  ) async {
    await _prefs.setString('evolio_cache_${userId}_$name', jsonEncode(list));
  }

  List<dynamic>? getCachedScopedList(String userId, String name) {
    final raw = _prefs.getString('evolio_cache_${userId}_$name');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as List<dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheUserProfile(Map<String, dynamic> userJson) async {
    await _prefs.setString(_cachedUserKey, jsonEncode(userJson));
  }

  bool hasSeenProExpiryPopupToday(
    String userId,
    String todayIso,
    String expiryKey,
  ) {
    return _prefs.getString('$_proExpiryPopupPrefix$userId') ==
        '$todayIso|$expiryKey';
  }

  Future<void> markProExpiryPopupSeenToday(
    String userId,
    String todayIso,
    String expiryKey,
  ) async {
    await _prefs.setString(
      '$_proExpiryPopupPrefix$userId',
      '$todayIso|$expiryKey',
    );
  }

  bool hasTriggeredProExpiryNotifToday(
    String userId,
    String todayIso,
    String expiryKey,
  ) {
    return _prefs.getString('$_proExpiryNotifPrefix$userId') ==
        '$todayIso|$expiryKey';
  }

  Future<void> markProExpiryNotifTriggeredToday(
    String userId,
    String todayIso,
    String expiryKey,
  ) async {
    await _prefs.setString(
      '$_proExpiryNotifPrefix$userId',
      '$todayIso|$expiryKey',
    );
  }

  Map<String, dynamic>? getCachedUserProfile() {
    final raw = _prefs.getString(_cachedUserKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPlanScopedCaches(String? userId) async {
    await _prefs.remove(_selectedPlanIdKey);
    if (userId != null) {
      await _prefs.remove('$_cachedDailyPrefix$userId');
      await _prefs.remove('evolio_cache_${userId}_all_tasks');
      final planCacheKeys = _prefs
          .getKeys()
          .where((k) => k.startsWith('evolio_cache_${userId}_plans_'))
          .toList();
      for (final k in planCacheKeys) {
        await _prefs.remove(k);
      }
    }
  }

  Future<void> clearUserScopedData(String? userId) async {
    await _prefs.remove(_selectedPlanIdKey);
    await _prefs.remove(_cachedUserKey);
    if (userId != null) {
      await _prefs.remove('$_cachedDailyPrefix$userId');
      final prefix = 'evolio_cache_${userId}_';
      final keys = _prefs.getKeys().where((k) => k.startsWith(prefix)).toList();
      for (final k in keys) {
        await _prefs.remove(k);
      }
    }
  }
}
