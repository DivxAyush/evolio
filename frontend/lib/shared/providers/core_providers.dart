import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/dio_client.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/launch_navigation_service.dart';
import '../../core/storage/local_preferences_service.dart';
import '../../core/storage/secure_storage_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden at startup');
});

final localPreferencesServiceProvider = Provider<LocalPreferencesService>((ref) {
  return LocalPreferencesService(ref.watch(sharedPreferencesProvider));
});

final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final localNotificationServiceProvider = Provider<LocalNotificationService>((ref) {
  return LocalNotificationService();
});

final launchNavigationServiceProvider = Provider<LaunchNavigationService>((ref) {
  return LaunchNavigationService();
});

final sessionInvalidatedSignalProvider = StateProvider<int>((ref) => 0);

final appTourTriggerProvider = StateProvider<int>((ref) => 0);

final isAppTourVisibleProvider = StateProvider<bool>((ref) => false);

enum TasksCategoryFilter { all, food, habit }

final tasksFilterProvider =
    StateProvider<TasksCategoryFilter>((ref) => TasksCategoryFilter.all);

final dioClientProvider = Provider<DioClient>((ref) {
  final storage = ref.watch(secureStorageServiceProvider);
  return DioClient(
    secureStorage: storage,
    onSessionInvalidated: () {
      ref.read(sessionInvalidatedSignalProvider.notifier).state++;
    },
    onNetworkOffline: () {
      ref.read(connectivityProvider.notifier).markOfflineFromRequest();
    },
    onNetworkOnline: () {
      ref.read(connectivityProvider.notifier).markOnlineFromRequest();
    },
  );
});

class ThemeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    return ref.watch(localPreferencesServiceProvider).getThemeMode();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(localPreferencesServiceProvider).setThemeMode(mode);
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, ThemeMode>(ThemeNotifier.new);
