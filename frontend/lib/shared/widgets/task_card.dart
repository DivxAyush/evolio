import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../models/task_model.dart';
import 'app_media.dart';

class TaskCheckbox extends StatelessWidget {
  const TaskCheckbox({
    super.key,
    required this.isCompleted,
    required this.onToggle,
    this.semanticLabel,
  });

  final bool isCompleted;
  final VoidCallback onToggle;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Semantics(
      button: true,
      checked: isCompleted,
      label: semanticLabel ?? (isCompleted ? 'Completed' : 'Mark complete'),
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onToggle,
          radius: 24,
          highlightShape: BoxShape.circle,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: AnimatedScale(
                scale: isCompleted ? 1.04 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted
                        ? colors.success.withValues(alpha: 0.14)
                        : Colors.transparent,
                    border: Border.all(
                      color: isCompleted ? colors.success : colors.mutedText,
                      width: 1.7,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: isCompleted
                      ? Icon(
                          LucideIcons.check,
                          size: 15,
                          color: colors.success,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.tag,
    required this.category,
    this.mediaContentPath,
    this.reminderTime,
    this.isCompleted,
    this.onTap,
    this.onLongPress,
    this.onToggleCompletion,
    this.trailing,
  });

  final String name;
  final String subtitle;
  final String tag;
  final TaskCategory category;
  final String? mediaContentPath;
  final String? reminderTime;
  final bool? isCompleted;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleCompletion;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final fallbackIcon =
        category == TaskCategory.food ? LucideIcons.utensils : LucideIcons.target;

    final detailParts = <String>[];
    if (subtitle.trim().isNotEmpty) detailParts.add(subtitle.trim());
    if (tag.trim().isNotEmpty) detailParts.add(tag.trim());
    final combinedDetail = detailParts.join(' · ');

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: Row(
            children: [
              ProtectedMediaImage(
                contentPath: mediaContentPath,
                fallbackIcon: fallbackIcon,
                width: 56,
                height: 56,
                borderRadius: AppRadii.thumbnail,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 15.5,
                          ),
                    ),
                    if (combinedDetail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        combinedDetail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                    ],
                    if (reminderTime != null && reminderTime!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.clock,
                            size: 12,
                            color: colors.mutedText,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              EvolioDateUtils.formatDisplayTime(reminderTime),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (isCompleted != null && onToggleCompletion != null)
                TaskCheckbox(
                  isCompleted: isCompleted!,
                  onToggle: onToggleCompletion!,
                  semanticLabel: 'Toggle completion for $name',
                ),
            ],
          ),
        ),
      ),
    );
  }
}
