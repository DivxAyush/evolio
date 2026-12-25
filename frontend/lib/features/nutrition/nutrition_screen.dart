import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/nutrition_model.dart';
import '../../shared/models/user_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/nutrition_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/progress_indicators.dart';
import '../../shared/widgets/pro_upgrade_gate.dart';
import '../../shared/widgets/state_widgets.dart';
import '../profile/body_profile_sheet.dart';

class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  Future<void> _openManualLogSheet(BuildContext context) async {
    await AppBottomSheet.show(
      context: context,
      builder: (_) => const _ManualFoodLogSheet(),
    );
  }

  void _openDayDetails(BuildContext context, NutritionCalendarDay day) {
    AppBottomSheet.show(
      context: context,
      builder: (_) => _NutritionDaySheet(date: day.localDate),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final nutritionAsync = ref.watch(nutritionTodayProvider);
    final calendarAsync = ref.watch(nutritionCalendarProvider);
    final selectedMonth = ref.watch(nutritionCalendarMonthProvider);

    final isProActive = user?.isProActive ?? false;

    if (!isProActive) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                child: _DashboardTopBar(
                  hasProfile: user?.hasBodyProfile == true,
                  goalLabel: user?.nutritionTargets.goalLabel ?? 'Set Goal',
                  onOpenGoalSheet: () => context.push('/premium'),
                ),
              ),
              const Expanded(
                child: ProUpgradeGate(
                  featureTitle: 'Unlock Nutrition Dashboard',
                  featureSubtitle:
                      'Track daily calories, protein/carbs/fat macros, manual meals, and Monthly Insights with Evolio Pro.',
                  icon: LucideIcons.flame,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: () async {
            await Future.wait([
              ref.read(nutritionTodayProvider.notifier).refresh(),
              ref.read(nutritionCalendarProvider.notifier).refresh(),
            ]);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 112),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _DashboardTopBar(
                      hasProfile: user?.hasBodyProfile == true,
                      goalLabel: user?.nutritionTargets.goalLabel ?? 'Set Goal',
                      onOpenGoalSheet: () => BodyProfileSheet.show(context),
                    ),
                    const SizedBox(height: 16),
                    nutritionAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const NutritionDashboardShimmer(),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Could not load nutrition data.',
                        onRetry: () => ref.invalidate(nutritionTodayProvider),
                      ),
                      data: (view) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SyncingStrip(
                            visible: ref.watch(nutritionSyncingProvider),
                          ),
                          _CalorieDashboardCard(
                            view: view,
                            onConfigureGoal: () =>
                                BodyProfileSheet.show(context),
                          ),
                          const SizedBox(height: 12),
                          _MacroBentoRow(
                            totals: view.totals,
                            targets: view.targets,
                          ),
                          const SizedBox(height: 12),
                          _QuickLogGrid(
                            onScanMeal: () => context.push('/scan'),
                            onManualLog: () => _openManualLogSheet(context),
                          ),
                          const SizedBox(height: 18),
                          if (view.taskItems.isNotEmpty ||
                              view.extraItems.isNotEmpty) ...[
                            _TodayMealsPanel(
                              view: view,
                              onDeleteExtraLog: (log) {
                                AppBottomSheet.show(
                                  context: context,
                                  builder: (cCtx) => ConfirmationSheet(
                                    title: 'Remove food log?',
                                    message:
                                        'Remove "${log.name}" from today\'s intake?',
                                    confirmLabel: 'Remove',
                                    onConfirm: () async {
                                      await ref
                                          .read(nutritionControllerProvider)
                                          .deleteFoodLog(
                                            log.id,
                                            localDate: log.localDate,
                                          );
                                      if (cCtx.mounted) {
                                        Navigator.of(cCtx).pop();
                                      }
                                    },
                                  ),
                                );
                              },
                              onQuickAdd: () => _openManualLogSheet(context),
                            ),
                            const SizedBox(height: 18),
                          ],
                          calendarAsync.when(
                            skipLoadingOnReload: true,
                            skipLoadingOnRefresh: true,
                            loading: () => _NutritionCalendarGrid(
                              calendar: NutritionCalendarModel.skeleton(
                                year: selectedMonth.year,
                                month: selectedMonth.month,
                              ),
                              isLoading: true,
                              onPreviousMonth: () {
                                final prev = DateTime(
                                  selectedMonth.year,
                                  selectedMonth.month - 1,
                                  1,
                                );
                                if (prev.year >= 2020) {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = prev;
                                }
                              },
                              onNextMonth: () {
                                final next = DateTime(
                                  selectedMonth.year,
                                  selectedMonth.month + 1,
                                  1,
                                );
                                if (next.year <= 2100) {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = next;
                                }
                              },
                              onTapDay: (day) => _openDayDetails(context, day),
                            ),
                            error: (_, __) => ErrorState(
                              message: 'Could not load nutrition calendar.',
                              onRetry: () =>
                                  ref.invalidate(nutritionCalendarProvider),
                            ),
                            data: (cal) => _NutritionCalendarGrid(
                              calendar: cal,
                              isLoading: cal.isPlaceholder,
                              onPreviousMonth: () {
                                final prev = DateTime(
                                  selectedMonth.year,
                                  selectedMonth.month - 1,
                                  1,
                                );
                                if (prev.year >= 2020) {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = prev;
                                }
                              },
                              onNextMonth: () {
                                final next = DateTime(
                                  selectedMonth.year,
                                  selectedMonth.month + 1,
                                  1,
                                );
                                if (next.year <= 2100) {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = next;
                                }
                              },
                              onTapDay: (day) => _openDayDetails(context, day),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardTopBar extends StatelessWidget {
  const _DashboardTopBar({
    required this.hasProfile,
    required this.goalLabel,
    required this.onOpenGoalSheet,
  });

  final bool hasProfile;
  final String goalLabel;
  final VoidCallback onOpenGoalSheet;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nutrition',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 2),
              Text(
                'MACRO & CALORIE DASHBOARD',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.secondaryText,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onOpenGoalSheet,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: hasProfile
                  ? colors.surface
                  : colors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.capsule),
              border: Border.all(
                color: hasProfile
                    ? colors.border
                    : colors.accent.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasProfile
                      ? LucideIcons.slidersHorizontal
                      : LucideIcons.target,
                  size: 13,
                  color: colors.primaryText,
                ),
                const SizedBox(width: 6),
                Text(
                  hasProfile ? goalLabel : 'Set Targets',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CalorieDashboardCard extends StatelessWidget {
  const _CalorieDashboardCard({
    required this.view,
    required this.onConfigureGoal,
  });

  final NutritionDailyView view;
  final VoidCallback onConfigureGoal;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final targets = view.targets;
    final totals = view.totals;
    final calTarget = targets.targetCalories;
    final calRatio = calTarget > 0
        ? (totals.calories / calTarget).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final calPct = calTarget > 0
        ? ((totals.calories / calTarget) * 100).round().clamp(0, 999)
        : 0;
    final calRemaining = (calTarget - totals.calories).clamp(0, 99999).toInt();
    final isOver = totals.calories > calTarget && calTarget > 0;

    final overColor =
        colors.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    final taskDotColor =
        colors.isDark ? const Color(0xFF4ADE80) : colors.success;
    final mealDotColor =
        colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.progressCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: colors.isDark
                ? Colors.white.withValues(alpha: 0.06)
                : colors.border,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 92,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.accent.withValues(
                          alpha: colors.isDark ? 0.13 : 0.14,
                        ),
                        colors.accent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.progressCardText.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadii.capsule),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.flame,
                      size: 12,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      "TODAY'S ENERGY",
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color:
                                colors.progressCardText.withValues(alpha: 0.8),
                            fontSize: 10,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onConfigureGoal,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: targets.configured
                        ? colors.accent.withValues(alpha: 0.14)
                        : colors.progressCardText.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadii.capsule),
                  ),
                  child: Text(
                    targets.configured
                        ? targets.goalLabel
                        : 'Configure Goal ›',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${totals.calories}',
                          style: Theme.of(context)
                              .textTheme
                              .displayLarge
                              ?.copyWith(
                                fontSize: 38,
                                height: 1.0,
                                color: colors.progressCardText,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '/ $calTarget kcal',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.65),
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isOver
                            ? overColor.withValues(alpha: 0.16)
                            : colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        isOver
                            ? '+${totals.calories - calTarget} kcal over goal'
                            : calRemaining > 0
                                ? '$calRemaining kcal left today'
                                : 'Calorie target reached',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: isOver ? overColor : colors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _CalorieArcGauge(
                progress: calRatio,
                percent: calPct,
                accentColor: colors.accent,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.progressCardText.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _HeroSplitStat(
                  label: 'TASKS',
                  value: '${view.taskTotals.calories} kcal',
                  dotColor: taskDotColor,
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: colors.progressCardText.withValues(alpha: 0.12),
                ),
                _HeroSplitStat(
                  label: 'LOGGED',
                  value: '${view.extraTotals.calories} kcal',
                  dotColor: colors.accent,
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: colors.progressCardText.withValues(alpha: 0.12),
                ),
                _HeroSplitStat(
                  label: 'MEALS',
                  value: '${view.taskItems.length + view.extraItems.length}',
                  dotColor: mealDotColor,
                ),
              ],
            ),
          ),
        ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroSplitStat extends StatelessWidget {
  const _HeroSplitStat({
    required this.label,
    required this.value,
    required this.dotColor,
  });

  final String label;
  final String value;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w700,
                  color: colors.progressCardText.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.progressCardText,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalorieArcGauge extends StatelessWidget {
  const _CalorieArcGauge({
    required this.progress,
    required this.percent,
    required this.accentColor,
  });

  final double progress;
  final int percent;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return SizedBox(
      width: 90,
      height: 90,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _DashboardGaugePainter(
              progress: value,
              activeColor: accentColor,
              trackColor: colors.progressCardText.withValues(alpha: 0.14),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$percent%',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: colors.progressCardText,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  Text(
                    'DAILY',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                      color: colors.progressCardText.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DashboardGaugePainter extends CustomPainter {
  const _DashboardGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    const startAngle = -math.pi * 1.2;
    const totalSweep = math.pi * 1.4;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    if (progress > 0) {
      canvas.drawArc(
        rect,
        startAngle,
        totalSweep * progress.clamp(0.0, 1.0),
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashboardGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}

class _MacroBentoRow extends StatelessWidget {
  const _MacroBentoRow({
    required this.totals,
    required this.targets,
  });

  final MacroTotals totals;
  final NutritionTargets targets;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MacroMetricTile(
            label: 'Protein',
            current: totals.proteinGrams,
            target: targets.targetProteinGrams,
            color: const Color(0xFF4ADE80),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _MacroMetricTile(
            label: 'Carbs',
            current: totals.carbsGrams,
            target: targets.targetCarbsGrams,
            color: const Color(0xFF38BDF8),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _MacroMetricTile(
            label: 'Fat',
            current: totals.fatGrams,
            target: targets.targetFatGrams,
            color: const Color(0xFFFBBF24),
          ),
        ),
      ],
    );
  }
}

class _MacroMetricTile extends StatelessWidget {
  const _MacroMetricTile({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });

  final String label;
  final double current;
  final int target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final ratio =
        target > 0 ? (current / target).clamp(0.0, 1.0).toDouble() : 0.0;
    final pct = target > 0 ? ((current / target) * 100).round().clamp(0, 999) : 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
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
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${current.toStringAsFixed(0)}g',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 1),
          Text(
            '/ ${target}g · $pct%',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.mutedText,
                  fontSize: 10.5,
                ),
          ),
          const SizedBox(height: 8),
          ProgressBar(
            progress: ratio,
            height: 5,
            activeColor: color,
            trackColor: colors.neutralCalendar,
          ),
        ],
      ),
    );
  }
}

class _QuickLogGrid extends StatelessWidget {
  const _QuickLogGrid({
    required this.onScanMeal,
    required this.onManualLog,
  });

  final VoidCallback onScanMeal;
  final VoidCallback onManualLog;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onScanMeal,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.accentText.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.sparkles,
                      size: 17,
                      color: colors.accentText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Scan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.accentText,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Snap food',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.accentText.withValues(alpha: 0.8),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: onManualLog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.neutralCalendar,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.plus,
                      size: 17,
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Log',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        Text(
                          'Manual entry',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.secondaryText,
                                    fontSize: 11,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

enum _MealFilter { all, tasks, logged }

class _TodayMealsPanel extends StatefulWidget {
  const _TodayMealsPanel({
    required this.view,
    required this.onDeleteExtraLog,
    required this.onQuickAdd,
  });

  final NutritionDailyView view;
  final ValueChanged<FoodLogEntry> onDeleteExtraLog;
  final VoidCallback onQuickAdd;

  @override
  State<_TodayMealsPanel> createState() => _TodayMealsPanelState();
}

class _TodayMealsPanelState extends State<_TodayMealsPanel> {
  _MealFilter _filter = _MealFilter.all;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final tasks = widget.view.taskItems;
    final extras = widget.view.extraItems;
    final showTasks =
        _filter == _MealFilter.all || _filter == _MealFilter.tasks;
    final showExtras =
        _filter == _MealFilter.all || _filter == _MealFilter.logged;

    final hasVisibleItems =
        (showTasks && tasks.isNotEmpty) || (showExtras && extras.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                "Today's Meals",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            _MealFilterChip(
              label: 'All (${tasks.length + extras.length})',
              selected: _filter == _MealFilter.all,
              onTap: () => setState(() => _filter = _MealFilter.all),
            ),
            const SizedBox(width: 6),
            _MealFilterChip(
              label: 'Tasks (${tasks.length})',
              selected: _filter == _MealFilter.tasks,
              onTap: () => setState(() => _filter = _MealFilter.tasks),
            ),
            const SizedBox(width: 6),
            _MealFilterChip(
              label: 'Logs (${extras.length})',
              selected: _filter == _MealFilter.logged,
              onTap: () => setState(() => _filter = _MealFilter.logged),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!hasVisibleItems)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _filter == _MealFilter.tasks
                  ? 'No completed food tasks yet today.'
                  : 'No manual or AI food logs yet today.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
          )
        else ...[
          if (showTasks)
            for (final item in tasks)
              _IntakeRowTile(
                title: item.name,
                subtitle:
                    '${item.calories} kcal · P ${item.proteinGrams.toStringAsFixed(0)}g · C ${item.carbsGrams.toStringAsFixed(0)}g · F ${item.fatGrams.toStringAsFixed(0)}g',
                badge: 'Task',
                mediaPath: item.mediaContentPath,
              ),
          if (showExtras)
            for (final log in extras)
              _IntakeRowTile(
                title: log.name,
                subtitle:
                    '${log.calories} kcal · P ${log.proteinGrams.toStringAsFixed(0)}g · C ${log.carbsGrams.toStringAsFixed(0)}g · F ${log.fatGrams.toStringAsFixed(0)}g',
                badge: log.source == 'AI_GROQ' ? 'AI Scan' : 'Manual',
                mediaPath: log.mediaContentPath,
                onDelete: () => widget.onDeleteExtraLog(log),
              ),
        ],
      ],
    );
  }
}

class _MealFilterChip extends StatelessWidget {
  const _MealFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.accent : colors.surface,
          borderRadius: BorderRadius.circular(AppRadii.capsule),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? colors.accentText : colors.secondaryText,
          ),
        ),
      ),
    );
  }
}

class _IntakeRowTile extends StatelessWidget {
  const _IntakeRowTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    this.mediaPath,
    this.onDelete,
  });

  final String title;
  final String subtitle;
  final String badge;
  final String? mediaPath;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          ProtectedMediaImage(
            contentPath: mediaPath,
            fallbackIcon: LucideIcons.utensils,
            width: 44,
            height: 44,
            borderRadius: 11,
            iconSize: 18,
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
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badge == 'AI Scan'
                  ? colors.accent.withValues(alpha: 0.18)
                  : colors.neutralCalendar,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: badge == 'AI Scan' && colors.isDark
                        ? colors.accent
                        : colors.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              icon: Icon(LucideIcons.trash2, size: 16, color: colors.failure),
              tooltip: 'Delete entry',
            ),
        ],
      ),
    );
  }
}

class _NutritionCalendarGrid extends StatelessWidget {
  const _NutritionCalendarGrid({
    required this.calendar,
    this.isLoading = false,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onTapDay,
  });

  final NutritionCalendarModel calendar;
  final bool isLoading;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<NutritionCalendarDay> onTapDay;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final offset = DateTime(calendar.year, calendar.month, 1).weekday - 1;
    final rowCount = ((offset + calendar.days.length) / 7).ceil();
    final activeDays = calendar.days.where((d) => d.hasIntake).toList();
    final avgCalories = activeDays.isEmpty
        ? 0
        : (activeDays.fold<int>(0, (sum, d) => sum + d.calories) /
                activeDays.length)
            .round();
    final peakCalories = activeDays.isEmpty
        ? 0
        : activeDays.fold<int>(0, (best, d) => math.max(best, d.calories));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.calendarDays,
                size: 16,
                color: colors.secondaryText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Monthly Insights',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              IconButton(
                onPressed: onPreviousMonth,
                visualDensity: VisualDensity.compact,
                icon: Icon(LucideIcons.chevronLeft,
                    size: 19, color: colors.primaryText),
              ),
              Text(
                EvolioDateUtils.formatMonthYear(calendar.year, calendar.month),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              IconButton(
                onPressed: onNextMonth,
                visualDensity: VisualDensity.compact,
                icon: Icon(LucideIcons.chevronRight,
                    size: 19, color: colors.primaryText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (isLoading)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  color: colors.accent,
                  backgroundColor: colors.neutralCalendar,
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colors.neutralCalendar,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _MonthlyMiniStat(
                  label: 'Logged Days',
                  value: '${activeDays.length}',
                ),
                _MonthlyMiniStat(
                  label: 'Avg Daily',
                  value: '$avgCalories kcal',
                ),
                _MonthlyMiniStat(
                  label: 'Peak Day',
                  value: '$peakCalories kcal',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: _weekdays
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: colors.secondaryText),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rowCount * 7,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              final idx = index - offset;
              if (idx < 0 || idx >= calendar.days.length) {
                return const SizedBox.shrink();
              }
              final day = calendar.days[idx];
              final hasIntake = day.hasIntake;
              final bg = hasIntake
                  ? (colors.isDark
                      ? colors.accent.withValues(alpha: 0.22)
                      : colors.success.withValues(alpha: 0.16))
                  : colors.neutralCalendar;
              final border = day.isToday
                  ? Border.all(
                      color: colors.isDark ? colors.accent : colors.primaryText,
                      width: 1.5,
                    )
                  : null;

              return GestureDetector(
                onTap: day.isFuture ? null : () => onTapDay(day),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: border,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${day.dayNumber}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: day.isFuture
                                  ? colors.mutedText
                                  : colors.primaryText,
                            ),
                      ),
                      if (hasIntake)
                        Text(
                          '${day.calories}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: colors.isDark
                                ? colors.accent
                                : colors.success,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MonthlyMiniStat extends StatelessWidget {
  const _MonthlyMiniStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                  fontSize: 10,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _ManualFoodLogSheet extends ConsumerStatefulWidget {
  const _ManualFoodLogSheet();

  @override
  ConsumerState<_ManualFoodLogSheet> createState() =>
      _ManualFoodLogSheetState();
}

class _ManualFoodLogSheetState extends ConsumerState<_ManualFoodLogSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _proCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(nutritionControllerProvider).addFoodLog(
            name: _nameCtrl.text,
            calories: int.parse(_calCtrl.text.trim()),
            proteinGrams: double.tryParse(_proCtrl.text.trim()) ?? 0,
            carbsGrams: double.tryParse(_carbsCtrl.text.trim()) ?? 0,
            fatGrams: double.tryParse(_fatCtrl.text.trim()) ?? 0,
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to log food.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Log Extra Meal',
      stickyFooter: PrimaryButton(
        label: 'Add to Today Intake',
        isLoading: _saving,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            AppTextField(
              label: 'Meal name',
              requiredField: true,
              controller: _nameCtrl,
              hintText: 'Paneer Sandwich / Whey Shake',
              maxLength: 80,
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Enter meal name' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Calories (kcal)',
                    requiredField: true,
                    controller: _calCtrl,
                    hintText: '350',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0 || n > 10000) {
                        return '0–10000 kcal';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Protein (g)',
                    controller: _proCtrl,
                    hintText: '24',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Carbs (g)',
                    controller: _carbsCtrl,
                    hintText: '30',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Fat (g)',
                    controller: _fatCtrl,
                    hintText: '12',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Notes (optional)',
              controller: _notesCtrl,
              hintText: 'Lunch outside with friends',
              maxLength: 500,
            ),
          ],
        ),
      ),
    );
  }
}

class _NutritionDaySheet extends ConsumerWidget {
  const _NutritionDaySheet({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dayAsync = ref.watch(nutritionDayDetailsProvider(date));

    return AppBottomSheet(
      title: EvolioDateUtils.formatShortDate(date),
      maxHeightFactor: 0.72,
      child: dayAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 3),
        error: (err, _) => ErrorState(
          message: err is AppException
              ? err.message
              : 'Could not load day nutrition.',
          onRetry: () => ref.invalidate(nutritionDayDetailsProvider(date)),
        ),
        data: (day) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.progressCard,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${day.totals.calories} kcal · ${day.totals.proteinGrams.toStringAsFixed(1)}g protein',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: colors.isDark
                                ? colors.accent
                                : colors.progressCardText,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Target: ${day.targets.targetCalories} kcal · ${day.targets.targetProteinGrams}g protein · C ${day.totals.carbsGrams.toStringAsFixed(0)}g · F ${day.totals.fatGrams.toStringAsFixed(0)}g',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.progressCardText
                                .withValues(alpha: 0.78),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (day.taskItems.isEmpty && day.extraItems.isEmpty)
                Text(
                  'No nutrition intake recorded on this date.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (day.taskItems.isNotEmpty) ...[
                Text(
                  'Completed Food Tasks',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                ...day.taskItems.map(
                  (t) => _IntakeRowTile(
                    title: t.name,
                    subtitle:
                        '${t.calories} kcal · ${t.proteinGrams.toStringAsFixed(1)}g protein',
                    badge: 'Task',
                    mediaPath: t.mediaContentPath,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (day.extraItems.isNotEmpty) ...[
                Text(
                  'Extra Meals',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                ...day.extraItems.map(
                  (l) => _IntakeRowTile(
                    title: l.name,
                    subtitle:
                        '${l.calories} kcal · ${l.proteinGrams.toStringAsFixed(1)}g protein',
                    badge: l.source == 'AI_GROQ' ? 'AI Scan' : 'Manual',
                    mediaPath: l.mediaContentPath,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
