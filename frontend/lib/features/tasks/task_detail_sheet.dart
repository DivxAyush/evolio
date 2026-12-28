import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/daily_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/evolio_toast.dart';
import 'task_form_sheet.dart';

class TaskDetailSheet extends ConsumerStatefulWidget {
  const TaskDetailSheet({
    super.key,
    required this.parentContext,
    required this.taskId,
    required this.planId,
    required this.name,
    required this.tag,
    required this.description,
    required this.category,
    required this.reminderEnabled,
    this.reminderTime,
    this.mediaContentPath,
    this.nutrition,
    this.existingTask,
    this.initialCompleted,
  });

  final BuildContext parentContext;
  final String taskId;
  final String planId;
  final String name;
  final String tag;
  final String description;
  final TaskCategory category;
  final bool reminderEnabled;
  final String? reminderTime;
  final String? mediaContentPath;
  final TaskNutrition? nutrition;
  final TaskModel? existingTask;
  final bool? initialCompleted;

  static Future<void> showForDailyTask(
    BuildContext context,
    DailyTaskItem item,
  ) {
    return AppBottomSheet.show<void>(
      context: context,
      builder: (_) => TaskDetailSheet(
        parentContext: context,
        taskId: item.taskId,
        planId: item.planId,
        name: item.name,
        tag: item.tag,
        description: item.description,
        category: item.category,
        reminderEnabled: item.reminderEnabled,
        reminderTime: item.reminderTime,
        mediaContentPath: item.mediaContentPath,
        nutrition: item.nutrition,
        initialCompleted: item.isCompleted,
      ),
    );
  }

  static Future<void> showForTask(
    BuildContext context,
    TaskModel task, {
    bool? isCompletedToday,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      builder: (_) => TaskDetailSheet(
        parentContext: context,
        taskId: task.id,
        planId: task.planId,
        name: task.name,
        tag: task.tag,
        description: task.description,
        category: task.category,
        reminderEnabled: task.reminderEnabled,
        reminderTime: task.reminderTime,
        mediaContentPath: task.mediaContentPath,
        nutrition: task.nutrition,
        existingTask: task,
        initialCompleted: isCompletedToday,
      ),
    );
  }

  @override
  ConsumerState<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends ConsumerState<TaskDetailSheet> {
  bool _toggling = false;
  bool _loadingEdit = false;

  Future<void> _toggleCompletion(bool currentCompleted) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      await ref.read(todayTasksProvider.notifier).setTaskCompletion(
            taskId: widget.taskId,
            isCompleted: !currentCompleted,
          );
    } on AppException catch (e) {
      if (mounted) EvolioToast.error(context, e.message);
    } catch (_) {
      if (mounted) EvolioToast.error(context, 'Unable to update task.');
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _openEdit() async {
    if (_loadingEdit) return;
    setState(() => _loadingEdit = true);
    try {
      final task = widget.existingTask ??
          await ref.read(taskDetailsProvider(widget.taskId).future);
      if (!mounted) return;
      final parentCtx = widget.parentContext;
      Navigator.of(context).pop();
      if (parentCtx.mounted) {
        await TaskFormSheet.show(
          parentCtx,
          planId: widget.planId.isNotEmpty
              ? widget.planId
              : (task?.planId ?? ''),
          existing: task,
        );
      }
    } on AppException catch (e) {
      if (mounted) EvolioToast.error(context, e.message);
    } catch (_) {
      if (mounted) EvolioToast.error(context, 'Unable to load task details.');
    } finally {
      if (mounted) setState(() => _loadingEdit = false);
    }
  }

  Future<void> _confirmDelete() async {
    final parentCtx = widget.parentContext;
    final tasksController = ref.read(tasksControllerProvider);
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    await AppBottomSheet.show(
      context: parentCtx,
      builder: (confirmCtx) => ConfirmationSheet(
        title: 'Delete task?',
        message:
            'Remove "${widget.name}" from today onwards while keeping your past calendar history intact.',
        confirmLabel: 'Delete Task',
        onConfirm: () async {
          try {
            await tasksController.archiveTask(
              taskId: widget.taskId,
              planId: widget.planId.isNotEmpty ? widget.planId : null,
            );
            if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
          } on AppException catch (e) {
            if (confirmCtx.mounted) EvolioToast.error(confirmCtx, e.message);
          } catch (_) {
            if (confirmCtx.mounted) {
              EvolioToast.error(confirmCtx, 'Unable to delete task.');
            }
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final matchingDaily = ref.watch(
      todayTasksProvider.select(
        (v) => v.valueOrNull?.tasks
            .where((t) => t.taskId == widget.taskId)
            .firstOrNull,
      ),
    );

    final isFood = widget.category == TaskCategory.food;
    final canToggle = matchingDaily != null;
    final isCompleted = matchingDaily?.isCompleted ?? widget.initialCompleted;
    final nutrition = matchingDaily?.nutrition ?? widget.nutrition;
    final reminderEnabled =
        matchingDaily?.reminderEnabled ?? widget.reminderEnabled;
    final reminderTime = matchingDaily?.reminderTime ?? widget.reminderTime;
    final mediaPath =
        matchingDaily?.mediaContentPath ?? widget.mediaContentPath;
    final description =
        (matchingDaily?.description ?? widget.description).trim();
    final tag = (matchingDaily?.tag ?? widget.tag).trim();
    final displayName = matchingDaily?.name ?? widget.name;

    return AppBottomSheet(
      title: displayName,
      maxHeightFactor: 0.78,
      stickyFooter: Row(
        children: [
          if (canToggle && isCompleted != null) ...[
            Expanded(
              child: isCompleted
                  ? SecondaryButton(
                      label: 'Undo Completion',
                      icon: LucideIcons.circle,
                      isLoading: _toggling,
                      height: 48,
                      onPressed: () => _toggleCompletion(true),
                    )
                  : PrimaryButton(
                      label: 'Mark Complete',
                      icon: LucideIcons.circleCheck,
                      isLoading: _toggling,
                      height: 48,
                      onPressed: () => _toggleCompletion(false),
                    ),
            ),
            const SizedBox(width: 10),
          ] else
            Expanded(
              child: PrimaryButton(
                label: 'Edit Task',
                icon: LucideIcons.pencil,
                isLoading: _loadingEdit,
                height: 48,
                onPressed: _openEdit,
              ),
            ),
          if (canToggle) ...[
            _FooterSquareButton(
              icon: LucideIcons.pencil,
              tooltip: 'Edit task',
              isLoading: _loadingEdit,
              onPressed: _openEdit,
            ),
            const SizedBox(width: 8),
          ],
          _FooterSquareButton(
            icon: LucideIcons.trash2,
            tooltip: 'Delete task',
            destructive: true,
            onPressed: _confirmDelete,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mediaPath != null && mediaPath.isNotEmpty) ...[
            ProtectedMediaImage(
              contentPath: mediaPath,
              fallbackIcon:
                  isFood ? LucideIcons.utensils : LucideIcons.target,
              width: double.infinity,
              height: 164,
              borderRadius: 16,
              iconSize: 34,
            ),
            const SizedBox(height: 14),
          ],

          // Category, tag & completion status chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _DetailChip(
                icon: isFood ? LucideIcons.utensils : LucideIcons.target,
                label: widget.category.label,
                bg: colors.elevatedSurface,
                fg: colors.primaryText,
                borderColor: colors.border,
              ),
              if (tag.isNotEmpty)
                _DetailChip(
                  label: tag,
                  bg: colors.elevatedSurface,
                  fg: colors.secondaryText,
                  borderColor: colors.border,
                ),
              if (isCompleted != null)
                _DetailChip(
                  icon: isCompleted
                      ? LucideIcons.circleCheck
                      : LucideIcons.clock,
                  label: isCompleted ? 'Completed today' : 'Pending today',
                  bg: isCompleted
                      ? colors.success.withValues(alpha: 0.14)
                      : colors.neutralCalendar,
                  fg: isCompleted ? colors.success : colors.secondaryText,
                  borderColor: isCompleted
                      ? colors.success.withValues(alpha: 0.35)
                      : colors.border,
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Description & Reminder detail card
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DETAILS',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.mutedText,
                                    fontSize: 10.5,
                                    letterSpacing: 0.7,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          description,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: colors.primaryText,
                                    height: 1.4,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.border),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.bell,
                        size: 16,
                        color: reminderEnabled && reminderTime != null
                            ? (colors.isDark
                                ? colors.accent
                                : colors.primaryText)
                            : colors.mutedText,
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'Daily reminder',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                      const Spacer(),
                      Text(
                        reminderEnabled && reminderTime != null
                            ? EvolioDateUtils.formatDisplayTime(reminderTime)
                            : 'Off',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: colors.primaryText,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Macro summary bento (Food tasks only)
          if (isFood && nutrition != null && nutrition.hasAnyValue) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.progressCard,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nutrition.isEstimated
                        ? 'ESTIMATED NUTRITION'
                        : 'NUTRITION BREAKDOWN',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: EvolioColors.offWhite.withValues(alpha: 0.65),
                          fontSize: 10,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _MacroStatCell(
                        label: 'Calories',
                        value: nutrition.calories != null
                            ? '${nutrition.calories!.round()}'
                            : '-',
                        unit: 'kcal',
                        valueColor: colors.accent,
                      ),
                      _MacroStatCell(
                        label: 'Protein',
                        value: nutrition.proteinGrams != null
                            ? nutrition.proteinGrams!.toStringAsFixed(0)
                            : '-',
                        unit: 'g',
                        valueColor: const Color(0xFF4ADE80),
                      ),
                      _MacroStatCell(
                        label: 'Carbs',
                        value: nutrition.carbsGrams != null
                            ? nutrition.carbsGrams!.toStringAsFixed(0)
                            : '-',
                        unit: 'g',
                        valueColor: const Color(0xFF38BDF8),
                      ),
                      _MacroStatCell(
                        label: 'Fat',
                        value: nutrition.fatGrams != null
                            ? nutrition.fatGrams!.toStringAsFixed(0)
                            : '-',
                        unit: 'g',
                        valueColor: const Color(0xFFFBBF24),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
    this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.borderColor,
  });

  final IconData? icon;
  final String label;
  final Color bg;
  final Color fg;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _MacroStatCell extends StatelessWidget {
  const _MacroStatCell({
    required this.label,
    required this.value,
    required this.unit,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String unit;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: EvolioColors.offWhite.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(height: 3),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
                TextSpan(
                  text: value == '-' ? '' : ' $unit',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: EvolioColors.offWhite.withValues(alpha: 0.65),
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

class _FooterSquareButton extends StatelessWidget {
  const _FooterSquareButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.destructive = false,
    this.isLoading = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool destructive;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final fg = destructive ? colors.failure : colors.primaryText;
    final bg = destructive
        ? colors.failure.withValues(alpha: 0.08)
        : colors.elevatedSurface;
    final border = destructive
        ? colors.failure.withValues(alpha: 0.35)
        : colors.border;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            alignment: Alignment.center,
            child: isLoading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accent,
                    ),
                  )
                : Icon(icon, size: 19, color: fg),
          ),
        ),
      ),
    );
  }
}
