import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/nutrition_widgets.dart';
import '../../shared/widgets/state_widgets.dart';
import 'task_form_sheet.dart';

class TaskDetailsScreen extends ConsumerStatefulWidget {
  const TaskDetailsScreen({
    super.key,
    required this.taskId,
    this.planId,
    this.initialCompleted,
    this.localDate,
  });

  final String taskId;
  final String? planId;
  final bool? initialCompleted;
  final String? localDate;

  @override
  ConsumerState<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends ConsumerState<TaskDetailsScreen> {
  bool? _completedOverride;
  bool _toggling = false;

  @override
  void didUpdateWidget(covariant TaskDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) {
      _completedOverride = null;
    }
  }

  Future<void> _toggleCompletion(TaskModel task, bool currentCompleted) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    final nextVal = !currentCompleted;

    try {
      await ref.read(todayTasksProvider.notifier).setTaskCompletion(
            taskId: task.id,
            isCompleted: nextVal,
          );
      if (mounted) {
        setState(() => _completedOverride = nextVal);
      }
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _archiveTask(TaskModel task) async {
    await AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Delete task?',
        message:
            'This removes the task from today onwards while keeping your past calendar history accurate.',
        confirmLabel: 'Delete Task',
        onConfirm: () async {
          try {
            await ref.read(tasksControllerProvider).archiveTask(
                  taskId: task.id,
                  planId: task.planId,
                );
            if (ctx.mounted) Navigator.of(ctx).pop();
            if (mounted) context.pop();
          } on AppException catch (e) {
            if (ctx.mounted) Navigator.of(ctx).pop();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message)),
              );
            }
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final taskAsync = ref.watch(taskDetailsProvider(widget.taskId));
    final dailyView = ref.watch(todayTasksProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Task Details',
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              },
            ),
            Expanded(
              child: taskAsync.when(
                skipLoadingOnRefresh: true,
                skipLoadingOnReload: true,
                loading: () => const Padding(
                  padding: EdgeInsets.all(18),
                  child: LoadingSkeleton(itemCount: 3),
                ),
                error: (err, _) => ErrorState(
                  message: err is AppException
                      ? err.message
                      : 'Unable to load task details.',
                  onRetry: () =>
                      ref.invalidate(taskDetailsProvider(widget.taskId)),
                ),
                data: (task) {
                  final matchingDaily = dailyView?.tasks
                      .where((t) => t.taskId == task.id)
                      .firstOrNull;
                  final isCompleted = matchingDaily?.isCompleted ??
                      _completedOverride ??
                      widget.initialCompleted ??
                      false;
                  final canToggleToday = matchingDaily != null;

                  final isFood = task.category == TaskCategory.food;
                  final nutrition = task.nutrition;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                    children: [
                      if (task.mediaContentPath != null &&
                          task.mediaContentPath!.isNotEmpty) ...[
                        ProtectedMediaImage(
                          contentPath: task.mediaContentPath,
                          fallbackIcon: isFood
                              ? LucideIcons.utensils
                              : LucideIcons.target,
                          width: double.infinity,
                          height: 184,
                          borderRadius: 18,
                          iconSize: 40,
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              task.category.label,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.accentText,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          if (task.tag.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.neutralCalendar,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                task.tag,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        task.name,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      if (task.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          task.description,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: colors.secondaryText,
                              ),
                        ),
                      ],
                      if (task.hasPendingEdit) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.neutralCalendar,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Updated details take effect on ${EvolioDateUtils.formatShortDate(task.pendingEffectiveFromDate ?? '')}.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                      if (isFood && nutrition != null && nutrition.hasAnyValue) ...[
                        const SizedBox(height: 18),
                        if (nutrition.calories != null) ...[
                          NutritionCard(
                            calories: nutrition.calories!.round(),
                            label: nutrition.isEstimated
                                ? 'Estimated energy'
                                : 'Energy',
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: NutritionRing(
                                label: 'Protein',
                                valueText:
                                    '${nutrition.proteinGrams?.toStringAsFixed(1) ?? '0'}g',
                                icon: LucideIcons.circleCheck,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: NutritionRing(
                                label: 'Carbs',
                                valueText:
                                    '${nutrition.carbsGrams?.toStringAsFixed(1) ?? '0'}g',
                                icon: LucideIcons.utensils,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: NutritionRing(
                                label: 'Fat',
                                valueText:
                                    '${nutrition.fatGrams?.toStringAsFixed(1) ?? '0'}g',
                                icon: LucideIcons.flame,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.bell,
                              size: 18,
                              color: colors.secondaryText,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                task.reminderEnabled
                                    ? 'Daily reminder at ${EvolioDateUtils.formatDisplayTime(task.reminderTime)}'
                                    : 'No daily reminder set',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          if (canToggleToday) ...[
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 46,
                                child: PrimaryButton(
                                  label: isCompleted ? 'Undo' : 'Complete',
                                  icon: isCompleted
                                      ? LucideIcons.circle
                                      : LucideIcons.circleCheck,
                                  isLoading: _toggling,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  onPressed: () =>
                                      _toggleCompletion(task, isCompleted),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 46,
                              child: SecondaryButton(
                                label: 'Edit',
                                icon: LucideIcons.pencil,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                onPressed: () async {
                                  await TaskFormSheet.show(
                                    context,
                                    planId: task.planId,
                                    existing: task,
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 46,
                              child: SecondaryButton(
                                label: 'Delete',
                                icon: LucideIcons.trash2,
                                destructive: true,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                onPressed: () => _archiveTask(task),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
