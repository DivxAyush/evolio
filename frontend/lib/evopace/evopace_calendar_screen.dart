import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/errors/app_exception.dart';
import '../core/theme/evolio_colors.dart';
import '../core/utils/date_utils.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/pro_upgrade_gate.dart';
import '../shared/widgets/state_widgets.dart';
import 'evopace_logo.dart';
import 'evopace_map.dart';
import 'evopace_model.dart';
import 'evopace_provider.dart';
import 'evopace_share_card_screen.dart';

class StridioCalendarScreen extends ConsumerWidget {
  const StridioCalendarScreen({super.key});

  void _shiftMonth(WidgetRef ref, DateTime current, int delta) {
    ref.read(runCalendarMonthProvider.notifier).state =
        DateTime(current.year, current.month + delta, 1);
  }

  void _openDayRuns(BuildContext context, RunCalendarDay day) {
    final parentContext = context;
    AppBottomSheet.show(
      context: parentContext,
      builder: (_) => _RunDayDetailsSheet(
        date: day.localDate,
        onFlexRun: (run) {
          if (!parentContext.mounted) return;
          // Wait one frame after the day-details sheet pops so the picker sheet
          // opens cleanly on the still-mounted StridioCalendarScreen context.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (parentContext.mounted) {
              RunShareHelper.pickPhotoAndOpen(parentContext, run);
            }
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final calAsync = ref.watch(runCalendarProvider);
    final selectedMonth = ref.watch(runCalendarMonthProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'EvoPace',
              onBack: () => context.pop(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SmartAthleticsLogo(
                    size: 22,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  ),
                  const SizedBox(width: 10),
                  AppIconButton(
                    icon: LucideIcons.play,
                    semanticLabel: 'Start run',
                    backgroundColor: colors.accent,
                    iconColor: colors.accentText,
                    size: 38,
                    iconSize: 18,
                    onPressed: () => context.push('/run'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () =>
                    ref.read(runCalendarProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
                  children: [
                    calAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const LoadingSkeleton(itemCount: 3),
                      error: (_, __) => ErrorState(
                        message: 'Could not load running calendar.',
                        onRetry: () =>
                            ref.read(runCalendarProvider.notifier).refresh(),
                      ),
                      data: (cal) {
                        final totals = cal.monthTotals;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Month Summary Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: colors.progressCard,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: colors.accent.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        EvolioDateUtils.formatMonthYear(
                                                cal.year, cal.month)
                                            .toUpperCase(),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: colors.progressCardText
                                                  .withValues(alpha: 0.65),
                                              letterSpacing: 1.0,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.accent
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'MONTHLY OVERVIEW',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colors.accent,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.6,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        StridioFormat.distanceKm(
                                            totals.distanceMeters),
                                        style: Theme.of(context)
                                            .textTheme
                                            .displaySmall
                                            ?.copyWith(
                                              color: colors.accent,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 38,
                                              height: 1.0,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        'km run',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color: colors.progressCardText
                                                  .withValues(alpha: 0.8),
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _CalStat(
                                          icon: LucideIcons.activity,
                                          label: 'Total Runs',
                                          value: '${totals.runsCount}',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _CalStat(
                                          icon: LucideIcons.timer,
                                          label: 'Moving Time',
                                          value: StridioFormat.duration(
                                            totals.movingSeconds,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _CalStat(
                                          icon: LucideIcons.gauge,
                                          label: 'Avg Pace',
                                          value: totals.avgPaceSecondsPerKm > 0
                                              ? '${StridioFormat.pace(totals.avgPaceSecondsPerKm)} /km'
                                              : '-- /km',
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _CalStat(
                                          icon: LucideIcons.flame,
                                          label: 'Calories',
                                          value: '${totals.caloriesBurned} kcal',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Calendar Grid
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      IconButton(
                                        onPressed: () => _shiftMonth(
                                            ref, selectedMonth, -1),
                                        icon: const Icon(
                                            LucideIcons.chevronLeft,
                                            size: 18),
                                      ),
                                      Expanded(
                                        child: Center(
                                          child: Text(
                                            EvolioDateUtils.formatMonthYear(
                                              cal.year,
                                              cal.month,
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _shiftMonth(ref, selectedMonth, 1),
                                        icon: const Icon(
                                            LucideIcons.chevronRight,
                                            size: 18),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                        .map(
                                          (w) => Expanded(
                                            child: Center(
                                              child: Text(
                                                w,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: colors.mutedText,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(height: 8),
                                  _MonthDaysGrid(
                                    calendar: cal,
                                    onTapDay: (day) =>
                                        _openDayRuns(context, day),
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

class _MonthDaysGrid extends StatelessWidget {
  const _MonthDaysGrid({
    required this.calendar,
    required this.onTapDay,
  });

  final RunCalendarModel calendar;
  final ValueChanged<RunCalendarDay> onTapDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final firstDay = DateTime(calendar.year, calendar.month, 1);
    final leadingBlanks = firstDay.weekday - 1;
    final totalCells = leadingBlanks + calendar.days.length;
    final rowCount = (totalCells / 7).ceil();

    return Column(
      children: List.generate(rowCount, (row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: List.generate(7, (col) {
              final idx = row * 7 + col - leadingBlanks;
              if (idx < 0 || idx >= calendar.days.length) {
                return const Expanded(child: SizedBox(height: 44));
              }
              final day = calendar.days[idx];
              final dayNum = idx + 1;
              return Expanded(
                child: GestureDetector(
                  onTap: day.hasRun ? () => onTapDay(day) : null,
                  child: Container(
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: day.hasRun
                          ? colors.accent
                          : day.isToday
                              ? colors.elevatedSurface
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      border: day.isToday && !day.hasRun
                          ? Border.all(
                              color: colors.isDark
                                  ? colors.accent
                                  : colors.primaryText,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNum',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: day.hasRun
                                        ? colors.accentText
                                        : day.isFuture
                                            ? colors.mutedText
                                            : colors.primaryText,
                                  ),
                        ),
                        if (day.hasRun)
                          Text(
                            '${(day.distanceMeters / 1000.0).toStringAsFixed(1)}k',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: colors.accentText,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      }),
    );
  }
}

class _CalStat extends StatelessWidget {
  const _CalStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: colors.progressCardText.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 16, color: colors.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: colors.progressCardText,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.progressCardText.withValues(alpha: 0.6),
                        fontSize: 10.5,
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

class _RunDayDetailsSheet extends ConsumerWidget {
  const _RunDayDetailsSheet({
    required this.date,
    required this.onFlexRun,
  });

  final String date;
  final ValueChanged<RunModel> onFlexRun;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    RunModel run,
  ) async {
    await AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Delete run?',
        message: 'Remove "${run.title}" from your running history?',
        confirmLabel: 'Delete Run',
        onConfirm: () async {
          try {
            await ref.read(runRepositoryProvider).deleteRun(run);
            if (ctx.mounted) Navigator.of(ctx).pop();
          } on AppException catch (e) {
            if (ctx.mounted) EvolioToast.error(ctx, e.message);
          } catch (_) {
            if (ctx.mounted) EvolioToast.error(ctx, 'Could not delete run.');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final runsAsync = ref.watch(runDayRunsProvider(date));

    return AppBottomSheet(
      title: EvolioDateUtils.formatShortDate(date),
      maxHeightFactor: 0.84,
      child: runsAsync.when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        loading: () => const LoadingSkeleton(itemCount: 2),
        error: (_, __) => ErrorState(
          message: 'Could not load run details.',
          onRetry: () => ref.invalidate(runDayRunsProvider(date)),
        ),
        data: (runs) {
          if (runs.isEmpty) {
            return const EmptyState(
              icon: LucideIcons.footprints,
              title: 'No runs on this date',
              description:
                  'Start an EvoPace run to see routes and stats here.',
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: runs.map((run) {
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                run.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${StridioFormat.distanceKm(run.distanceMeters)} km · ${StridioFormat.duration(run.movingSeconds)} · ${StridioFormat.pace(run.avgPaceSecondsPerKm)} /km',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: colors.secondaryText),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _confirmDelete(context, ref, run),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 18,
                            color: colors.failure,
                          ),
                          tooltip: 'Delete run',
                        ),
                      ],
                    ),
                    if (run.routePoints.length >= 2) ...[
                      const SizedBox(height: 10),
                      StridioRouteMap(
                        points: run.routePoints,
                        height: 170,
                        borderRadius: 14,
                        interactive: true,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Best pace: ${StridioFormat.pace(run.bestPaceSecondsPerKm)} /km',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          '${run.caloriesBurned} kcal burned',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ProDotBadge(
                      show: ref
                          .watch(proUnlockProvider)
                          .hasDot(ProFeatureDot.photoFlex),
                      top: -3,
                      right: 4,
                      borderColor: colors.elevatedSurface,
                      child: PrimaryButton(
                        label: 'Took Your Result · Photo Flex',
                        icon: LucideIcons.camera,
                        height: 44,
                        onPressed: () {
                          Navigator.of(context).pop();
                          onFlexRun(run);
                        },
                      ),
                    ),
                    if (run.isPendingSync) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Saved offline — waiting to sync',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.accent,
                            ),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
