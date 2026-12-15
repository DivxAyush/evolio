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

  Future<void> clearUserScopedData(String? userId) async {
    await _prefs.remove(_selectedPlanIdKey);
    if (userId != null) {
      await _prefs.remove('$_cachedDailyPrefix$userId');
    }
  }
}
