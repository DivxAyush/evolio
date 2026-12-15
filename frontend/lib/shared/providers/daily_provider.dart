import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/notifications/local_notification_service.dart';
import '../models/daily_model.dart';
import '../models/task_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'plans_provider.dart';

class TodayTasksNotifier extends AsyncNotifier<DailyViewModel> {
  final Set<String> _inFlightTaskIds = {};

  @override
  Future<DailyViewModel> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) {
      return const DailyViewModel(
        localDate: '',
        isToday: true,
        weeklyStrip: [],
        progress: DailyProgress.empty,
        tasks: [],
        availablePlans: [],
      );
    }

    final selectedPlanId = ref.watch(selectedPlanIdProvider);
    final prefs = ref.read(localPreferencesServiceProvider);

    try {
      final data = await ref.read(dioClientProvider).get(
        '/daily/today',
        queryParameters: {
          if (selectedPlanId != null) 'planId': selectedPlanId,
        },
      );
      if (auth.user != null) {
        await prefs.cacheDailySnapshot(auth.user!.id, data);
      }
      final view = DailyViewModel.fromJson(data);
      await _reconcileLocalReminders(view);
      return view;
    } catch (e) {
      if (auth.user != null) {
        final cached = prefs.getCachedDailySnapshot(auth.user!.id);
        if (cached != null) {
          return DailyViewModel.fromJson(cached, isStaleCache: true);
        }
      }
      rethrow;
    }
  }

  Future<void> selectPlan(String planId) async {
    await ref.read(localPreferencesServiceProvider).setSelectedPlanId(planId);
    ref.read(selectedPlanIdProvider.notifier).state = planId;
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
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

    state = AsyncValue.data(
      current.copyWith(tasks: updatedTasks, progress: optimisticProgress),
    );

    try {
      await ref.read(dioClientProvider).put(
        '/daily/${current.localDate}/tasks/$taskId/completion',
        data: {'isCompleted': isCompleted},
      );

      final notificationService = ref.read(localNotificationServiceProvider);
      final targetTask = updatedTasks.firstWhere((t) => t.taskId == taskId);
      if (isCompleted) {
        await notificationService.cancelTaskOccurrence(
          taskId: taskId,
          localDate: current.localDate,
        );
      } else if (targetTask.reminderEnabled &&
          targetTask.reminderTime != null &&
          current.plan != null) {
        final prefs = ref.read(preferencesProvider);
        if (prefs.notificationsEnabled && prefs.taskRemindersEnabled) {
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
      }
    } catch (e) {
      // Rollback optimistic update on backend rejection
      state = AsyncValue.data(previousState);
      rethrow;
    } finally {
      _inFlightTaskIds.remove(taskId);
    }
  }

  Future<void> _reconcileLocalReminders(DailyViewModel view) async {
    final prefs = ref.read(preferencesProvider);
    final plan = view.plan;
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
        );
  }
}

final todayTasksProvider =
    AsyncNotifierProvider<TodayTasksNotifier, DailyViewModel>(
        TodayTasksNotifier.new);

// Derived providers required by specification
final totalTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.totalTasks ?? 0;
});

final completedTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.completedTasks ?? 0;
});

final remainingTasksCountProvider = Provider<int>((ref) {
  return ref.watch(todayTasksProvider).valueOrNull?.progress.remainingTasks ?? 0;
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
