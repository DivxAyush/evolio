import 'dart:math' as math;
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
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/state_widgets.dart';
import 'evopace_badges.dart';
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
        perm = await native.requestPermissions();
      }
      if (!mounted) return;

      if (!perm.foregroundGranted) {
        EvolioToast.error(
          context,
          'Location permission is required to track runs.',
          actionLabel: 'Settings',
          onAction: native.openAppSettings,
        );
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

      final started = await ref
          .read(activeRunProvider.notifier)
          .startRun(activityType: EvoPaceActivityType.run);
      if (!mounted) return;
      if (started) {
        context.push('/run/live');
      } else {
        EvolioToast.error(
          context,
          'Please allow location access to start tracking.',
        );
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
        maxHeightFactor: 0.74,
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
        child: Stack(
          children: [
            // Soft left-side atmospheric light bleed matching reference screenshot #1
            if (_topTab == 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-1.14, -0.34),
                          radius: 1.08,
                          colors: [
                            colors.accent.withValues(
                              alpha: colors.isDark ? 0.28 : 0.16,
                            ),
                            colors.accent.withValues(
                              alpha: colors.isDark ? 0.10 : 0.05,
                            ),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.44, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Column(
              children: [
                AppHeader(
                  title: 'EvoPace',
                  onBack: () => context.pop(),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIconButton(
                        icon: LucideIcons.award,
                        semanticLabel: '10 Badges',
                        size: 38,
                        iconSize: 18,
                        onPressed: () => context.push('/run/badges'),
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
        primary: false,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
        children: [
          // Section header + action launcher card modeled on reference screenshot #3
          _SectionTitleRow(
            icon: SmartAthleticsLogo(
              size: 16,
              color: colors.isDark ? EvolioColors.limeGreen : colors.accent,
            ),
            title: activeRun.isActive ? 'Live GPS Session' : 'Quick Start',
            actionLabel: 'All badges',
            onAction: () => context.push('/run/badges'),
          ),
          const SizedBox(height: 10),
          _ActionLaunchCard(
            activeRun: activeRun,
            isLoading: _starting,
            onTap: activeRun.isActive
                ? () => context.push('/run/live')
                : _startActivity,
          ),
          const SizedBox(height: 18),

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
              final badges = evaluateEvoBadges(dash);
              final unlockedCount = badges.where((b) => b.unlocked).length;
              final highlightRun = dash.dayStats.sessions.isNotEmpty
                  ? dash.dayStats.sessions.first
                  : dash.latestSession;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_isMonthMode)
                    _CompactPeriodStrip(
                      steps: dash.dayStats.steps,
                      distanceMeters: dash.dayStats.distanceMeters,
                      movingSeconds: dash.dayStats.movingSeconds,
                      calories: dash.dayStats.caloriesBurned,
                      runsCount: dash.dayStats.runsCount,
                      isDayMode: true,
                    )
                  else ...[
                    _CompactPeriodStrip(
                      steps: dash.monthStats.steps,
                      distanceMeters: dash.monthStats.distanceMeters,
                      movingSeconds: dash.monthStats.movingSeconds,
                      calories: dash.monthStats.caloriesBurned,
                      runsCount: dash.monthStats.runsCount,
                      isDayMode: false,
                    ),
                    const SizedBox(height: 12),
                    RepaintBoundary(
                      child: EvoPaceProgressChart(
                        monthStats: dash.monthStats,
                        todayLocalDate: dash.todayLocalDate,
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // 5-BOX BENTO INSIGHTS GRID (Reference screenshot #1)
                  // Box 1: Full-width Athlete Intelligence card
                  _AthleteIntelligenceBox(
                    dash: dash,
                    unlockedBadges: unlockedCount,
                    totalBadges: badges.length,
                    onTap: () => context.push('/run/calendar'),
                  ),
                  const SizedBox(height: 10),

                  // Row 1: Box 2 (Workout Analysis) + Box 3 (Route Flyover)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _WorkoutAnalysisBox(
                            session: highlightRun,
                            monthStats: dash.monthStats,
                            onTap: () {
                              if (highlightRun != null) {
                                _openSessionSheet(highlightRun);
                              } else {
                                _startActivity();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _RouteFlyoverBox(
                            session: highlightRun,
                            onTap: () {
                              if (highlightRun != null) {
                                _openSessionSheet(highlightRun);
                              } else {
                                _startActivity();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Row 2: Box 4 (Best Efforts) + Box 5 (10 Badges & Milestones)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _BestEffortsBox(
                            records: dash.personalRecords,
                            onTap: () => context.push('/run/calendar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _BadgesSummaryBox(
                            badges: badges,
                            unlockedCount: unlockedCount,
                            onTap: () => context.push('/run/badges'),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Horizontal preview strip of all 10 Shield Badges
                  _SectionTitleRow(
                    icon: Icon(
                      LucideIcons.award,
                      size: 16,
                      color: colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent,
                    ),
                    title: 'Badges ($unlockedCount/${badges.length})',
                    actionLabel: 'See all',
                    onAction: () => context.push('/run/badges'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 106,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: badges.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, idx) {
                        final badge = badges[idx];
                        return GestureDetector(
                          onTap: () => context.push('/run/badges'),
                          child: Container(
                            width: 84,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: badge.unlocked
                                    ? badge.definition.primaryColor
                                        .withValues(alpha: 0.45)
                                    : colors.border,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                EvoShieldBadge(
                                  definition: badge.definition,
                                  unlocked: badge.unlocked,
                                  size: 40,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  badge.definition.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        fontSize: 10.5,
                                        fontWeight: badge.unlocked
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: badge.unlocked
                                            ? colors.primaryText
                                            : colors.mutedText,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 18),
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
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        'No runs logged on this day. Passive steps continue syncing automatically toward daily goals & groups.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: colors.secondaryText),
                      ),
                    )
                  else
                    ...dash.dayStats.sessions.map((s) {
                      final isWalk = s.activityType == EvoPaceActivityType.walk;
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
                                                color: colors.secondaryText,
                                              ),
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
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionTitleRow extends StatelessWidget {
  const _SectionTitleRow({
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final Widget icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          alignment: Alignment.center,
          child: icon,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Text(
                actionLabel!,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Horizontal athletic launch card inspired by reference screenshot #3:
/// tilted stacked glowing tile on the left + bold title + 2-line summary + chevron.
class _ActionLaunchCard extends StatelessWidget {
  const _ActionLaunchCard({
    required this.activeRun,
    required this.isLoading,
    required this.onTap,
  });

  final ActiveRunSnapshot activeRun;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isActive = activeRun.isActive;

    return Material(
      color: colors.isDark
          ? const Color(0xFF141418).withValues(alpha: 0.92)
          : colors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isLoading ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? colors.accent.withValues(alpha: 0.65)
                  : colors.border,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: -0.14,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colors.accent.withValues(alpha: 0.38),
                              colors.accent.withValues(alpha: 0.14),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Transform.rotate(
                      angle: 0.08,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: colors.isDark
                                ? [
                                    EvolioColors.limeGreen,
                                    const Color(0xFF4D7C0F),
                                  ]
                                : [
                                    colors.accent,
                                    const Color(0xFF3F6212),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withValues(alpha: 0.25),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isLoading)
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: colors.accentText,
                                ),
                              )
                            else
                              RunningShoeIcon(
                                size: 24,
                                color: colors.accentText,
                              ),
                            const SizedBox(height: 2),
                            Text(
                              isActive ? 'LIVE' : 'GPS',
                              style: TextStyle(
                                color: colors.accentText,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isActive ? 'Resume Live Run' : 'Start Outdoor Run',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isActive
                          ? '${StridioFormat.distanceKm(activeRun.distanceMeters)} km · ${StridioFormat.steps(activeRun.steps)} steps active. Tap to open live map.'
                          : 'Track live GPS route, pace splits, calories & sync passive steps automatically.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.secondaryText,
                            height: 1.32,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: colors.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactPeriodStrip extends StatelessWidget {
  const _CompactPeriodStrip({
    required this.steps,
    required this.distanceMeters,
    required this.movingSeconds,
    required this.calories,
    required this.runsCount,
    required this.isDayMode,
  });

  final int steps;
  final int distanceMeters;
  final int movingSeconds;
  final int calories;
  final int runsCount;
  final bool isDayMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final pace = distanceMeters > 20 && movingSeconds > 0
        ? StridioFormat.pace((movingSeconds / (distanceMeters / 1000.0)).round())
        : '--:--';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          _StripCell(
            label: isDayMode ? 'STEPS' : 'MO STEPS',
            value: StridioFormat.steps(steps),
            accent: true,
          ),
          _StripDivider(color: colors.border),
          _StripCell(
            label: 'DISTANCE',
            value: '${StridioFormat.distanceKm(distanceMeters)} km',
          ),
          _StripDivider(color: colors.border),
          _StripCell(
            label: 'AVG PACE',
            value: pace,
          ),
          _StripDivider(color: colors.border),
          _StripCell(
            label: runsCount == 1 ? 'RUN' : 'RUNS',
            value: '$runsCount · ${calories}c',
          ),
        ],
      ),
    );
  }
}

class _StripDivider extends StatelessWidget {
  const _StripDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: color,
    );
  }
}

class _StripCell extends StatelessWidget {
  const _StripCell({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.mutedText,
                  fontSize: 9.5,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: accent
                      ? (colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent)
                      : colors.primaryText,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
      ),
    );
  }
}

/// Bento Box 1 (Wide Top Card): EvoPace Intelligence insight card
class _AthleteIntelligenceBox extends StatelessWidget {
  const _AthleteIntelligenceBox({
    required this.dash,
    required this.unlockedBadges,
    required this.totalBadges,
    required this.onTap,
  });

  final EvoPaceDashboardModel dash;
  final int unlockedBadges;
  final int totalBadges;
  final VoidCallback onTap;

  String _buildInsight() {
    final runs = dash.monthStats.runsCount;
    final km = StridioFormat.distanceKm(dash.monthStats.distanceMeters);
    final pace = dash.personalRecords.bestPaceSecondsPerKm;
    final delta = dash.monthStats.distanceDeltaPercent;
    if (runs == 0 && dash.dayStats.steps == 0) {
      return 'Start your first EvoPace GPS run today to unlock pace split analysis, route flyover & your first shield badge.';
    }
    if (runs == 0) {
      return 'You have logged ${StridioFormat.steps(dash.dayStats.steps)} steps today. Launch an outdoor run to map splits and unlock distance milestones.';
    }
    final deltaText = delta == null
        ? ''
        : (delta >= 0
            ? ' Up ${delta.toStringAsFixed(0)}% vs last month.'
            : ' Building rhythm this month.');
    final paceText = pace > 0
        ? ' Best pace stands at ${StridioFormat.pace(pace)} /km'
        : '';
    return 'Strong momentum: $km km across $runs ${runs == 1 ? 'run' : 'runs'} this month.$paceText with $unlockedBadges/$totalBadges badges unlocked.$deltaText';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Material(
      color: colors.isDark
          ? const Color(0xFF131317).withValues(alpha: 0.92)
          : colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartAthleticsLogo(
                    size: 16,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'EvoPace Intelligence',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _buildInsight(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: colors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bento Box 2 (Row 1 Left): Workout Analysis / Splits card
class _WorkoutAnalysisBox extends StatelessWidget {
  const _WorkoutAnalysisBox({
    required this.session,
    required this.monthStats,
    required this.onTap,
  });

  final RunModel? session;
  final EvoPaceMonthStats monthStats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final splits = session?.splits ?? const <RunSplit>[];
    final rows = splits.isNotEmpty
        ? splits.take(3).map((s) => ('${s.km}', '${StridioFormat.pace(s.paceSecondsPerKm)} /km', true)).toList()
        : [
            ('1', '${StridioFormat.distanceKm(monthStats.distanceMeters)} km mo', false),
            ('2', '${StridioFormat.steps(monthStats.steps)} steps', false),
            ('3', '${monthStats.caloriesBurned} kcal', false),
          ];

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Workout Analysis',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                splits.isNotEmpty ? 'LAPS' : 'MONTH OVERVIEW',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.mutedText,
                      fontSize: 9.5,
                      letterSpacing: 0.7,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              ...List.generate(rows.length, (i) {
                final (idx, val, isLap) = rows[i];
                final barColor = i == 0
                    ? colors.accent
                    : i == 1
                        ? const Color(0xFF38BDF8)
                        : colors.mutedText;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.elevatedSurface.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(6),
                      border: Border(
                        left: BorderSide(color: barColor, width: 3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          isLap ? idx : '•',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.mutedText,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            val,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: colors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bento Box 3 (Row 1 Right): Lightweight Canvas Route Flyover (zero map tile lag!)
class _RouteFlyoverBox extends StatelessWidget {
  const _RouteFlyoverBox({
    required this.session,
    required this.onTap,
  });

  final RunModel? session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final pts = session?.routePoints ?? const <RunPoint>[];

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 146),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors.isDark
                    ? const [Color(0xFF17221B), Color(0xFF101316)]
                    : [
                        colors.elevatedSurface,
                        colors.surface,
                      ],
              ),
            ),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _MiniRouteFlyoverPainter(
                        points: pts,
                        routeColor: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                        gridColor: colors.isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : colors.border.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Route Flyover',
                        style:
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pts.length >= 2
                            ? '${StridioFormat.distanceKm(session!.distanceMeters)} km trace'
                            : 'GPS path preview',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                      const Spacer(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                          color: colors.mutedText,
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
    );
  }
}

class _MiniRouteFlyoverPainter extends CustomPainter {
  const _MiniRouteFlyoverPainter({
    required this.points,
    required this.routeColor,
    required this.gridColor,
  });

  final List<RunPoint> points;
  final Color routeColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 1; i < 5; i++) {
      final y = size.height * (i / 5);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (int i = 1; i < 4; i++) {
      final x = size.width * (i / 4);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    final pts = <Offset>[];
    if (points.length >= 2) {
      double minLat = points.first.lat;
      double maxLat = points.first.lat;
      double minLng = points.first.lng;
      double maxLng = points.first.lng;
      for (final p in points) {
        if (p.lat < minLat) minLat = p.lat;
        if (p.lat > maxLat) maxLat = p.lat;
        if (p.lng < minLng) minLng = p.lng;
        if (p.lng > maxLng) maxLng = p.lng;
      }
      final latSpan = math.max(maxLat - minLat, 1e-5);
      final lngSpan = math.max(maxLng - minLng, 1e-5);
      final padX = size.width * 0.16;
      final padTop = size.height * 0.36;
      final padBottom = size.height * 0.16;
      final drawW = size.width - padX * 2;
      final drawH = size.height - padTop - padBottom;
      for (final p in points) {
        final nx = (p.lng - minLng) / lngSpan;
        final ny = 1.0 - ((p.lat - minLat) / latSpan);
        pts.add(Offset(padX + nx * drawW, padTop + ny * drawH));
      }
    } else {
      pts.addAll([
        Offset(size.width * 0.16, size.height * 0.78),
        Offset(size.width * 0.34, size.height * 0.62),
        Offset(size.width * 0.48, size.height * 0.70),
        Offset(size.width * 0.68, size.height * 0.48),
        Offset(size.width * 0.84, size.height * 0.56),
      ]);
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(pts.last, 4, Paint()..color = Colors.white);
    canvas.drawCircle(pts.last, 2.5, Paint()..color = routeColor);
  }

  @override
  bool shouldRepaint(covariant _MiniRouteFlyoverPainter old) =>
      old.points.length != points.length || old.routeColor != routeColor;
}

/// Bento Box 4 (Row 2 Left): Best Efforts with #1 Gold & #2 Silver medals
class _BestEffortsBox extends StatelessWidget {
  const _BestEffortsBox({
    required this.records,
    required this.onTap,
  });

  final EvoPaceRecords records;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final bestDist = records.bestRunDistanceMeters;
    final secondValue = records.secondBestRunDistanceMeters > 0
        ? '${StridioFormat.distanceKm(records.secondBestRunDistanceMeters)} km PR'
        : '${StridioFormat.steps(records.bestDaySteps)} steps';
    final secondSub = records.secondBestRunDistanceMeters > 0
        ? (records.secondBestRunLocalDate ?? '2nd Best Run')
        : (records.bestDayStepsLocalDate ?? 'Best Day Steps');

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Best Efforts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              _MedalEffortRow(
                medalColor: const Color(0xFFFACC15),
                rankText: '1',
                title: bestDist > 0
                    ? '${StridioFormat.distanceKm(bestDist)} km PR'
                    : 'No runs yet',
                sub: records.bestRunLocalDate ?? 'Start 1st run',
              ),
              const SizedBox(height: 10),
              _MedalEffortRow(
                medalColor: const Color(0xFF94A3B8),
                rankText: '2',
                title: secondValue,
                sub: secondSub,
              ),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: colors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MedalEffortRow extends StatelessWidget {
  const _MedalEffortRow({
    required this.medalColor,
    required this.rankText,
    required this.title,
    required this.sub,
  });

  final Color medalColor;
  final String rankText;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                medalColor,
                medalColor.withValues(alpha: 0.65),
              ],
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            rankText,
            style: const TextStyle(
              color: Color(0xFF141417),
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.mutedText,
                      fontSize: 10.5,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bento Box 5 (Row 2 Right): 10 Badges & Milestones preview card
class _BadgesSummaryBox extends StatelessWidget {
  const _BadgesSummaryBox({
    required this.badges,
    required this.unlockedCount,
    required this.onTap,
  });

  final List<EvoBadgeProgress> badges;
  final int unlockedCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final unlockedBadges = badges.where((b) => b.unlocked).toList();
    final lockedBadges = badges.where((b) => !b.unlocked).toList();
    final preview = [
      ...unlockedBadges.take(2),
      ...lockedBadges,
    ].take(2).toList();

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Badges & Goals',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              for (int i = 0; i < preview.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    EvoShieldBadge(
                      definition: preview[i].definition,
                      unlocked: preview[i].unlocked,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preview[i].definition.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            preview[i].progressLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: preview[i].unlocked
                                      ? colors.success
                                      : colors.mutedText,
                                  fontSize: 10.5,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              const Spacer(),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$unlockedCount/${badges.length} Earned',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.isDark
                                ? EvolioColors.limeGreen
                                : colors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: colors.mutedText,
                  ),
                ],
              ),
            ],
          ),
        ),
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
