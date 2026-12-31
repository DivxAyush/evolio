import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/achievement_model.dart';
import '../../shared/providers/achievements_provider.dart';
import '../../shared/widgets/achievement_widgets.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_widgets.dart';
import 'achievement_day_sheet.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  void _shiftMonth(WidgetRef ref, DateTime current, int deltaMonths) {
    ref.read(achievementSelectedMonthProvider.notifier).state =
        DateTime(current.year, current.month + deltaMonths, 1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final selectedMonth = ref.watch(achievementSelectedMonthProvider);
    final calendarAsync = ref.watch(calendarProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (context.canPop())
              AppHeader(
                title: 'Consistency',
                onBack: () => context.pop(),
              ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () async {
                  ref.invalidate(calendarProvider);
                  await ref.read(calendarProvider.future);
                },
                child: ListView(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  children: [
                    if (!context.canPop()) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(
                          'Consistency',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                    ],
                    calendarAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const LoadingSkeleton(itemCount: 4),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Unable to load consistency data.',
                        onRetry: () => ref.invalidate(calendarProvider),
                      ),
                      data: (calendar) {
                        if (calendar.planId == null) {
                          return const EmptyState(
                            icon: LucideIcons.trophy,
                            title: 'No plans to evaluate yet',
                            description:
                                'Add daily tasks to start tracking streaks and monthly consistency.',
                          );
                        }

                        final summary = calendar.summary;
                        final monthDays = calendar.days;
                        var monthAchieved = 0;
                        var monthMissed = 0;
                        var monthCompletedTasks = 0;
                        var monthTotalTasks = 0;
                        for (final d in monthDays) {
                          if (d.status == 'ACHIEVED') monthAchieved += 1;
                          if (d.status == 'MISSED') monthMissed += 1;
                          if (!d.isFuture) {
                            monthCompletedTasks += d.completedTasks;
                            monthTotalTasks += d.totalTasks;
                          }
                        }
                        final monthEvaluated = monthAchieved + monthMissed;
                        final monthRate = monthEvaluated > 0
                            ? ((monthAchieved / monthEvaluated) * 100).round()
                            : 0;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SyncingStrip(
                              visible: ref.watch(achievementsSyncingProvider),
                            ),

                            // 1. Hero Consistency Overview Card
                            _HeroConsistencyCard(
                              planName: calendar.planName ?? 'Daily Routine',
                              summary: summary,
                              monthCompletedTasks: monthCompletedTasks,
                              monthTotalTasks: monthTotalTasks,
                            ),
                            const SizedBox(height: 12),

                            // 2. KPI Comparison Pair
                            Row(
                              children: [
                                Expanded(
                                  child: _KpiTile(
                                    icon: LucideIcons.flame,
                                    iconColor: colors.isDark
                                        ? colors.accent
                                        : colors.primaryText,
                                    label: 'CURRENT STREAK',
                                    value: '${summary.currentStreak}d',
                                    sub: 'Best: ${summary.bestStreak} days',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _KpiTile(
                                    icon: LucideIcons.target,
                                    iconColor: monthRate >= 70
                                        ? (colors.isDark
                                            ? colors.accent
                                            : colors.success)
                                        : colors.secondaryText,
                                    label: 'THIS MONTH',
                                    value: '$monthRate%',
                                    sub:
                                        '$monthAchieved achieved · $monthMissed missed',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 3. Daily Completion Pulse Strip
                            _DailyCompletionStripCard(days: monthDays),
                            const SizedBox(height: 12),

                            // 4. Enclosed Month Calendar Card
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AchievementCalendar(
                                    calendar: calendar,
                                    onPreviousMonth: () =>
                                        _shiftMonth(ref, selectedMonth, -1),
                                    onNextMonth: () =>
                                        _shiftMonth(ref, selectedMonth, 1),
                                    onSelectDay: (day) {
                                      AchievementDaySheet.show(
                                        context,
                                        date: day.localDate,
                                        planId: calendar.planId,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: colors.border,
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      _LegendDot(
                                        color: colors.isDark
                                            ? colors.accent
                                            : colors.success,
                                        label: 'Achieved',
                                      ),
                                      const SizedBox(width: 14),
                                      _LegendDot(
                                        color: colors.failure,
                                        label: 'Missed',
                                      ),
                                      const SizedBox(width: 14),
                                      _LegendDot(
                                        color: colors.neutralCalendar,
                                        label: 'Unmarked',
                                      ),
                                      const Spacer(),
                                      Text(
                                        'Tap a day',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: colors.mutedText),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroConsistencyCard extends StatelessWidget {
  const _HeroConsistencyCard({
    required this.planName,
    required this.summary,
    required this.monthCompletedTasks,
    required this.monthTotalTasks,
  });

  final String planName;
  final AchievementSummary summary;
  final int monthCompletedTasks;
  final int monthTotalTasks;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final ratio = (summary.successRate / 100.0).clamp(0.0, 1.0);
    final totalEval = math.max(1, summary.achievedDays + summary.missedDays);
    final achievedShare = summary.achievedDays / totalEval;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.progressCard,
        borderRadius: BorderRadius.circular(22),
        border: colors.isDark ? null : Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  planName.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.progressCardText.withValues(alpha: 0.6),
                        letterSpacing: 0.9,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.progressCardText.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${summary.totalEvaluated} days tracked',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.progressCardText.withValues(alpha: 0.8),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _ConsistencyArcPainter(
                    progress: ratio,
                    trackColor:
                        colors.progressCardText.withValues(alpha: 0.12),
                    activeColor: colors.accent,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${summary.successRate}%',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: colors.progressCardText,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                        ),
                        Text(
                          'SCORE',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.55),
                                    fontSize: 8.5,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${summary.achievedDays} of ${summary.totalEvaluated} days hit',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: colors.progressCardText,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 7,
                        child: Row(
                          children: [
                            if (summary.achievedDays > 0)
                              Expanded(
                                flex: math.max(1, (achievedShare * 100).round()),
                                child: Container(color: colors.accent),
                              ),
                            if (summary.missedDays > 0)
                              Expanded(
                                flex: math.max(
                                    1, ((1 - achievedShare) * 100).round()),
                                child: Container(color: colors.failure),
                              ),
                            if (summary.achievedDays == 0 &&
                                summary.missedDays == 0)
                              Expanded(
                                child: Container(
                                  color: colors.progressCardText
                                      .withValues(alpha: 0.14),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      monthTotalTasks > 0
                          ? '$monthCompletedTasks/$monthTotalTasks month tasks checked'
                          : 'No month tasks evaluated yet',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color:
                                colors.progressCardText.withValues(alpha: 0.65),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(
            height: 1,
            color: colors.progressCardText.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _HeroFootMetric(
                label: 'ACHIEVED',
                value: '${summary.achievedDays}d',
                valueColor: colors.accent,
              ),
              _HeroFootMetric(
                label: 'MISSED',
                value: '${summary.missedDays}d',
                valueColor: summary.missedDays > 0
                    ? colors.failure
                    : colors.progressCardText,
              ),
              _HeroFootMetric(
                label: 'BEST STREAK',
                value: '${summary.bestStreak}d',
                valueColor: colors.progressCardText,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroFootMetric extends StatelessWidget {
  const _HeroFootMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.progressCardText.withValues(alpha: 0.55),
                fontSize: 9.5,
                letterSpacing: 0.7,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.secondaryText,
                        fontSize: 10,
                        letterSpacing: 0.7,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.mutedText,
                ),
          ),
        ],
      ),
    );
  }
}

class _DailyCompletionStripCard extends StatelessWidget {
  const _DailyCompletionStripCard({required this.days});

  final List<AchievementCalendarDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DAILY COMPLETION RHYTHM',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.secondaryText,
                      fontSize: 10,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                '${days.length}d view',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.mutedText,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: days.map((d) {
                final ratio = d.totalTasks > 0
                    ? (d.completedTasks / d.totalTasks).clamp(0.0, 1.0)
                    : 0.0;
                final barFrac = d.status == 'ACHIEVED'
                    ? 1.0
                    : (d.totalTasks > 0 ? math.max(0.22, ratio) : 0.14);
                final Color barColor;
                if (d.status == 'ACHIEVED') {
                  barColor = colors.isDark ? colors.accent : colors.success;
                } else if (d.status == 'MISSED') {
                  barColor = colors.failure;
                } else if (d.isToday && ratio > 0) {
                  barColor = colors.accent.withValues(alpha: 0.7);
                } else {
                  barColor = colors.neutralCalendar;
                }

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: barFrac,
                        child: Container(
                          decoration: BoxDecoration(
                            color: barColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsistencyArcPainter extends CustomPainter {
  const _ConsistencyArcPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  final double progress;
  final Color trackColor;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 7.5;
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConsistencyArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.activeColor != activeColor;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
