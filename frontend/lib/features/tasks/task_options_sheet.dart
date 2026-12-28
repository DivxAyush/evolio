import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/evolio_toast.dart';
import 'task_detail_sheet.dart';
import 'task_form_sheet.dart';

class TaskOptionsSheet {
  TaskOptionsSheet._();

  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    required String taskId,
    required String taskName,
    String? planId,
    TaskModel? existingTask,
    bool? isCompletedToday,
    VoidCallback? onDeleted,
  }) {
    return AppBottomSheet.show(
      context: context,
      builder: (sheetCtx) => _TaskOptionsBody(
        parentContext: context,
        ref: ref,
        sheetContext: sheetCtx,
        taskId: taskId,
        taskName: taskName,
        planId: planId,
        existingTask: existingTask,
        isCompletedToday: isCompletedToday,
        onDeleted: onDeleted,
      ),
    );
  }
}

class _TaskOptionsBody extends StatefulWidget {
  const _TaskOptionsBody({
    required this.parentContext,
    required this.ref,
    required this.sheetContext,
    required this.taskId,
    required this.taskName,
    this.planId,
    this.existingTask,
    this.isCompletedToday,
    this.onDeleted,
  });

  final BuildContext parentContext;
  final WidgetRef ref;
  final BuildContext sheetContext;
  final String taskId;
  final String taskName;
  final String? planId;
  final TaskModel? existingTask;
  final bool? isCompletedToday;
  final VoidCallback? onDeleted;

  @override
  State<_TaskOptionsBody> createState() => _TaskOptionsBodyState();
}

class _TaskOptionsBodyState extends State<_TaskOptionsBody> {
  bool _loadingEdit = false;

  Future<void> _toggleCompletion() async {
    final completed = widget.isCompletedToday;
    if (completed == null) return;
    Navigator.of(widget.sheetContext).pop();
    try {
      await widget.ref.read(todayTasksProvider.notifier).setTaskCompletion(
            taskId: widget.taskId,
            isCompleted: !completed,
          );
    } on AppException catch (e) {
      if (widget.parentContext.mounted) {
        EvolioToast.error(widget.parentContext, e.message);
      }
    } catch (_) {
      if (widget.parentContext.mounted) {
        EvolioToast.error(widget.parentContext, 'Unable to update task.');
      }
    }
  }

  Future<void> _editTask() async {
    if (_loadingEdit) return;
    setState(() => _loadingEdit = true);
    try {
      final TaskModel task = widget.existingTask ??
          await widget.ref.read(taskDetailsProvider(widget.taskId).future);
      if (widget.sheetContext.mounted) {
        Navigator.of(widget.sheetContext).pop();
      }
      if (!widget.parentContext.mounted) return;
      await TaskFormSheet.show(
        widget.parentContext,
        planId: widget.planId ?? task.planId,
        existing: task,
      );
    } on AppException catch (e) {
      if (widget.sheetContext.mounted) {
        EvolioToast.error(widget.sheetContext, e.message);
      }
    } catch (_) {
      if (widget.sheetContext.mounted) {
        EvolioToast.error(widget.sheetContext, 'Unable to load task details.');
      }
    } finally {
      if (mounted) setState(() => _loadingEdit = false);
    }
  }

  void _viewDetails() {
    Navigator.of(widget.sheetContext).pop();
    if (widget.existingTask != null) {
      if (widget.parentContext.mounted) {
        TaskDetailSheet.showForTask(
          widget.parentContext,
          widget.existingTask!,
          isCompletedToday: widget.isCompletedToday,
        );
      }
      return;
    }
    final dailyItem = widget.ref
        .read(todayTasksProvider)
        .valueOrNull
        ?.tasks
        .where((t) => t.taskId == widget.taskId)
        .firstOrNull;
    if (dailyItem != null) {
      if (widget.parentContext.mounted) {
        TaskDetailSheet.showForDailyTask(widget.parentContext, dailyItem);
      }
      return;
    }
    final query = <String, String>{};
    if (widget.planId != null && widget.planId!.isNotEmpty) {
      query['planId'] = widget.planId!;
    }
    if (widget.isCompletedToday != null) {
      query['completed'] = widget.isCompletedToday! ? 'true' : 'false';
    }
    final uri = Uri(
      path: '/tasks/${widget.taskId}',
      queryParameters: query.isEmpty ? null : query,
    );
    if (widget.parentContext.mounted) {
      widget.parentContext.push(uri.toString());
    }
  }

  void _confirmDelete() {
    Navigator.of(widget.sheetContext).pop();
    AppBottomSheet.show(
      context: widget.parentContext,
      builder: (confirmCtx) => ConfirmationSheet(
        title: 'Delete task?',
        message:
            'This removes "${widget.taskName}" from today onwards while keeping your past calendar history intact.',
        confirmLabel: 'Delete Task',
        onConfirm: () async {
          try {
            await widget.ref.read(tasksControllerProvider).archiveTask(
                  taskId: widget.taskId,
                  planId: widget.planId,
                );
            if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
            widget.onDeleted?.call();
          } on AppException catch (e) {
            if (confirmCtx.mounted) {
              EvolioToast.error(confirmCtx, e.message);
            }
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
    final completed = widget.isCompletedToday;
    final task = widget.existingTask;

    return AppBottomSheet(
      title: widget.taskName,
      maxHeightFactor: 0.65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (completed != null || task != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (completed != null)
                  _MetaPill(
                    label: completed ? 'Completed today' : 'Pending today',
                    color: completed ? colors.success : colors.secondaryText,
                    bg: completed
                        ? colors.success.withValues(alpha: 0.14)
                        : colors.neutralCalendar,
                  ),
                if (task != null)
                  _MetaPill(
                    label: task.category.label,
                    color: colors.primaryText,
                    bg: colors.neutralCalendar,
                  ),
                if (task != null && task.reminderEnabled && task.reminderTime != null)
                  _MetaPill(
                    icon: LucideIcons.clock,
                    label: task.reminderTime!,
                    color: colors.secondaryText,
                    bg: colors.neutralCalendar,
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if (completed != null) ...[
            _OptionActionCard(
              icon: completed ? LucideIcons.circle : LucideIcons.circleCheck,
              iconColor: completed ? colors.primaryText : EvolioColors.matteBlack,
              iconBg: completed ? colors.neutralCalendar : colors.accent,
              cardBg: completed
                  ? colors.elevatedSurface
                  : colors.accent.withValues(alpha: 0.12),
              borderColor: completed
                  ? colors.border
                  : colors.accent.withValues(alpha: 0.45),
              title: completed ? 'Undo Completion' : 'Mark as Complete',
              subtitle: completed
                  ? 'Move back to remaining tasks for today'
                  : 'Complete now and update today\'s progress',
              onTap: _toggleCompletion,
            ),
            const SizedBox(height: 10),
          ],
          _OptionActionCard(
            icon: LucideIcons.pencil,
            iconColor: colors.primaryText,
            iconBg: colors.neutralCalendar,
            cardBg: colors.elevatedSurface,
            borderColor: colors.border,
            title: 'Edit Task',
            subtitle: 'Update title, nutrition, reminder or notes',
            isLoading: _loadingEdit,
            onTap: _editTask,
          ),
          const SizedBox(height: 10),
          _OptionActionCard(
            icon: LucideIcons.eye,
            iconColor: colors.primaryText,
            iconBg: colors.neutralCalendar,
            cardBg: colors.elevatedSurface,
            borderColor: colors.border,
            title: 'View Details',
            subtitle: 'See full breakdown & history',
            onTap: _viewDetails,
          ),
          const SizedBox(height: 10),
          _OptionActionCard(
            icon: LucideIcons.trash2,
            iconColor: colors.failure,
            iconBg: colors.failure.withValues(alpha: 0.14),
            cardBg: colors.failure.withValues(alpha: 0.06),
            borderColor: colors.failure.withValues(alpha: 0.28),
            title: 'Delete Task',
            titleColor: colors.failure,
            subtitle: 'Remove from today onwards, keep past logs',
            onTap: _confirmDelete,
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    this.icon,
    required this.label,
    required this.color,
    required this.bg,
  });

  final IconData? icon;
  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _OptionActionCard extends StatelessWidget {
  const _OptionActionCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.cardBg,
    required this.borderColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.titleColor,
    this.isLoading = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final Color cardBg;
  final Color borderColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? titleColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: titleColor ?? colors.primaryText,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: colors.secondaryText,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isLoading)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                )
              else
                Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: titleColor ?? colors.mutedText,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
