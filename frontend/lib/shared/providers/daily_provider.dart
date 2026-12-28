import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/utils/date_utils.dart';
import '../models/daily_model.dart';
import '../models/task_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'nutrition_provider.dart';

final dailySyncingProvider = StateProvider<bool>((ref) => false);

class TodayTasksNotifier extends AsyncNotifier<DailyViewModel> {
  final Set<String> _inFlightTaskIds = {};
  String? _lastSyncedSignature;

  @override
  Future<DailyViewModel> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isAdmin == true) {
      return const DailyViewModel(
        localDate: '',
        isToday: true,
        weeklyStrip: [],
        progress: DailyProgress.empty,
        tasks: [],
        availablePlans: [],
      );
    }

    final prefs = ref.read(localPreferencesServiceProvider);
    if (auth.user != null) {
      final cached = prefs.getCachedDailySnapshot(auth.user!.id);
      if (cached != null) {
        final cachedView = DailyViewModel.fromJson(cached);
        final todayIso = EvolioDateUtils.toIsoDate(DateTime.now());
        if (cachedView.localDate == todayIso) {
          _syncSideEffectsIfChanged(cachedView);
          unawaited(silentRefresh());
          return cachedView;
        }
      }
    }

    return _fetchAndPersist(auth.user?.id);
  }

  String _sideEffectSignature(DailyViewModel view) {
    final prefs = ref.read(preferencesProvider);
    final taskSig = view.tasks
        .map(
          (t) =>
              '${t.taskId}:${t.isCompleted}:${t.reminderEnabled}:${t.reminderTime ?? ''}:${t.name}',
        )
        .join('|');
    return '${view.localDate}#${view.plan?.startDate ?? ''}#${view.plan?.endDate ?? ''}#${prefs.notificationsEnabled}#${prefs.taskRemindersEnabled}#${prefs.dailyReminderEnabled}#${prefs.dailyReminderTime}#${prefs.notificationPrivacy}#$taskSig';
  }

  Future<void> _syncSideEffectsIfChanged(DailyViewModel view) async {
    final sig = _sideEffectSignature(view);
    if (sig == _lastSyncedSignature) return;
    _lastSyncedSignature = sig;
    unawaited(HomeWidgetService.syncDailyTasks(view));
    await _reconcileLocalReminders(view);
  }

  Future<DailyViewModel> _fetchAndPersist(String? userId) async {
    final prefs = ref.read(localPreferencesServiceProvider);
    try {
      final data = await ref.read(dioClientProvider).get('/daily/today');
      if (userId != null) {
        await prefs.cacheDailySnapshot(userId, data);
      }
      final view = DailyViewModel.fromJson(data);
      await _syncSideEffectsIfChanged(view);
      return view;
    } catch (e) {
      if ((e is NetworkOfflineException || e is TimeoutAppException) &&
          userId != null) {
        final cached = prefs.getCachedDailySnapshot(userId);
        if (cached != null) {
          final cachedView = DailyViewModel.fromJson(cached, isStaleCache: true);
          await _syncSideEffectsIfChanged(cachedView);
          return cachedView;
        }
      }
      rethrow;
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin == true) {
      return;
    }
    Future<void>.microtask(() {
      ref.read(dailySyncingProvider.notifier).state = true;
    });
    try {
      final fresh = await _fetchAndPersist(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {
    } finally {
      Future<void>.microtask(() {
        ref.read(dailySyncingProvider.notifier).state = false;
      });
    }
  }

  Future<void> refresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    if (!state.hasValue) {
      ref.invalidateSelf();
      await future;
      return;
    }
    try {
      final fresh = await _fetchAndPersist(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  /// Re-schedules device notifications and syncs the home widget directly from
  /// the in-memory daily snapshot without triggering a redundant HTTP fetch.
  Future<void> resyncRemindersAndWidget() async {
    final current = state.valueOrNull;
    if (current == null || current.localDate.isEmpty) return;
    await _reconcileLocalReminders(current);
    await HomeWidgetService.syncDailyTasks(current);
  }

  Future<void> markMissedAlertsRead() async {
    final current = state.valueOrNull;
    if (current == null || !current.missedAlerts.hasUnread) return;
    final upToDate = current.missedAlerts.latestMissedDate;

    state = AsyncValue.data(
      current.copyWith(missedAlerts: MissedAlertsSummary.empty),
    );

    try {
      await ref.read(dioClientProvider).post(
        '/daily/missed-alerts/read',
        data: {if (upToDate != null) 'upToDate': upToDate},
      );
      final userId = ref.read(userProvider)?.id;
      if (userId != null) {
        final prefs = ref.read(localPreferencesServiceProvider);
        final cached = prefs.getCachedDailySnapshot(userId);
        if (cached != null) {
          cached['missedAlerts'] = {
            'unreadCount': 0,
            'totalMissedTasks': 0,
            'latestMissedDate': null,
            'days': [],
          };
          await prefs.cacheDailySnapshot(userId, cached);
        }
      }
    } catch (_) {
      // Keep UI clear during session; backend will reconcile if offline.
    }
  }

  Future<void> setTaskCompletion({
    required String taskId,
    required bool isCompleted,
  }) async {
    final current = state.valueOrNull;
    if (current == null || current.localDate.isEmpty) return;
    if (_inFlightTaskIds.contains(taskId)) return;

    _inFlightTaskIds.add(taskId);
    HapticFeedback.selectionClick();

    final previousState = current;
    final updatedTasks = current.tasks
        .map((t) => t.taskId == taskId ? t.copyWith(isCompleted: isCompleted) : t)
        .toList();

    final completedCount = updatedTasks.where((t) => t.isCompleted).length;
    final totalCount = updatedTasks.length;
    final foodTasks =
        updatedTasks.where((t) => t.category == TaskCategory.food).toList();
    final habitTasks = updatedTasks
        .where((t) => t.category == TaskCategory.dailyHabit)
        .toList();

    final optimisticProgress = DailyProgress(
      totalTasks: totalCount,
      completedTasks: completedCount,
      remainingTasks: totalCount - completedCount,
      completionPercentage:
          totalCount > 0 ? ((completedCount / totalCount) * 100).round() : 0,
      foodTotal: foodTasks.length,
      foodCompleted: foodTasks.where((t) => t.isCompleted).length,
      habitTotal: habitTasks.length,
      habitCompleted: habitTasks.where((t) => t.isCompleted).length,
    );

    final targetTask = updatedTasks.where((t) => t.taskId == taskId).firstOrNull;
    if (targetTask == null) {
      _inFlightTaskIds.remove(taskId);
      return;
    }
    var updatedNutrition = current.nutritionSummary;
    if (targetTask.category == TaskCategory.food &&
        targetTask.nutrition != null) {
      final delta = isCompleted ? 1 : -1;
      final calDelta = ((targetTask.nutrition!.calories ?? 0) * delta).round();
      final proDelta = (targetTask.nutrition!.proteinGrams ?? 0) * delta;
      updatedNutrition = QuickNutritionSummary(
        configured: current.nutritionSummary.configured,
        calories: (current.nutritionSummary.calories + calDelta).clamp(0, 99999),
        proteinGrams:
            (current.nutritionSummary.proteinGrams + proDelta).clamp(0, 9999),
        targetCalories: current.nutritionSummary.targetCalories,
        targetProteinGrams: current.nutritionSummary.targetProteinGrams,
        fitnessGoal: current.nutritionSummary.fitnessGoal,
      );
    }

    final optimisticView = current.copyWith(
      tasks: updatedTasks,
      progress: optimisticProgress,
      nutritionSummary: updatedNutrition,
    );
    state = AsyncValue.data(optimisticView);
    unawaited(HomeWidgetService.syncDailyTasks(optimisticView));

    try {
      await ref.read(dioClientProvider).put(
        '/daily/${current.localDate}/tasks/$taskId/completion',
        data: {'isCompleted': isCompleted},
      );

      final notificationService = ref.read(localNotificationServiceProvider);
      final prefs = ref.read(preferencesProvider);

      if (isCompleted) {
        await notificationService.cancelTaskOccurrence(
          taskId: taskId,
          localDate: current.localDate,
        );
      } else if (targetTask.reminderEnabled &&
          targetTask.reminderTime != null &&
          current.plan != null &&
          prefs.notificationsEnabled &&
          prefs.taskRemindersEnabled) {
        await notificationService.scheduleTaskOccurrence(
          taskId: taskId,
          planId: current.plan!.id,
          taskName: targetTask.name,
          localDate: current.localDate,
          hhmm: targetTask.reminderTime!,
          privateMode: prefs.notificationPrivacy,
          playSound: prefs.soundEnabled,
          enableVibration: prefs.vibrationEnabled,
        );
      }

      // Update today's incomplete-task daily reminder immediately
      final remainingNames = updatedTasks
          .where((t) => !t.isCompleted)
          .map((t) => t.name)
          .toList();
      await notificationService.updateTodayDailyReminder(
        notificationsEnabled: prefs.notificationsEnabled,
        dailyReminderEnabled: prefs.dailyReminderEnabled,
        dailyReminderTime: prefs.dailyReminderTime,
        privateMode: prefs.notificationPrivacy,
        playSound: prefs.soundEnabled,
        enableVibration: prefs.vibrationEnabled,
        remainingTaskNames: remainingNames,
      );

      if (targetTask.category == TaskCategory.food) {
        unawaited(ref.read(nutritionTodayProvider.notifier).silentRefresh());
        unawaited(ref.read(nutritionCalendarProvider.notifier).silentRefresh());
      }
    } catch (e) {
      state = AsyncValue.data(previousState);
      unawaited(HomeWidgetService.syncDailyTasks(previousState));
      rethrow;
    } finally {
      _inFlightTaskIds.remove(taskId);
    }
  }

  Future<void> _reconcileLocalReminders(DailyViewModel view) async {
    final prefs = ref.read(preferencesProvider);
    final plan = view.plan;
    final remainingNames = view.tasks
        .where((t) => !t.isCompleted)
        .map((t) => t.name)
        .toList();

    if (plan == null) {
      await ref.read(localNotificationServiceProvider).reconcileSchedules(
            notificationsEnabled: prefs.notificationsEnabled,
            taskRemindersEnabled: prefs.taskRemindersEnabled,
            dailyReminderEnabled: prefs.dailyReminderEnabled,
            dailyReminderTime: prefs.dailyReminderTime,
            privateMode: prefs.notificationPrivacy,
            playSound: prefs.soundEnabled,
            enableVibration: prefs.vibrationEnabled,
            tasks: const [],
            remainingTaskNames: remainingNames,
          );
      return;
    }

    final inputs = view.tasks
        .map(
          (t) => ScheduledTaskReminderInput(
            taskId: t.taskId,
            planId: t.planId,
            taskName: t.name,
            effectiveFromDate: plan.startDate,
            effectiveToDate: plan.endDate,
            reminderEnabled: t.reminderEnabled,
            reminderTime: t.reminderTime,
            completedToday: t.isCompleted,
          ),
        )
        .toList();

    await ref.read(localNotificationServiceProvider).reconcileSchedules(
          notificationsEnabled: prefs.notificationsEnabled,
          taskRemindersEnabled: prefs.taskRemindersEnabled,
          dailyReminderEnabled: prefs.dailyReminderEnabled,
          dailyReminderTime: prefs.dailyReminderTime,
          privateMode: prefs.notificationPrivacy,
          playSound: prefs.soundEnabled,
          enableVibration: prefs.vibrationEnabled,
          tasks: inputs,
          remainingTaskNames: remainingNames,
        );
  }
}

final todayTasksProvider =
    AsyncNotifierProvider<TodayTasksNotifier, DailyViewModel>(
        TodayTasksNotifier.new);

final totalTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.totalTasks ?? 0;
});

final completedTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.completedTasks ??
      0;
});

final remainingTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.remainingTasks ??
      0;
});

final dailyCompletionPercentageProvider = Provider<int>((ref) {
  return ref
          .watch(todayTasksProvider)
          .valueOrNull
          ?.progress
          .completionPercentage ??
      0;
});

final foodTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.foodTotal ?? 0;
});

final dailyHabitsCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.habitTotal ?? 0;
});

final currentPlanDayProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.plan?.currentDay ?? 0;
});

final planCompletionPercentageProvider = Provider<int>((ref) {
  final plan = ref.watch(todayTasksProvider).valueOrNull?.plan;
  if (plan == null || plan.durationDays <= 0) return 0;
  return ((plan.currentDay / plan.durationDays) * 100).clamp(0, 100).round();
});
