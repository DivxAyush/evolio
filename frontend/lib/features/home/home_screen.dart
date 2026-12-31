import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../evopace/evopace_logo.dart';
import '../../evopace/evopace_map.dart';
import '../../evopace/evopace_model.dart';
import '../../evopace/evopace_provider.dart';
import '../../shared/models/daily_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/nutrition_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/providers/pro_unlock_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/evolio_permission_prompt.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/pro_upgrade_gate.dart';
import '../../shared/widgets/progress_indicators.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';
import '../../shared/widgets/task_card.dart';
import '../profile/body_profile_sheet.dart';
import '../tasks/task_detail_sheet.dart';
import '../tasks/task_form_sheet.dart';
import '../tasks/task_options_sheet.dart';

enum _HomeCategoryFilter { all, food, habit }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeCategoryFilter _filter = _HomeCategoryFilter.all;
  bool _checkedNotifPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureNotificationPermission();
      ref.read(allTasksProvider);
      if (ref.read(userProvider)?.isProActive == true) {
        ref.read(nutritionTodayProvider);
        ref.read(nutritionCalendarProvider);
      }
      ref.read(runSummaryProvider);
      ref.read(activeRunProvider);
      unawaited(ref.read(runRepositoryProvider).syncPendingRuns());
    });
  }

  Future<void> _ensureNotificationPermission() async {
    if (_checkedNotifPermission) return;
    _checkedNotifPermission = true;
    final prefs = ref.read(preferencesProvider);
    if (!prefs.notificationsEnabled) return;
    final localPrefs = ref.read(localPreferencesServiceProvider);
    final svc = ref.read(localNotificationServiceProvider);
    final enabled = await svc.arePermissionsEnabled();
    if (enabled || !mounted) return;
    if (localPrefs.isPermissionPromptDismissed('notifications_auto')) return;
    final shouldRequest = await EvolioPermissionPrompt.show(
      context,
      kind: EvolioPermissionKind.notifications,
    );
    if (!mounted) return;
    if (!shouldRequest) {
      await localPrefs.setPermissionPromptDismissed('notifications_auto', true);
      return;
    }
    final granted = await svc.requestPermissions();
    if (granted && mounted) {
      ref.invalidate(todayTasksProvider);
    }
  }

  Future<void> _onRefresh() async {
    await ref.read(todayTasksProvider.notifier).refresh();
  }

  Future<void> _toggleTask(DailyTaskItem task) async {
    try {
      await ref.read(todayTasksProvider.notifier).setTaskCompletion(
            taskId: task.taskId,
            isCompleted: !task.isCompleted,
          );
    } on AppException catch (e) {
      if (!mounted) return;
      EvolioToast.error(context, e.message);
    }
  }

  Future<void> _openCreateTask() async {
    await TaskFormSheet.show(context);
  }

  void _openMissedAlerts(MissedAlertsSummary alerts) {
    final daysSnapshot = List<MissedAlertDay>.from(alerts.days);
    ref.read(todayTasksProvider.notifier).markMissedAlertsRead();

    AppBottomSheet.show(
      context: context,
      builder: (_) => AppBottomSheet(
        title: 'Missed Tasks',
        maxHeightFactor: 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tasks you missed on previous days:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            ...daysSnapshot.map(
              (day) => Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.evolioColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.evolioColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.calendar,
                          size: 14,
                          color: context.evolioColors.failure,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          EvolioDateUtils.formatShortDate(day.localDate),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontSize: 14.5,
                                color: context.evolioColors.failure,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...day.missedTasks.map(
                      (task) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              task.category == TaskCategory.food
                                  ? LucideIcons.utensils
                                  : LucideIcons.target,
                              size: 14,
                              color: context.evolioColors.secondaryText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                task.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            if (task.tag.isNotEmpty)
                              Text(
                                task.tag,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final dailyAsync = ref.watch(todayTasksProvider);
    final activeRun = ref.watch(activeRunProvider);
    final localRunSummary = ref.watch(runSummaryProvider).valueOrNull;
    final proUnlock = ref.watch(proUnlockProvider);
    final greeting = EvolioDateUtils.greetingForHour(DateTime.now().hour);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: _onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // 1. Compact Profile Greeting Header
                    Row(
                      children: [
                        AppAvatar(
                          contentPath: user?.profileMediaContentPath,
                          size: 40,
                          onTap: () => AppAvatar.showPreviewDialog(
                            context,
                            contentPath: user?.profileMediaContentPath,
                            userName: user?.fullName,
                            subtitle: user?.email,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                greeting,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                user?.firstName ?? 'Friend',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        Tooltip(
                          message: 'EvoPace',
                          child: InkWell(
                            onTap: () {
                              unawaited(
                                ref
                                    .read(proUnlockProvider.notifier)
                                    .markFeatureSeen(
                                      ProFeatureDot.smartAthletics,
                                    ),
                              );
                              context.push('/run');
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: ProDotBadge(
                              show: proUnlock
                                  .hasDot(ProFeatureDot.smartAthletics),
                              top: 0,
                              right: 0,
                              borderColor: colors.background,
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: activeRun.isActive
                                      ? colors.accent
                                      : colors.surface,
                                  shape: BoxShape.circle,
                                  border: activeRun.isActive
                                      ? null
                                      : Border.all(
                                          color: colors.border,
                                          width: 1,
                                        ),
                                ),
                                alignment: Alignment.center,
                                child: SmartAthleticsLogo(
                                  size: 19,
                                  color: activeRun.isActive
                                      ? colors.accentText
                                      : (colors.isDark
                                          ? EvolioColors.limeGreen
                                          : colors.accent),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppIconButton(
                          icon: LucideIcons.trophy,
                          semanticLabel: 'Consistency calendar',
                          onPressed: () => context.push('/achievements'),
                        ),
                        const SizedBox(width: 8),
                        AppIconButton(
                          icon: LucideIcons.bell,
                          semanticLabel: 'Notification preferences',
                          onPressed: () =>
                              context.push('/profile/notifications'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 2. Main Heading
                    Text(
                      'Make today count.',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.tagline,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),

                    // 3. Body Content (Async)
                    dailyAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const HomeDashboardShimmer(),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Could not load your daily tasks.',
                        onRetry: _onRefresh,
                      ),
                      data: (view) {
                        final isSyncing = ref.watch(dailySyncingProvider);
                        final progress = view.progress;
                        final nutrition = view.nutritionSummary;
                        final foodTasks = view.tasks
                            .where((t) => t.category == TaskCategory.food)
                            .toList();
                        final habitTasks = view.tasks
                            .where((t) => t.category == TaskCategory.dailyHabit)
                            .toList();

                        final calRatio = nutrition.targetCalories > 0
                            ? (nutrition.calories / nutrition.targetCalories)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        final proRatio = nutrition.targetProteinGrams > 0
                            ? (nutrition.proteinGrams /
                                    nutrition.targetProteinGrams)
                                .clamp(0.0, 1.0)
                            : 0.0;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SyncingStrip(visible: isSyncing && !view.isStaleCache),
                            if (view.isStaleCache) const OfflineBanner(),

                            // Swipeable 7-Day Card: Routine Consistency <-> Running Kilometers
                            if (view.weeklyStrip.isNotEmpty) ...[
                              _WeeklyStripPagerCard(
                                days: _mergePendingIntoWeeklyStrip(
                                  view.weeklyStrip,
                                  user?.id,
                                ),
                                onTapTasks: () => context.push('/achievements'),
                                onTapRunning: () => context.push('/run'),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Clickable Unread Missed Tasks Red Banner
                            if (view.missedAlerts.hasUnread) ...[
                              _MissedTasksBanner(
                                alerts: view.missedAlerts,
                                onTap: () =>
                                    _openMissedAlerts(view.missedAlerts),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Dashboard Progress & Nutrition Summary Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: colors.progressCard,
                                borderRadius: BorderRadius.circular(22),
                                border: colors.isDark
                                    ? null
                                    : Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: () => context.push('/achievements'),
                                    behavior: HitTestBehavior.opaque,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "TODAY'S ROUTINE",
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .progressCardText
                                                          .withValues(
                                                              alpha: 0.65),
                                                      letterSpacing: 0.7,
                                                    ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                progress.totalTasks == 0
                                                    ? 'No tasks added yet'
                                                    : '${progress.completedTasks} of ${progress.totalTasks} tasks completed',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      color: colors
                                                          .progressCardText,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Food ${progress.foodCompleted}/${progress.foodTotal} · Habits ${progress.habitCompleted}/${progress.habitTotal}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: colors
                                                          .progressCardText
                                                          .withValues(
                                                              alpha: 0.72),
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        ProgressRing(
                                          percentage:
                                              progress.completionPercentage,
                                          size: 68,
                                          strokeWidth: 7,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Divider(
                                    height: 1,
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.12),
                                  ),
                                  const SizedBox(height: 12),
                                  GestureDetector(
                                    onTap: () {
                                      if (!(user?.isProActive ?? false)) {
                                        context.push('/premium');
                                      } else {
                                        unawaited(
                                          ref
                                              .read(proUnlockProvider.notifier)
                                              .markFeatureSeen(
                                                ProFeatureDot
                                                    .nutritionDashboard,
                                              ),
                                        );
                                        if (!nutrition.configured) {
                                          BodyProfileSheet.show(context);
                                        } else {
                                          context.go('/nutrition');
                                        }
                                      }
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                ProDotBadge(
                                                  show: proUnlock.hasDot(
                                                    ProFeatureDot
                                                        .nutritionDashboard,
                                                  ),
                                                  top: -3,
                                                  right: -4,
                                                  size: 7.5,
                                                  borderColor:
                                                      colors.progressCard,
                                                  child: Icon(
                                                    LucideIcons.flame,
                                                    size: 14,
                                                    color: colors.accent,
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  nutrition.configured
                                                      ? 'Nutrition Intake'
                                                      : 'Set Height, Weight & Goal',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color: colors
                                                            .progressCardText,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ],
                                            ),
                                            Text(
                                              nutrition.configured
                                                  ? '${nutrition.calories}/${nutrition.targetCalories} kcal · ${nutrition.proteinGrams.toStringAsFixed(0)}/${nutrition.targetProteinGrams}g P'
                                                  : 'Tap to calculate targets',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color: colors.accent,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        if (nutrition.configured) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: ProgressBar(
                                                  progress: calRatio,
                                                  height: 5,
                                                  trackColor: colors
                                                      .progressCardText
                                                      .withValues(alpha: 0.14),
                                                  activeColor: colors.accent,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: ProgressBar(
                                                  progress: proRatio,
                                                  height: 5,
                                                  trackColor: colors
                                                      .progressCardText
                                                      .withValues(alpha: 0.14),
                                                  activeColor: colors.isDark
                                                      ? const Color(0xFF4ADE80)
                                                      : colors.success,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // 4b. Stridio Running Summary Card (Shown ONLY when active or run recorded TODAY)
                            Builder(
                              builder: (context) {
                                final effectiveSummary =
                                    (localRunSummary?.hasData ?? false)
                                        ? localRunSummary!
                                        : view.runSummary;
                                final latestDate = effectiveSummary.latestRun?.localDate;
                                final matchesToday =
                                    latestDate == null || latestDate == view.localDate;
                                final hasTodayRun = matchesToday &&
                                    (effectiveSummary.todayRunsCount > 0 ||
                                        effectiveSummary.todayDistanceMeters > 0);
                                if (!activeRun.isActive && !hasTodayRun) {
                                  return const SizedBox.shrink();
                                }
                                return Column(
                                  children: [
                                    _DashboardStridioCard(
                                      activeRun: activeRun,
                                      summary: effectiveSummary,
                                      todayLocalDate: view.localDate,
                                      onOpenRun: () => context.push(
                                        activeRun.isActive
                                            ? '/run/live'
                                            : '/run',
                                      ),
                                      onOpenCalendar: () =>
                                          context.push('/run'),
                                    ),
                                    const SizedBox(height: 18),
                                  ],
                                );
                              },
                            ),

                            // 5. Daily Tasks Header + Add Task
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    "Today's tasks",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${progress.completedTasks}/${progress.totalTasks}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(width: 8),
                                    AppIconButton(
                                      icon: LucideIcons.plus,
                                      semanticLabel: 'Add task',
                                      backgroundColor: colors.accent,
                                      iconColor: colors.accentText,
                                      size: 34,
                                      iconSize: 18,
                                      onPressed: _openCreateTask,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // 6. Category Chips
                            FilterChips<_HomeCategoryFilter>(
                              options: _HomeCategoryFilter.values,
                              selected: _filter,
                              labelBuilder: (f) => switch (f) {
                                _HomeCategoryFilter.all => 'All',
                                _HomeCategoryFilter.food => 'Food',
                                _HomeCategoryFilter.habit => 'Daily Habit',
                              },
                              onSelected: (f) => setState(() => _filter = f),
                            ),
                            const SizedBox(height: 14),

                            // 7. Task List (Grouped or Filtered)
                            if (view.tasks.isEmpty)
                              EmptyState(
                                icon: LucideIcons.target,
                                title: 'No tasks for today yet',
                                description:
                                    'Add Food or Daily Habit tasks directly to start tracking today.',
                                actionLabel: 'Add Task',
                                onAction: _openCreateTask,
                              )
                            else ...[
                              if (_filter == _HomeCategoryFilter.all ||
                                  _filter == _HomeCategoryFilter.food)
                                if (foodTasks.isNotEmpty)
                                  _TaskCategoryGroup(
                                    title: 'Food Tasks',
                                    completedCount: progress.foodCompleted,
                                    totalCount: progress.foodTotal,
                                    showHeader:
                                        _filter == _HomeCategoryFilter.all,
                                    tasks: foodTasks,
                                    onSeeMore: () {
                                      ref
                                          .read(tasksFilterProvider.notifier)
                                          .state = TasksCategoryFilter.food;
                                      context.go('/tasks');
                                    },
                                    onToggleTask: _toggleTask,
                                    onTapTask: (t) =>
                                        TaskDetailSheet.showForDailyTask(
                                      context,
                                      t,
                                    ),
                                    onLongPressTask: (t) =>
                                        TaskOptionsSheet.show(
                                      context,
                                      ref,
                                      taskId: t.taskId,
                                      taskName: t.name,
                                      planId: t.planId,
                                      isCompletedToday: t.isCompleted,
                                    ),
                                  ),
                              if (_filter == _HomeCategoryFilter.all ||
                                  _filter == _HomeCategoryFilter.habit)
                                if (habitTasks.isNotEmpty)
                                  _TaskCategoryGroup(
                                    title: 'Daily Habits',
                                    completedCount: progress.habitCompleted,
                                    totalCount: progress.habitTotal,
                                    showHeader:
                                        _filter == _HomeCategoryFilter.all,
                                    tasks: habitTasks,
                                    onSeeMore: () {
                                      ref
                                          .read(tasksFilterProvider.notifier)
                                          .state = TasksCategoryFilter.habit;
                                      context.go('/tasks');
                                    },
                                    onToggleTask: _toggleTask,
                                    onTapTask: (t) =>
                                        TaskDetailSheet.showForDailyTask(
                                      context,
                                      t,
                                    ),
                                    onLongPressTask: (t) =>
                                        TaskOptionsSheet.show(
                                      context,
                                      ref,
                                      taskId: t.taskId,
                                      taskName: t.name,
                                      planId: t.planId,
                                      isCompletedToday: t.isCompleted,
                                    ),
                                  ),
                              if (_filter == _HomeCategoryFilter.food &&
                                  foodTasks.isEmpty)
                                const EmptyState(
                                  icon: LucideIcons.utensils,
                                  title: 'No food tasks today',
                                  description:
                                      'Create a Food task manually or scan a meal.',
                                ),
                              if (_filter == _HomeCategoryFilter.habit &&
                                  habitTasks.isEmpty)
                                const EmptyState(
                                  icon: LucideIcons.target,
                                  title: 'No daily habits today',
                                  description:
                                      'Add a Daily Habit task to build consistency.',
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<WeeklyStripDay> _mergePendingIntoWeeklyStrip(
    List<WeeklyStripDay> days,
    String? userId,
  ) {
    if (userId == null) return days;
    final pending = ref.read(runRepositoryProvider).getPendingRuns(userId);
    if (pending.isEmpty) return days;
    final extraByDate = <String, int>{};
    for (final r in pending) {
      extraByDate[r.localDate] =
          (extraByDate[r.localDate] ?? 0) + r.distanceMeters.round();
    }
    return days.map((d) {
      final extra = extraByDate[d.localDate] ?? 0;
      if (extra == 0) return d;
      return WeeklyStripDay(
        localDate: d.localDate,
        weekdayShort: d.weekdayShort,
        dayNumber: d.dayNumber,
        status: d.status,
        isToday: d.isToday,
        isFuture: d.isFuture,
        runDistanceMeters: d.runDistanceMeters + extra,
      );
    }).toList();
  }
}

class _MissedTasksBanner extends StatelessWidget {
  const _MissedTasksBanner({
    required this.alerts,
    required this.onTap,
  });

  final MissedAlertsSummary alerts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final dayCount = alerts.unreadCount;
    final taskCount = alerts.totalMissedTasks;
    final title = dayCount == 1 && alerts.days.isNotEmpty
        ? 'You missed $taskCount ${taskCount == 1 ? 'task' : 'tasks'} on ${EvolioDateUtils.formatShortDate(alerts.days.first.localDate)}'
        : 'You missed $taskCount tasks across $dayCount days';

    return Material(
      color: colors.failure.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.failure.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.circleAlert, size: 20, color: colors.failure),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.failure,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap to see date-wise missed tasks',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.failure.withValues(alpha: 0.85),
                          ),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: colors.failure),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyStripPagerCard extends StatefulWidget {
  const _WeeklyStripPagerCard({
    required this.days,
    required this.onTapTasks,
    required this.onTapRunning,
  });

  final List<WeeklyStripDay> days;
  final VoidCallback onTapTasks;
  final VoidCallback onTapRunning;

  @override
  State<_WeeklyStripPagerCard> createState() => _WeeklyStripPagerCardState();
}

class _WeeklyStripPagerCardState extends State<_WeeklyStripPagerCard> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatDayKm(int meters) {
    if (meters <= 0) return '0';
    final km = meters / 1000.0;
    return km >= 10 ? km.toStringAsFixed(0) : km.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final totalMeters = widget.days.fold<int>(
      0,
      (sum, d) => sum + d.runDistanceMeters,
    );
    final totalKm = (totalMeters / 1000.0).toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (_page == 1) ...[
                SmartAthleticsLogo(
                  size: 14,
                  color:
                      colors.isDark ? EvolioColors.limeGreen : colors.accent,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                _page == 0 ? 'THIS WEEK · TASKS' : 'THIS WEEK · $totalKm KM',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.secondaryText,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      fontSize: 10.5,
                    ),
              ),
              const Spacer(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [0, 1].map((idx) {
                  final active = _page == idx;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: active ? 14 : 6,
                    height: 6,
                    margin: const EdgeInsets.only(left: 4),
                    decoration: BoxDecoration(
                      color: active ? colors.accent : colors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            height: _page == 0 ? 56 : 68,
            child: PageView(
              controller: _controller,
              onPageChanged: (idx) => setState(() => _page = idx),
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTapTasks,
                  child: _WeeklyDateStrip(days: widget.days),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTapRunning,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: widget.days.map((day) {
                      final hasRun = day.runDistanceMeters > 0;
                      Color circleBg = Colors.transparent;
                      Color numColor = day.isFuture
                          ? colors.mutedText
                          : colors.secondaryText;
                      Border? border;

                      if (hasRun) {
                        circleBg = colors.accent;
                        numColor = colors.accentText;
                      } else if (day.isToday) {
                        circleBg = colors.elevatedSurface;
                        numColor = colors.primaryText;
                        border = Border.all(
                          color: colors.isDark
                              ? colors.accent
                              : colors.primaryText,
                          width: 1.5,
                        );
                      }

                      return Column(
                        children: [
                          Text(
                            day.weekdayShort,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.secondaryText),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: circleBg,
                              shape: BoxShape.circle,
                              border: border,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${day.dayNumber}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: numColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            hasRun
                                ? '${_formatDayKm(day.runDistanceMeters)}km'
                                : (day.isFuture ? '' : '0km'),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: 10,
                                  fontWeight: hasRun
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: hasRun
                                      ? (colors.isDark
                                          ? colors.accent
                                          : colors.primaryText)
                                      : colors.mutedText,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyDateStrip extends StatelessWidget {
  const _WeeklyDateStrip({required this.days});

  final List<WeeklyStripDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((day) {
        final isAchieved = day.status == 'ACHIEVED';
        final isMissed = day.status == 'MISSED';

        Color circleBg = Colors.transparent;
        Color textColor = colors.primaryText;
        Border? border;

        if (isAchieved) {
          circleBg = colors.accent;
          textColor = colors.accentText;
        } else if (isMissed) {
          circleBg = colors.failure;
          textColor = Colors.white;
        } else if (day.isToday) {
          circleBg = colors.surface;
          border = Border.all(
            color: colors.isDark ? colors.accent : colors.primaryText,
            width: 1.5,
          );
        } else {
          textColor = day.isFuture ? colors.mutedText : colors.secondaryText;
        }

        return Column(
          children: [
            Text(
              day.weekdayShort,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: circleBg,
                shape: BoxShape.circle,
                border: border,
              ),
              alignment: Alignment.center,
              child: Text(
                '${day.dayNumber}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            const SizedBox(height: 3),
            if (isAchieved)
              Icon(LucideIcons.check, size: 11, color: colors.success)
            else if (isMissed)
              Icon(LucideIcons.x, size: 11, color: colors.failure)
            else
              const SizedBox(height: 11),
          ],
        );
      }).toList(),
    );
  }
}

class _TaskCategoryGroup extends StatelessWidget {
  const _TaskCategoryGroup({
    required this.title,
    required this.completedCount,
    required this.totalCount,
    required this.showHeader,
    required this.tasks,
    required this.onSeeMore,
    required this.onToggleTask,
    required this.onTapTask,
    required this.onLongPressTask,
  });

  final String title;
  final int completedCount;
  final int totalCount;
  final bool showHeader;
  final List<DailyTaskItem> tasks;
  final VoidCallback onSeeMore;
  final ValueChanged<DailyTaskItem> onToggleTask;
  final ValueChanged<DailyTaskItem> onTapTask;
  final ValueChanged<DailyTaskItem> onLongPressTask;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final visibleTasks = tasks.take(2).toList();
    final hasMore = tasks.length > 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$completedCount/$totalCount',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const Spacer(),
                if (hasMore)
                  InkWell(
                    onTap: onSeeMore,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See more',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: colors.isDark
                                      ? colors.accent
                                      : colors.primaryText,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 14,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ] else if (hasMore) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: onSeeMore,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See more ($completedCount/$totalCount)',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.isDark
                                  ? colors.accent
                                  : colors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: colors.isDark
                            ? colors.accent
                            : colors.primaryText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        for (final task in visibleTasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TaskCard(
              name: task.name,
              subtitle: task.description,
              tag: task.tag,
              category: task.category,
              mediaContentPath: task.mediaContentPath,
              reminderTime: task.reminderEnabled ? task.reminderTime : null,
              isCompleted: task.isCompleted,
              onTap: () => onTapTask(task),
              onLongPress: () => onLongPressTask(task),
              onToggleCompletion: () => onToggleTask(task),
            ),
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _DashboardStridioCard extends StatelessWidget {
  const _DashboardStridioCard({
    required this.activeRun,
    required this.summary,
    required this.todayLocalDate,
    required this.onOpenRun,
    required this.onOpenCalendar,
  });

  final ActiveRunSnapshot activeRun;
  final RunSummaryModel summary;
  final String todayLocalDate;
  final VoidCallback onOpenRun;
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isLive = activeRun.isActive;
    final latest = summary.latestRun;
    final todayLatest =
        (latest != null && latest.localDate == todayLocalDate) ? latest : null;
    final avgPaceSeconds = todayLatest != null && todayLatest.avgPaceSecondsPerKm > 0
        ? todayLatest.avgPaceSecondsPerKm
        : (summary.todayDistanceMeters > 10 && summary.todayMovingSeconds > 0
            ? (summary.todayMovingSeconds / (summary.todayDistanceMeters / 1000.0))
                .round()
            : 0);

    return GestureDetector(
      onTap: isLive ? onOpenRun : onOpenCalendar,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isLive ? colors.accent : colors.border,
            width: isLive ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SmartAthleticsLogo(
                        size: 17,
                        color: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isLive ? 'EVOPACE · LIVE' : 'EVOPACE',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.isDark
                                  ? colors.accent
                                  : colors.primaryText,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onOpenRun,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isLive ? 'Open' : 'Start Run',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.accentText,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isLive) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniRunStat(
                    value:
                        '${StridioFormat.distanceKm(activeRun.distanceMeters)} km',
                    label: 'Distance',
                  ),
                  _MiniRunStat(
                    value: StridioFormat.duration(activeRun.durationSeconds),
                    label: 'Time',
                  ),
                  _MiniRunStat(
                    value:
                        '${StridioFormat.pace(activeRun.currentPaceSecondsPerKm > 0 ? activeRun.currentPaceSecondsPerKm : activeRun.avgPaceSecondsPerKm)} /km',
                    label: 'Pace',
                  ),
                ],
              ),
              if (activeRun.routePoints.length >= 2) ...[
                const SizedBox(height: 12),
                StridioRouteMap(
                  points: activeRun.routePoints,
                  height: 112,
                  borderRadius: 14,
                  interactive: false,
                  followLatest: true,
                ),
              ],
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniRunStat(
                    value:
                        '${StridioFormat.distanceKm(summary.todayDistanceMeters)} km',
                    label: summary.todayRunsCount > 1
                        ? 'Today (${summary.todayRunsCount})'
                        : 'Today',
                  ),
                  _MiniRunStat(
                    value: StridioFormat.duration(summary.todayMovingSeconds),
                    label: 'Time',
                  ),
                  _MiniRunStat(
                    value: '${StridioFormat.pace(avgPaceSeconds)} /km',
                    label: 'Avg Pace',
                  ),
                ],
              ),
              if (todayLatest != null && todayLatest.routePoints.length >= 2) ...[
                const SizedBox(height: 12),
                StridioRouteMap(
                  points: todayLatest.routePoints,
                  height: 112,
                  borderRadius: 14,
                  interactive: false,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniRunStat extends StatelessWidget {
  const _MiniRunStat({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.secondaryText,
              ),
        ),
      ],
    );
  }
}
