import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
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
    final colors = context.evolioColors;
    return AppBottomSheet.show(
      context: context,
      builder: (sheetCtx) => AppBottomSheet(
        title: taskName,
        maxHeightFactor: 0.45,
        child: Column(
          children: [
            if (isCompletedToday != null)
              ListTile(
                leading: Icon(
                  isCompletedToday
                      ? LucideIcons.circle
                      : LucideIcons.circleCheck,
                  color: colors.success,
                ),
                title: Text(
                  isCompletedToday ? 'Undo Completion' : 'Mark Complete',
                ),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  try {
                    await ref.read(todayTasksProvider.notifier).setTaskCompletion(
                          taskId: taskId,
                          isCompleted: !isCompletedToday,
                        );
                  } on AppException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.message)),
                      );
                    }
                  }
                },
              ),
            ListTile(
              leading: Icon(LucideIcons.pencil, color: colors.primaryText),
              title: const Text('Edit Task'),
              onTap: () async {
                Navigator.of(sheetCtx).pop();
                final TaskModel task = existingTask ??
                    await ref.read(taskDetailsProvider(taskId).future);
                if (!context.mounted) return;
                await TaskFormSheet.show(
                  context,
                  planId: planId ?? task.planId,
                  existing: task,
                );
              },
            ),
            ListTile(
              leading: Icon(LucideIcons.trash2, color: colors.failure),
              title: Text(
                'Delete Task',
                style: TextStyle(color: colors.failure),
              ),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                AppBottomSheet.show(
                  context: context,
                  builder: (confirmCtx) => ConfirmationSheet(
                    title: 'Delete task?',
                    message:
                        'This removes the task from today onwards while keeping your past calendar history intact.',
                    confirmLabel: 'Delete Task',
                    onConfirm: () async {
                      try {
                        await ref.read(tasksControllerProvider).archiveTask(
                              taskId: taskId,
                              planId: planId,
                            );
                        if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
                        onDeleted?.call();
                      } on AppException catch (e) {
                        if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.message)),
                          );
                        }
                      }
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
}
