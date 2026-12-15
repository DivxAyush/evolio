import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/daily_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/progress_indicators.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';
import '../../shared/widgets/task_card.dart';
import '../plans/plan_form_sheet.dart';
import '../tasks/task_form_sheet.dart';

enum _HomeCategoryFilter { all, food, habit }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeCategoryFilter _filter = _HomeCategoryFilter.all;
  bool _foodExpanded = true;
  bool _habitExpanded = true;
  bool _checkedNotifPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureNotificationPermission());
  }

  Future<void> _ensureNotificationPermission() async {
    if (_checkedNotifPermission) return;
    _checkedNotifPermission = true;
    final prefs = ref.read(preferencesProvider);
    if (!prefs.notificationsEnabled) return;
    final svc = ref.read(localNotificationServiceProvider);
    final enabled = await svc.arePermissionsEnabled();
    if (!enabled) {
      final granted = await svc.requestPermissions();
      if (granted && mounted) {
        ref.invalidate(todayTasksProvider);
      }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _openPlanSelector(DailyViewModel view) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Select active plan',
        maxHeightFactor: 0.5,
        child: Column(
          children: view.availablePlans.map((opt) {
            final selected = opt.id == view.plan?.id;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(
                LucideIcons.layers,
                size: 20,
                color: selected ? colors.success : colors.secondaryText,
              ),
              title: Text(
                opt.name,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
              ),
              subtitle: Text(opt.status),
              trailing: selected
                  ? Icon(LucideIcons.check, size: 18, color: colors.success)
                  : null,
              onTap: () async {
                Navigator.of(ctx).pop();
                await ref.read(todayTasksProvider.notifier).selectPlan(opt.id);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _openCreatePlan() async {
    final created = await PlanFormSheet.show(context);
    if (created != null && mounted) {
      ref.invalidate(todayTasksProvider);
      context.push('/plans/${created.id}');
    }
  }

  Future<void> _openCreateTask(String planId) async {
    final created = await TaskFormSheet.show(context, planId: planId);
    if (created != null && mounted) {
      ref.invalidate(todayTasksProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final dailyAsync = ref.watch(todayTasksProvider);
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
                        AppIconButton(
                          icon: LucideIcons.bell,
                          semanticLabel: 'Notification preferences',
                          onPressed: () => context.push('/profile/notifications'),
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
                    const SizedBox(height: 16),

                    // 3. Body Content (Async)
                    dailyAsync.when(
                      loading: () => const LoadingSkeleton(itemCount: 4),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Could not load your daily tasks.',
                        onRetry: _onRefresh,
                      ),
                      data: (view) {
                        if (view.plan == null) {
                          return EmptyState(
                            icon: LucideIcons.layers,
                            title: 'Your better self starts here.',
                            description:
                                'Create a personal plan and begin your daily journey.',
                            actionLabel: 'Create my first plan',
                            onAction: _openCreatePlan,
                          );
                        }

                        final plan = view.plan!;
                        final progress = view.progress;
                        final foodTasks = view.tasks
                            .where((t) => t.category == TaskCategory.food)
                            .toList();
                        final habitTasks = view.tasks
                            .where((t) => t.category == TaskCategory.dailyHabit)
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (view.isStaleCache) const OfflineBanner(),

                            // Active Plan Progress Card
                            GestureDetector(
                              onTap: () => context.push('/plans/${plan.id}'),
                              child: Container(
                                width: double.infinity,
                                constraints: const BoxConstraints(minHeight: 128),
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: colors.progressCard,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                'ACTIVE PLAN',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: EvolioColors.offWhite
                                                          .withValues(alpha: 0.65),
                                                      letterSpacing: 0.7,
                                                    ),
                                              ),
                                              if (view.availablePlans.length > 1) ...[
                                                const SizedBox(width: 8),
                                                GestureDetector(
                                                  onTap: () =>
                                                      _openPlanSelector(view),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              999),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          'Switch',
                                                          style: TextStyle(
                                                            color: colors.accent,
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 2),
                                                        Icon(
                                                          LucideIcons.chevronDown,
                                                          size: 11,
                                                          color: colors.accent,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            plan.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  color: EvolioColors.offWhite,
                                                ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            plan.status == 'UPCOMING'
                                                ? 'Starts ${EvolioDateUtils.formatShortDate(plan.startDate)}'
                                                : 'Day ${plan.currentDay} of ${plan.durationDays}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: EvolioColors.offWhite
                                                      .withValues(alpha: 0.7),
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${progress.completedTasks} of ${progress.totalTasks} tasks completed',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: EvolioColors.offWhite
                                                      .withValues(alpha: 0.9),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    ProgressRing(
                                      percentage: progress.completionPercentage,
                                      size: 74,
                                      strokeWidth: 7,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // 4. Weekly Date Strip
                            if (view.weeklyStrip.isNotEmpty) ...[
                              _WeeklyDateStrip(days: view.weeklyStrip),
                              const SizedBox(height: 18),
                            ],

                            // 5. Daily Tasks Header + Add Task
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    "Today's tasks",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.titleLarge,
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
                                      semanticLabel: 'Add task to plan',
                                      size: 34,
                                      iconSize: 18,
                                      onPressed: () => _openCreateTask(plan.id),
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
                                    'Add Food or Daily Habit tasks to start tracking today.',
                                actionLabel: 'Add Task',
                                onAction: () => _openCreateTask(plan.id),
                              )
                            else ...[
                              if (_filter == _HomeCategoryFilter.all ||
                                  _filter == _HomeCategoryFilter.food)
                                if (foodTasks.isNotEmpty)
                                  _TaskCategoryGroup(
                                    title: 'Food Tasks',
                                    completedCount: progress.foodCompleted,
                                    totalCount: progress.foodTotal,
                                    expanded: _filter != _HomeCategoryFilter.all ||
                                        _foodExpanded,
                                    showHeader:
                                        _filter == _HomeCategoryFilter.all,
                                    onToggleExpand: () => setState(
                                      () => _foodExpanded = !_foodExpanded,
                                    ),
                                    tasks: foodTasks,
                                    onToggleTask: _toggleTask,
                                    onTapTask: (t) => context.push(
                                      '/tasks/${t.taskId}?planId=${t.planId}&completed=${t.isCompleted}&date=${view.localDate}',
                                    ),
                                  ),
                              if (_filter == _HomeCategoryFilter.all ||
                                  _filter == _HomeCategoryFilter.habit)
                                if (habitTasks.isNotEmpty)
                                  _TaskCategoryGroup(
                                    title: 'Daily Habits',
                                    completedCount: progress.habitCompleted,
                                    totalCount: progress.habitTotal,
                                    expanded: _filter != _HomeCategoryFilter.all ||
                                        _habitExpanded,
                                    showHeader:
                                        _filter == _HomeCategoryFilter.all,
                                    onToggleExpand: () => setState(
                                      () => _habitExpanded = !_habitExpanded,
                                    ),
                                    tasks: habitTasks,
                                    onToggleTask: _toggleTask,
                                    onTapTask: (t) => context.push(
                                      '/tasks/${t.taskId}?planId=${t.planId}&completed=${t.isCompleted}&date=${view.localDate}',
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
          circleBg = colors.isDark ? colors.accent : colors.accent;
          textColor = EvolioColors.matteBlack;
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
    required this.expanded,
    required this.showHeader,
    required this.onToggleExpand,
    required this.tasks,
    required this.onToggleTask,
    required this.onTapTask,
  });

  final String title;
  final int completedCount;
  final int totalCount;
  final bool expanded;
  final bool showHeader;
  final VoidCallback onToggleExpand;
  final List<DailyTaskItem> tasks;
  final ValueChanged<DailyTaskItem> onToggleTask;
  final ValueChanged<DailyTaskItem> onTapTask;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.secondaryText,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$completedCount/$totalCount',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const Spacer(),
                  Icon(
                    expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 16,
                    color: colors.mutedText,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (expanded)
          ...tasks.map(
            (task) => Padding(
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
                onToggleCompletion: () => onToggleTask(task),
              ),
            ),
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}
