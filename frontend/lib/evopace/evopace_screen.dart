import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/errors/app_exception.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/evo_brand_marks.dart';
import '../shared/widgets/evolio_permission_prompt.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/state_widgets.dart';
import 'evopace_chart.dart';
import 'evopace_groups_provider.dart';
import 'evopace_groups_view.dart';
import 'evopace_logo.dart';
import 'evopace_map.dart';
import 'evopace_model.dart';
import 'evopace_provider.dart';
import 'evopace_share_card_screen.dart';

class StridioScreen extends ConsumerStatefulWidget {
  const StridioScreen({
    super.key,
    this.initialTab = 0,
  });

  final int initialTab;

  @override
  ConsumerState<StridioScreen> createState() => _StridioScreenState();
}

class _StridioScreenState extends ConsumerState<StridioScreen> {
  late int _topTab; // 0 = Dashboard, 1 = Groups
  bool _isMonthMode = false;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _topTab = widget.initialTab == 1 ? 1 : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(activeRunProvider.notifier).hydrateFromNative();
    });
  }

  Future<void> _startActivity() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final native = ref.read(stridioNativeServiceProvider);
      var perm = await native.checkPermissions();
      if (!perm.foregroundGranted || !perm.backgroundGranted) {
        if (!mounted) return;
        final shouldRequest = await EvolioPermissionPrompt.show(
          context,
          kind: EvolioPermissionKind.location,
        );
        if (!shouldRequest) return;
        perm = await native.requestPermissions();
      }
      if (!mounted) return;

      if (!perm.foregroundGranted) {
        final openSettings = await EvolioPermissionPrompt.show(
          context,
          kind: EvolioPermissionKind.location,
          openSettingsMode: true,
        );
        if (openSettings) {
          await native.openAppSettings();
        }
        return;
      }

      if (!perm.gpsEnabled) {
        EvolioToast.error(
          context,
          'Turn on GPS to start tracking.',
          actionLabel: 'Turn On',
          onAction: native.openLocationSettings,
        );
        return;
      }

      if (!perm.batteryIgnored) {
        await native.requestIgnoreBatteryOptimization();
      }

      await ref
          .read(activeRunProvider.notifier)
          .startRun(activityType: EvoPaceActivityType.run);
      if (mounted) {
        context.push('/run/live');
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _shiftSelectedDate(int deltaDays) {
    final curIso = ref.read(evoPaceSelectedDateProvider);
    final cur = DateTime.tryParse(curIso) ?? DateTime.now();
    final next = cur.add(Duration(days: deltaDays));
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    if (next.isAfter(todayOnly)) return;
    final iso =
        '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-${next.day.toString().padLeft(2, '0')}';
    ref.read(evoPaceSelectedDateProvider.notifier).state = iso;
    ref.read(evoPaceDashboardMonthProvider.notifier).state =
        DateTime(next.year, next.month, 1);
  }

  void _shiftMonth(int deltaMonths) {
    final cur = ref.read(evoPaceDashboardMonthProvider);
    final next = DateTime(cur.year, cur.month + deltaMonths, 1);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month, 1))) return;
    ref.read(evoPaceDashboardMonthProvider.notifier).state = next;
  }

  Future<void> _openSessionSheet(RunModel run) async {
    final colors = context.evolioColors;
    final isWalk = run.activityType == EvoPaceActivityType.walk;
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: run.title,
        maxHeightFactor: 0.72,
        stickyFooter: Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Delete',
                destructive: true,
                icon: LucideIcons.trash2,
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  try {
                    await ref.read(runRepositoryProvider).deleteRun(run);
                  } on AppException catch (e) {
                    if (mounted) EvolioToast.error(context, e.message);
                  } catch (_) {
                    if (mounted) {
                      EvolioToast.error(context, 'Could not delete activity.');
                    }
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: 'Photo Flex',
                icon: LucideIcons.camera,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  RunShareHelper.pickPhotoAndOpen(context, run);
                },
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isWalk)
                  WalkingShoeIcon(
                    size: 20,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  )
                else
                  RunningShoeIcon(
                    size: 20,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  ),
                const SizedBox(width: 8),
                Text(
                  '${isWalk ? 'Walk' : 'Run'} · ${run.localDate}',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (run.routePoints.length >= 2) ...[
              StridioRouteMap(
                points: run.routePoints,
                height: 170,
                borderRadius: 16,
                interactive: false,
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniStat(
                    label: 'Distance',
                    value: '${StridioFormat.distanceKm(run.distanceMeters)} km',
                  ),
                  _MiniStat(
                    label: 'Steps',
                    value: StridioFormat.steps(run.steps),
                  ),
                  _MiniStat(
                    label: 'Time',
                    value: StridioFormat.duration(run.movingSeconds),
                  ),
                  _MiniStat(
                    label: 'Calories',
                    value: '${run.caloriesBurned}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final activeRun = ref.watch(activeRunProvider);
    final pendingInvites =
        ref.watch(pendingGroupInvitesProvider).valueOrNull ?? const [];
    final isPro = ref.watch(userProvider)?.isProActive ?? false;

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
                    size: 21,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    icon: LucideIcons.calendarDays,
                    semanticLabel: 'Activity calendar',
                    size: 38,
                    iconSize: 18,
                    onPressed: () => context.push('/run/calendar'),
                  ),
                ],
              ),
            ),
            // Top Dashboard / Groups Switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _TopTabButton(
                        label: 'Dashboard',
                        selected: _topTab == 0,
                        onTap: () => setState(() => _topTab = 0),
                      ),
                    ),
                    Expanded(
                      child: _TopTabButton(
                        label: 'Groups',
                        selected: _topTab == 1,
                        badgeCount: pendingInvites.length,
                        showProTag: !isPro,
                        onTap: () => setState(() => _topTab = 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _topTab == 1
                  ? const EvoPaceGroupsTab()
                  : _buildDashboardBody(context, activeRun),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardBody(
    BuildContext context,
    ActiveRunSnapshot activeRun,
  ) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(evoPaceDashboardProvider);
    final selectedDate = ref.watch(evoPaceSelectedDateProvider);
    final monthDt = ref.watch(evoPaceDashboardMonthProvider);
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final isTodaySelected = selectedDate == todayIso;
    final isCurrentMonth =
        monthDt.year == now.year && monthDt.month == now.month;

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () async {
        ref.invalidate(evoPaceDashboardProvider);
        await ref.read(runSummaryProvider.notifier).refresh();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 34),
        children: [
          if (activeRun.isActive) ...[
            Material(
              color: colors.accent,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => context.push('/run/live'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      RunningShoeIcon(size: 20, color: colors.accentText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Live Run in progress',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: colors.accentText,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            Text(
                              '${StridioFormat.distanceKm(activeRun.distanceMeters)} km · ${StridioFormat.steps(activeRun.steps)} steps · Open map',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.accentText
                                        .withValues(alpha: 0.8),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: colors.accentText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ] else ...[
            // Sleek Running-Only Hero Launcher Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.progressCard,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: RunningShoeIcon(
                          size: 22,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Track Your Run',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: colors.progressCardText,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'GPS route, live splits & passive steps sync',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.68),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'Start Running',
                    customIcon: RunningShoeIcon(
                      size: 19,
                      color: colors.accentText,
                    ),
                    isLoading: _starting,
                    onPressed: _startActivity,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Day / Month Period Switcher
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PeriodChip(
                      label: 'Day',
                      selected: !_isMonthMode,
                      onTap: () => setState(() => _isMonthMode = false),
                    ),
                    _PeriodChip(
                      label: 'Month',
                      selected: _isMonthMode,
                      onTap: () => setState(() => _isMonthMode = true),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () =>
                    _isMonthMode ? _shiftMonth(-1) : _shiftSelectedDate(-1),
                icon: const Icon(LucideIcons.chevronLeft, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              Text(
                _isMonthMode
                    ? DateFormat('MMM yyyy').format(monthDt)
                    : (isTodaySelected
                        ? 'Today'
                        : DateFormat('d MMM').format(
                            DateTime.tryParse(selectedDate) ?? DateTime.now(),
                          )),
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              IconButton(
                onPressed: (_isMonthMode ? isCurrentMonth : isTodaySelected)
                    ? null
                    : () => _isMonthMode
                        ? _shiftMonth(1)
                        : _shiftSelectedDate(1),
                icon: const Icon(LucideIcons.chevronRight, size: 18),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),

          dashAsync.when(
            skipLoadingOnReload: true,
            skipLoadingOnRefresh: true,
            loading: () => const LoadingSkeleton(itemCount: 3),
            error: (err, _) => ErrorState(
              message: err is AppException
                  ? err.message
                  : 'Unable to load EvoPace stats.',
              onRetry: () => ref.invalidate(evoPaceDashboardProvider),
            ),
            data: (dash) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_isMonthMode) ...[
                    _HeroStatsCard(
                      eyebrow: isTodaySelected
                          ? 'TODAY SUMMARY'
                          : DateFormat('EEEE, d MMM').format(
                              DateTime.tryParse(dash.dayStats.localDate) ??
                                  DateTime.now(),
                            ).toUpperCase(),
                      steps: dash.dayStats.steps,
                      distanceMeters: dash.dayStats.distanceMeters,
                      movingSeconds: dash.dayStats.movingSeconds,
                      calories: dash.dayStats.caloriesBurned,
                      sessionsLabel:
                          '${dash.dayStats.runsCount} ${dash.dayStats.runsCount == 1 ? 'Run' : 'Runs'}',
                      showDailyGoalBar: true,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'RUN SESSIONS',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.secondaryText,
                            letterSpacing: 0.9,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    if (dash.dayStats.sessions.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          'No runs recorded on this day. Background steps still count toward group rankings.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colors.secondaryText),
                        ),
                      )
                    else
                      ...dash.dayStats.sessions.map((s) {
                        final isWalk =
                            s.activityType == EvoPaceActivityType.walk;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _openSessionSheet(s),
                              child: Container(
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: colors.elevatedSurface,
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      alignment: Alignment.center,
                                      child: isWalk
                                          ? WalkingShoeIcon(
                                              size: 20,
                                              color: colors.isDark
                                                  ? colors.accent
                                                  : colors.primaryText,
                                            )
                                          : RunningShoeIcon(
                                              size: 20,
                                              color: colors.isDark
                                                  ? colors.accent
                                                  : colors.primaryText,
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            '${StridioFormat.distanceKm(s.distanceMeters)} km · ${StridioFormat.steps(s.steps)} steps · ${StridioFormat.duration(s.movingSeconds)}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    color:
                                                        colors.secondaryText),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      LucideIcons.chevronRight,
                                      size: 17,
                                      color: colors.mutedText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ] else ...[
                    _HeroStatsCard(
                      eyebrow: DateFormat('MMMM yyyy')
                          .format(monthDt)
                          .toUpperCase(),
                      steps: dash.monthStats.steps,
                      distanceMeters: dash.monthStats.distanceMeters,
                      movingSeconds: dash.monthStats.movingSeconds,
                      calories: dash.monthStats.caloriesBurned,
                      sessionsLabel:
                          '${dash.monthStats.runsCount} ${dash.monthStats.runsCount == 1 ? 'Run' : 'Runs'}',
                      showDailyGoalBar: false,
                    ),
                    const SizedBox(height: 14),
                    EvoPaceProgressChart(
                      monthStats: dash.monthStats,
                      todayLocalDate: dash.todayLocalDate,
                    ),
                  ],

                  const SizedBox(height: 18),
                  Text(
                    'ALL-TIME RECORDS',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondaryText,
                          letterSpacing: 0.9,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _RecordCard(
                          icon: RunningShoeIcon(
                            size: 20,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                          label: 'Best Distance',
                          value: dash.personalRecords.bestRunDistanceMeters > 0
                              ? '${StridioFormat.distanceKm(dash.personalRecords.bestRunDistanceMeters)} km'
                              : '--',
                          sub: dash.personalRecords.bestRunLocalDate ??
                              'No sessions yet',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RecordCard(
                          icon: Icon(
                            LucideIcons.footprints,
                            size: 20,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                          label: 'Best Day Steps',
                          value: dash.personalRecords.bestDaySteps > 0
                              ? StridioFormat.steps(
                                  dash.personalRecords.bestDaySteps)
                              : '--',
                          sub: dash.personalRecords.bestDayStepsLocalDate ??
                              'No steps logged',
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TopTabButton extends StatelessWidget {
  const _TopTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.showProTag = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final bool showProTag;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: selected ? colors.accentText : colors.secondaryText,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (showProTag) ...[
              const SizedBox(width: 6),
              EvoPassLogo(
                size: 13,
                color: selected ? colors.accentText : colors.mutedText,
              ),
            ],
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? colors.accentText : colors.secondaryText,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _HeroStatsCard extends StatelessWidget {
  const _HeroStatsCard({
    required this.eyebrow,
    required this.steps,
    required this.distanceMeters,
    required this.movingSeconds,
    required this.calories,
    required this.sessionsLabel,
    this.showDailyGoalBar = false,
  });

  final String eyebrow;
  final int steps;
  final int distanceMeters;
  final int movingSeconds;
  final int calories;
  final String sessionsLabel;
  final bool showDailyGoalBar;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final goalPct = (steps / 8000.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.progressCard,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                eyebrow,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.progressCardText.withValues(alpha: 0.62),
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  sessionsLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.accent,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      StridioFormat.steps(steps),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 34,
                            height: 1.02,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      showDailyGoalBar ? 'passive steps · 8k goal' : 'total steps',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color:
                                colors.progressCardText.withValues(alpha: 0.62),
                          ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${StridioFormat.distanceKm(distanceMeters)} km',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: colors.progressCardText,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'run distance',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color:
                              colors.progressCardText.withValues(alpha: 0.62),
                        ),
                  ),
                ],
              ),
            ],
          ),
          if (showDailyGoalBar) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: goalPct,
                minHeight: 6,
                backgroundColor:
                    colors.progressCardText.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniHeroMetric(
                  label: 'TIME',
                  value: StridioFormat.duration(movingSeconds),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniHeroMetric(
                  label: 'CALORIES',
                  value: '$calories kcal',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MiniHeroMetric(
                  label: 'AVG PACE',
                  value: distanceMeters > 20 && movingSeconds > 0
                      ? StridioFormat.pace(
                          (movingSeconds / (distanceMeters / 1000.0)).round(),
                        )
                      : '--:--',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniHeroMetric extends StatelessWidget {
  const _MiniHeroMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: colors.progressCardText.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.progressCardText.withValues(alpha: 0.56),
                  fontSize: 9.5,
                  letterSpacing: 0.6,
                ),
          ),
          const SizedBox(height: 3),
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
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
  });

  final Widget icon;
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
              icon,
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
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

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
