import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../models/achievement_model.dart';

class AchievementSummaryCard extends StatelessWidget {
  const AchievementSummaryCard({
    super.key,
    required this.planName,
    required this.summary,
  });

  final String planName;
  final AchievementSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            planName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                  fontWeight: FontWeight.w500,
                ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatMetric(
                  value: '${summary.achievedDays}',
                  label: 'Achieved',
                  valueColor: colors.success,
                ),
              ),
              Expanded(
                child: _StatMetric(
                  value: '${summary.missedDays}',
                  label: 'Missed',
                  valueColor: colors.failure,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatMetric(
                  value: '${summary.successRate}%',
                  label: 'Success rate',
                  valueColor: colors.primaryText,
                ),
              ),
              Expanded(
                child: _StatMetric(
                  value: '${summary.currentStreak} ${summary.currentStreak == 1 ? 'day' : 'days'}',
                  label: 'Current streak · Best ${summary.bestStreak}',
                  valueColor: colors.primaryText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatMetric extends StatelessWidget {
  const _StatMetric({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: valueColor,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.secondaryText,
              ),
        ),
      ],
    );
  }
}

class CalendarCell extends StatelessWidget {
  const CalendarCell({
    super.key,
    required this.day,
    required this.onTap,
  });

  final AchievementCalendarDay day;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isAchieved = day.status == 'ACHIEVED';
    final isMissed = day.status == 'MISSED';

    final Color bgColor;
    final Color fgColor;
    if (isAchieved) {
      bgColor = colors.isDark ? colors.accent : colors.success;
      fgColor = colors.isDark ? EvolioColors.matteBlack : Colors.white;
    } else if (isMissed) {
      bgColor = colors.failure;
      fgColor = Colors.white;
    } else {
      bgColor = colors.neutralCalendar;
      fgColor = day.isFuture ? colors.mutedText : colors.primaryText;
    }

    final border = day.isToday
        ? Border.all(
            color: colors.isDark ? colors.accent : colors.primaryText,
            width: 1.6,
          )
        : null;

    final semanticStatus = isAchieved
        ? 'Achieved'
        : isMissed
            ? 'Missed'
            : (day.isToday ? 'Today, neutral' : 'Neutral');

    return Semantics(
      button: onTap != null,
      label: '${day.localDate}, $semanticStatus',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: border,
          ),
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              Center(
                child: Text(
                  '${day.dayNumber}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: fgColor,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              if (isAchieved || isMissed)
                Positioned(
                  right: 1,
                  bottom: 1,
                  child: Icon(
                    isAchieved ? LucideIcons.check : LucideIcons.x,
                    size: 10,
                    color: fgColor.withValues(alpha: 0.9),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AchievementCalendar extends StatelessWidget {
  const AchievementCalendar({
    super.key,
    required this.calendar,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onSelectDay,
  });

  final AchievementCalendarModel calendar;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<AchievementCalendarDay> onSelectDay;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final firstWeekdayOffset = DateTime(calendar.year, calendar.month, 1).weekday - 1;
    final totalCells = firstWeekdayOffset + calendar.days.length;
    final rowCount = (totalCells / 7).ceil();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: onPreviousMonth,
              icon: Icon(
                LucideIcons.chevronLeft,
                size: 20,
                color: colors.primaryText,
              ),
              tooltip: 'Previous month',
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                EvolioDateUtils.formatMonthYear(calendar.year, calendar.month),
                key: ValueKey('${calendar.year}-${calendar.month}'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              onPressed: onNextMonth,
              icon: Icon(
                LucideIcons.chevronRight,
                size: 20,
                color: colors.primaryText,
              ),
              tooltip: 'Next month',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: _weekdays
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.secondaryText,
                          ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rowCount * 7,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final dayIndex = index - firstWeekdayOffset;
            if (dayIndex < 0 || dayIndex >= calendar.days.length) {
              return const SizedBox.shrink();
            }
            final day = calendar.days[dayIndex];
            final canInspect = !day.isToday && !day.isFuture && day.inPlanRange;
            return CalendarCell(
              day: day,
              onTap: canInspect ? () => onSelectDay(day) : null,
            );
          },
        ),
      ],
    );
  }
}
