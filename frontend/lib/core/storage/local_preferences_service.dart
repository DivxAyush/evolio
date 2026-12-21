import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalPreferencesService {
  LocalPreferencesService(this._prefs);

  final SharedPreferences _prefs;

  static const _themeKey = 'evolio_theme_mode';
  static const _onboardingKey = 'evolio_onboarding_completed';
  static const _selectedPlanIdKey = 'evolio_selected_plan_id';
  static const _cachedDailyPrefix = 'evolio_cached_daily_';
  static const _appTourPrefix = 'evolio_app_tour_seen_';
  static const _appTourPendingPrefix = 'evolio_app_tour_pending_';

  ThemeMode getThemeMode() {
    final value = _prefs.getString(_themeKey);
    return switch (value) {
      'LIGHT' => ThemeMode.light,
      'DARK' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  String getThemePreferenceCode() {
    return _prefs.getString(_themeKey) ?? 'SYSTEM';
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

  Future<void> clearUserScopedData(String? userId) async {
    await _prefs.remove(_selectedPlanIdKey);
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
