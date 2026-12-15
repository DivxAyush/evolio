import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/achievement_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/achievements_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/state_widgets.dart';

class AchievementDaySheet extends ConsumerWidget {
  const AchievementDaySheet({
    super.key,
    required this.date,
    this.planId,
  });

  final String date;
  final String? planId;

  static Future<void> show(
    BuildContext context, {
    required String date,
    String? planId,
  }) {
    return AppBottomSheet.show<void>(
      context: context,
      builder: (_) => AchievementDaySheet(date: date, planId: planId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dayAsync = ref.watch(
      achievementDayDetailsProvider((date: date, planId: planId)),
    );

    return AppBottomSheet(
      title: EvolioDateUtils.formatShortDate(date),
      maxHeightFactor: 0.78,
      child: dayAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 3),
        error: (err, _) => ErrorState(
          message: err is AppException
              ? err.message
              : 'Unable to load day details.',
        ),
        data: (details) {
          final statusColor = details.status == 'ACHIEVED'
              ? colors.success
              : details.status == 'MISSED'
                  ? colors.failure
                  : colors.secondaryText;
          final statusLabel = details.status == 'ACHIEVED'
              ? 'Achieved'
              : details.status == 'MISSED'
                  ? 'Missed'
                  : 'Neutral';

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      details.planName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${details.completedTasks} of ${details.totalTasks} tasks completed · ${details.missedTasks} missed',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              if (details.totalTasks == 0)
                const EmptyState(
                  icon: LucideIcons.calendarDays,
                  title: 'No tasks scheduled on this date',
                  description:
                      'Dates with zero applicable tasks remain neutral and do not affect your streak.',
                )
              else ...[
                if (details.foodTasks.isNotEmpty) ...[
                  Text(
                    'Food Tasks',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  ...details.foodTasks.map((t) => _HistoricalTaskRow(task: t)),
                  const SizedBox(height: 12),
                ],
                if (details.habitTasks.isNotEmpty) ...[
                  Text(
                    'Daily Habits',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  ...details.habitTasks.map((t) => _HistoricalTaskRow(task: t)),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HistoricalTaskRow extends StatelessWidget {
  const _HistoricalTaskRow({required this.task});

  final AchievementHistoricalTask task;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final icon = task.category == TaskCategory.food
        ? LucideIcons.utensils
        : LucideIcons.target;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          ProtectedMediaImage(
            contentPath: task.mediaContentPath,
            fallbackIcon: icon,
            width: 44,
            height: 44,
            borderRadius: 10,
            iconSize: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (task.description.isNotEmpty)
                  Text(
                    task.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          Icon(
            task.isCompleted ? LucideIcons.circleCheck : LucideIcons.circleAlert,
            size: 20,
            color: task.isCompleted ? colors.success : colors.failure,
          ),
        ],
      ),
    );
  }
}
