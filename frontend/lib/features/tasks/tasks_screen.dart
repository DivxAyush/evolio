import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';
import '../../shared/widgets/task_card.dart';
import 'task_form_sheet.dart';
import 'task_options_sheet.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final ScrollController _scrollController =
      ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openCreateTask() async {
    await TaskFormSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final filter = ref.watch(tasksFilterProvider);
    final tasksAsync = ref.watch(allTasksProvider);
    final dailyView = ref.watch(todayTasksProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: () => ref.read(allTasksProvider.notifier).refresh(),
          child: CustomScrollView(
            controller: _scrollController,
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'My Tasks',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    Theme.of(context).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Daily recurring Food & Habit tasks.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppIconButton(
                          icon: LucideIcons.trophy,
                          semanticLabel: 'Consistency calendar',
                          size: 38,
                          iconSize: 18,
                          onPressed: () => context.push('/achievements'),
                        ),
                        const SizedBox(width: 8),
                        AppIconButton(
                          icon: LucideIcons.plus,
                          semanticLabel: 'Add new task',
                          backgroundColor: colors.accent,
                          iconColor: colors.accentText,
                          size: 38,
                          iconSize: 20,
                          onPressed: _openCreateTask,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilterChips<TasksCategoryFilter>(
                      options: TasksCategoryFilter.values,
                      selected: filter,
                      labelBuilder: (f) => switch (f) {
                        TasksCategoryFilter.all => 'All',
                        TasksCategoryFilter.food => 'Food',
                        TasksCategoryFilter.habit => 'Daily Habit',
                      },
                      onSelected: (f) =>
                          ref.read(tasksFilterProvider.notifier).state = f,
                    ),
                    const SizedBox(height: 16),
                    SyncingStrip(visible: ref.watch(tasksSyncingProvider)),
                    tasksAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const LoadingSkeleton(itemCount: 4),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Failed to load tasks.',
                        onRetry: () => ref.invalidate(allTasksProvider),
                      ),
                      data: (tasks) {
                        final filtered = switch (filter) {
                          TasksCategoryFilter.all => tasks,
                          TasksCategoryFilter.food => tasks
                              .where((t) => t.category == TaskCategory.food)
                              .toList(),
                          TasksCategoryFilter.habit => tasks
                              .where(
                                  (t) => t.category == TaskCategory.dailyHabit)
                              .toList(),
                        };

                        if (filtered.isEmpty) {
                          return EmptyState(
                            icon: LucideIcons.listChecks,
                            title: tasks.isEmpty
                                ? 'No tasks created yet'
                                : 'No tasks in this category',
                            description: tasks.isEmpty
                                ? 'Create Food or Daily Habit tasks directly — no plan setup needed.'
                                : 'Switch filter or add a new task.',
                            actionLabel: 'Add Task',
                            onAction: _openCreateTask,
                          );
                        }

                        return ListView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final task = filtered[index];
                            final dailyMatch = dailyView?.tasks
                                .where((d) => d.taskId == task.id)
                                .firstOrNull;
                            final isCompleted = dailyMatch?.isCompleted;

                            final subtitleParts = <String>[];
                            if (task.description.isNotEmpty) {
                              subtitleParts.add(task.description);
                            }
                            if (task.category == TaskCategory.food &&
                                task.nutrition?.hasAnyValue == true) {
                              final c = task.nutrition?.calories?.round();
                              final p = task.nutrition?.proteinGrams;
                              final macroStr = [
                                if (c != null) '$c kcal',
                                if (p != null) '${p.toStringAsFixed(0)}g protein',
                              ].join(' · ');
                              if (macroStr.isNotEmpty) subtitleParts.add(macroStr);
                            }

                            void openMenu() {
                              TaskOptionsSheet.show(
                                context,
                                ref,
                                taskId: task.id,
                                taskName: task.name,
                                planId: task.planId,
                                existingTask: task,
                                isCompletedToday: isCompleted,
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TaskCard(
                                name: task.name,
                                subtitle: subtitleParts.join(' · '),
                                tag: task.tag,
                                category: task.category,
                                mediaContentPath: task.mediaContentPath,
                                reminderTime: task.reminderEnabled
                                    ? task.reminderTime
                                    : null,
                                trailing: IconButton(
                                  onPressed: openMenu,
                                  icon: Icon(
                                    LucideIcons.ellipsisVertical,
                                    size: 18,
                                    color: colors.secondaryText,
                                  ),
                                  tooltip: 'Task options',
                                ),
                                onTap: () => context.push(
                                  '/tasks/${task.id}?planId=${task.planId}${isCompleted != null ? '&completed=$isCompleted' : ''}',
                                ),
                                onLongPress: openMenu,
                              ),
                            );
                          },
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
