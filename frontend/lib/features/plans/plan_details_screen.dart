import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/plan_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/progress_indicators.dart';
import '../../shared/widgets/state_widgets.dart';
import '../../shared/widgets/task_card.dart';
import '../tasks/task_form_sheet.dart';
import 'plan_form_sheet.dart';

class PlanDetailsScreen extends ConsumerWidget {
  const PlanDetailsScreen({super.key, required this.planId});

  final String planId;

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final created = await TaskFormSheet.show(context, planId: planId);
    if (created != null) {
      ref.invalidate(todayTasksProvider);
    }
  }

  void _openMenu(BuildContext context, WidgetRef ref, PlanModel plan) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Plan options',
        maxHeightFactor: 0.38,
        child: Column(
          children: [
            ListTile(
              leading: Icon(LucideIcons.pencil, color: colors.primaryText),
              title: const Text('Edit Plan'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final updated =
                    await PlanFormSheet.show(context, existing: plan);
                if (updated != null) {
                  ref.invalidate(todayTasksProvider);
                }
              },
            ),
            ListTile(
              leading: Icon(LucideIcons.trash2, color: colors.failure),
              title: Text(
                'Archive Plan',
                style: TextStyle(color: colors.failure),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                AppBottomSheet.show(
                  context: context,
                  builder: (confirmCtx) => ConfirmationSheet(
                    title: 'Archive plan?',
                    message:
                        'Archiving preserves your achievement history and hides this plan from active lists.',
                    confirmLabel: 'Archive Plan',
                    onConfirm: () async {
                      await ref
                          .read(plansProvider.notifier)
                          .archivePlan(plan.id);
                      ref.invalidate(todayTasksProvider);
                      if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
                      if (context.mounted) context.pop();
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final planAsync = ref.watch(planDetailsProvider(planId));
    final tasksAsync = ref.watch(planTasksProvider(planId));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            planAsync.when(
              data: (plan) => AppHeader(
                title: plan.name,
                onBack: () => context.pop(),
                trailing: AppIconButton(
                  icon: LucideIcons.ellipsisVertical,
                  semanticLabel: 'Plan options',
                  size: 38,
                  onPressed: () => _openMenu(context, ref, plan),
                ),
              ),
              loading: () => AppHeader(
                title: 'Plan Details',
                onBack: () => context.pop(),
              ),
              error: (_, __) => AppHeader(
                title: 'Plan Details',
                onBack: () => context.pop(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () async {
                  ref.invalidate(planDetailsProvider(planId));
                  ref.invalidate(planTasksProvider(planId));
                },
                child: planAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(18),
                    child: LoadingSkeleton(itemCount: 4),
                  ),
                  error: (err, _) => ErrorState(
                    message: err is AppException
                        ? err.message
                        : 'Could not load plan details.',
                    onRetry: () => ref.invalidate(planDetailsProvider(planId)),
                  ),
                  data: (plan) {
                    final tasks = tasksAsync.valueOrNull ?? const <TaskModel>[];
                    final foodCount = tasks
                        .where((t) => t.category == TaskCategory.food)
                        .length;
                    final habitCount = tasks
                        .where((t) => t.category == TaskCategory.dailyHabit)
                        .length;
                    final progress = plan.durationDays > 0
                        ? (plan.currentDay / plan.durationDays).clamp(0.0, 1.0)
                        : 0.0;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                      children: [
                        if (plan.coverMediaContentPath != null) ...[
                          ProtectedMediaImage(
                            contentPath: plan.coverMediaContentPath,
                            fallbackIcon: LucideIcons.layers,
                            width: double.infinity,
                            height: 168,
                            borderRadius: 18,
                            iconSize: 36,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                      plan.status,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: colors.accentText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    '${plan.durationDays} days',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              if (plan.description.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  plan.description,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: colors.secondaryText),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Text(
                                '${EvolioDateUtils.formatShortDate(plan.startDate)} — ${EvolioDateUtils.formatShortDate(plan.endDate)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              ProgressBar(progress: progress),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Day ${plan.currentDay} of ${plan.durationDays}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      '${plan.achievedDays} achieved days',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colors.success,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Summary Counts
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _CountPill(
                                label: 'Tasks',
                                value: '${tasks.length}',
                              ),
                              _CountPill(
                                label: 'Food',
                                value: '$foodCount',
                              ),
                              _CountPill(
                                label: 'Habits',
                                value: '$habitCount',
                              ),
                              _CountPill(
                                label: 'Achieved',
                                value: '${plan.achievedDays}',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Daily tasks',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            if (plan.status != 'COMPLETED' &&
                                plan.status != 'ARCHIVED') ...[
                              const SizedBox(width: 12),
                              PrimaryButton(
                                label: 'Add Task',
                                height: 40,
                                icon: LucideIcons.plus,
                                expand: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                onPressed: () => _addTask(context, ref),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),

                        tasksAsync.when(
                          loading: () => const LoadingSkeleton(itemCount: 3),
                          error: (err, _) => ErrorState(
                            message: err is AppException
                                ? err.message
                                : 'Could not load tasks.',
                            onRetry: () =>
                                ref.invalidate(planTasksProvider(planId)),
                          ),
                          data: (taskList) {
                            if (taskList.isEmpty) {
                              return EmptyState(
                                icon: LucideIcons.clipboardList,
                                title: 'No tasks defined yet',
                                description:
                                    'Add Food or Daily Habit tasks that repeat every day of this plan.',
                                actionLabel: 'Add First Task',
                                onAction: () => _addTask(context, ref),
                              );
                            }

                            return ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: taskList.length,
                              itemBuilder: (context, index) {
                                final task = taskList[index];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: TaskCard(
                                    name: task.name,
                                    subtitle: task.description,
                                    tag: task.tag,
                                    category: task.category,
                                    mediaContentPath: task.mediaContentPath,
                                    reminderTime: task.reminderEnabled
                                        ? task.reminderTime
                                        : null,
                                    trailing: Icon(
                                      LucideIcons.chevronRight,
                                      size: 18,
                                      color: colors.mutedText,
                                    ),
                                    onTap: () => context.push(
                                      '/tasks/${task.id}?planId=$planId',
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}
