import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/services/native_platform_service.dart';
import '../models/user_model.dart';
import 'core_providers.dart';

enum AuthStatus { initial, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.onboardingCompleted = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final UserModel? user;
  final bool onboardingCompleted;
  final bool isSubmitting;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    bool? onboardingCompleted,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    ref.listen<int>(sessionInvalidatedSignalProvider, (prev, next) {
      if (next != prev && state.status == AuthStatus.authenticated) {
        _handleForcedLogout();
      }
    });

    final onboardingCompleted =
        ref.read(localPreferencesServiceProvider).isOnboardingCompleted();
    return AuthState(onboardingCompleted: onboardingCompleted);
  }

  Future<void> bootstrap() async {
    final storage = ref.read(secureStorageServiceProvider);
    final prefs = ref.read(localPreferencesServiceProvider);
    final onboardingCompleted = prefs.isOnboardingCompleted();

    final accessToken = await storage.getAccessToken();
    final refreshToken = await storage.getRefreshToken();
    if (accessToken == null || refreshToken == null) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: onboardingCompleted,
        clearUser: true,
      );
      return;
    }

    try {
      final data = await ref.read(dioClientProvider).get('/users/me');
      final userJson = data['user'] as Map<String, dynamic>;
      final user = UserModel.fromJson(userJson);
      _syncThemeFromUser(user);
      _syncPlatformStateForUser(user);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        onboardingCompleted: onboardingCompleted,
      );
    } on UnauthorizedAppException {
      await storage.clearSession();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: onboardingCompleted,
        clearUser: true,
      );
    } catch (_) {
      // Allow user into app with minimal offline awareness if refresh token exists,
      // or stay unauthenticated if no cached profile.
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: onboardingCompleted,
        clearUser: true,
      );
    }
  }

  Future<void> completeOnboarding() async {
    await ref.read(localPreferencesServiceProvider).setOnboardingCompleted(true);
    state = state.copyWith(onboardingCompleted: true);
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final data = await ref.read(dioClientProvider).post(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      await _persistAuthResponse(data, isNewUser: false);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e is AppException ? e.message : 'Unable to sign in.',
      );
      rethrow;
    }
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    String? timezone,
    double? heightCm,
    double? weightKg,
    String? fitnessGoal,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final data = await ref.read(dioClientProvider).post(
        '/auth/register',
        data: {
          'fullName': fullName.trim(),
          'email': email.trim(),
          'password': password,
          'confirmPassword': confirmPassword,
          if (timezone != null) 'timezone': timezone,
          if (heightCm != null) 'heightCm': heightCm,
          if (weightKg != null) 'weightKg': weightKg,
          if (fitnessGoal != null) 'fitnessGoal': fitnessGoal,
        },
      );
      await _persistAuthResponse(data, isNewUser: true);
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e is AppException ? e.message : 'Unable to create account.',
      );
      rethrow;
    }
  }

  Future<void> _persistAuthResponse(
    Map<String, dynamic> data, {
    bool isNewUser = false,
  }) async {
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    final tokens = data['tokens'] as Map<String, dynamic>;
    await ref.read(secureStorageServiceProvider).saveSession(
          accessToken: tokens['accessToken'] as String,
          refreshToken: tokens['refreshToken'] as String,
          userId: user.id,
        );
    final prefs = ref.read(localPreferencesServiceProvider);
    if (isNewUser && !prefs.isAppTourCompleted(user.id)) {
      await prefs.setAppTourPending(user.id, true);
    } else if (!isNewUser) {
      await prefs.setAppTourPending(user.id, false);
    }
    _syncThemeFromUser(user);
    _syncPlatformStateForUser(user);
    state = state.copyWith(
      status: AuthStatus.authenticated,
      user: user,
      isSubmitting: false,
      clearError: true,
    );
  }

  void _syncPlatformStateForUser(UserModel user) {
    if (user.isAdmin) {
      unawaited(HomeWidgetService.clear());
      unawaited(NativePlatformService.syncProLauncherIcon(false));
    } else {
      unawaited(NativePlatformService.syncProLauncherIcon(user.isProActive));
    }
  }

  void _syncThemeFromUser(UserModel user) {
    final code = user.preferences.themePreference;
    final mode = switch (code) {
      'LIGHT' => ThemeMode.light,
      'DARK' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    ref.read(themeProvider.notifier).setThemeMode(mode);
  }

  void updateLocalUser(UserModel user) {
    state = state.copyWith(user: user);
  }

  Future<void> refreshProfile() async {
    final data = await ref.read(dioClientProvider).get('/users/me');
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    _syncPlatformStateForUser(user);
    state = state.copyWith(user: user);
  }

  /// Background/live profile sync that quietly updates user state (including
  /// Pro activation and launcher icon) without interrupting UI if offline.
  Future<bool> silentRefreshProfile() async {
    if (state.status != AuthStatus.authenticated ||
        state.user == null ||
        state.user!.isAdmin) {
      return false;
    }
    try {
      final prevUser = state.user!;
      final data = await ref.read(dioClientProvider).get('/users/me');
      final nextUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      if (state.status != AuthStatus.authenticated) return false;
      final changed = nextUser.isPro != prevUser.isPro ||
          nextUser.proExpiresAt != prevUser.proExpiresAt ||
          nextUser.fullName != prevUser.fullName ||
          nextUser.role != prevUser.role;
      if (!changed) return false;
      _syncPlatformStateForUser(nextUser);
      state = state.copyWith(user: nextUser);
      return nextUser.isProActive && !prevUser.isProActive;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? timezone,
    String? profileMediaId,
    bool clearProfileMedia = false,
    double? heightCm,
    double? weightKg,
    int? age,
    String? gender,
    String? fitnessGoal,
    int? customCalorieTarget,
    int? customProteinTarget,
    bool clearCustomTargets = false,
  }) async {
    final body = <String, dynamic>{};
    if (fullName != null) body['fullName'] = fullName.trim();
    if (timezone != null) body['timezone'] = timezone;
    if (heightCm != null) body['heightCm'] = heightCm;
    if (weightKg != null) body['weightKg'] = weightKg;
    if (age != null) body['age'] = age;
    if (gender != null) body['gender'] = gender;
    if (fitnessGoal != null) body['fitnessGoal'] = fitnessGoal;
    if (clearCustomTargets) {
      body['customCalorieTarget'] = null;
      body['customProteinTarget'] = null;
    } else {
      if (customCalorieTarget != null) {
        body['customCalorieTarget'] = customCalorieTarget;
      }
      if (customProteinTarget != null) {
        body['customProteinTarget'] = customProteinTarget;
      }
    }
    if (clearProfileMedia) {
      body['profileMediaId'] = null;
    } else if (profileMediaId != null) {
      body['profileMediaId'] = profileMediaId;
    }
    final data = await ref.read(dioClientProvider).patch('/users/me', data: body);
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    state = state.copyWith(user: user);
  }

  Future<void> updatePreferences(Map<String, dynamic> patch) async {
    final data = await ref.read(dioClientProvider).patch(
      '/users/me/preferences',
      data: patch,
    );
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    state = state.copyWith(user: user);
  }

  Future<void> changePassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    await ref.read(dioClientProvider).patch(
      '/users/me/password',
      data: {
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
    );
    await logout(callApi: false);
  }

  Future<void> deleteAccount({required String password}) async {
    await ref.read(dioClientProvider).delete(
      '/users/me',
      data: {'password': password},
    );
    await _cleanupOnSignOut();
  }

  Future<void> logout({bool callApi = true}) async {
    if (callApi) {
      try {
        final refreshToken =
            await ref.read(secureStorageServiceProvider).getRefreshToken();
        await ref.read(dioClientProvider).post(
          '/auth/logout',
          data: {if (refreshToken != null) 'refreshToken': refreshToken},
        );
      } catch (_) {}
    }
    await _cleanupOnSignOut();
  }

  Future<void> _handleForcedLogout() async {
    await _cleanupOnSignOut();
  }

  Future<void> _cleanupOnSignOut() async {
    final userId = state.user?.id;
    await ref.read(localNotificationServiceProvider).cancelAll();
    unawaited(HomeWidgetService.clear());
    unawaited(NativePlatformService.syncProLauncherIcon(false));
    await ref.read(secureStorageServiceProvider).clearSession();
    await ref.read(localPreferencesServiceProvider).clearUserScopedData(userId);
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      isSubmitting: false,
      clearError: true,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

final userProvider = Provider<UserModel?>((ref) {
  return ref.watch(authProvider).user;
});

final preferencesProvider = Provider<UserPreferences>((ref) {
  return ref.watch(userProvider)?.preferences ?? const UserPreferences();
});

final notificationProvider = Provider<LocalNotificationService>((ref) {
  return ref.watch(localNotificationServiceProvider);
});
