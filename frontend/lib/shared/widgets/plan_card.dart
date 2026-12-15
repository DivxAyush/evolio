import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../models/plan_model.dart';
import 'app_media.dart';
import 'progress_indicators.dart';

class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.plan,
    required this.onTap,
    this.onMenuTap,
    this.featured = false,
  });

  final PlanModel plan;
  final VoidCallback onTap;
  final VoidCallback? onMenuTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final progress = plan.durationDays > 0
        ? (plan.currentDay / plan.durationDays).clamp(0.0, 1.0)
        : 0.0;

    final dayLabel = plan.status == 'UPCOMING'
        ? 'Starts ${EvolioDateUtils.formatShortDate(plan.startDate)}'
        : plan.status == 'COMPLETED'
            ? '${plan.durationDays} of ${plan.durationDays} days'
            : 'Day ${plan.currentDay} of ${plan.durationDays}';

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: featured
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (plan.coverMediaContentPath != null) ...[
                      ProtectedMediaImage(
                        contentPath: plan.coverMediaContentPath,
                        fallbackIcon: LucideIcons.layers,
                        width: double.infinity,
                        height: 146,
                        borderRadius: 14,
                        iconSize: 32,
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            plan.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (onMenuTap != null)
                          IconButton(
                            onPressed: onMenuTap,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              LucideIcons.ellipsisVertical,
                              size: 18,
                              color: colors.secondaryText,
                            ),
                            tooltip: 'Plan options',
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$dayLabel · ${plan.taskCount} daily ${plan.taskCount == 1 ? 'task' : 'tasks'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    ProgressBar(progress: progress),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          '${plan.achievedDays} achieved ${plan.achievedDays == 1 ? 'day' : 'days'}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.secondaryText,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                        const Spacer(),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: colors.mutedText,
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    ProtectedMediaImage(
                      contentPath: plan.coverMediaContentPath,
                      fallbackIcon: LucideIcons.layers,
                      width: 62,
                      height: 62,
                      borderRadius: 14,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  plan.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              if (onMenuTap != null)
                                GestureDetector(
                                  onTap: onMenuTap,
                                  child: Icon(
                                    LucideIcons.ellipsisVertical,
                                    size: 17,
                                    color: colors.mutedText,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${plan.durationDays} days · ${plan.taskCount} tasks · ${plan.achievedDays} achieved',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dayLabel,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: colors.secondaryText,
                                ),
                          ),
                          const SizedBox(height: 8),
                          ProgressBar(progress: progress, height: 4),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
