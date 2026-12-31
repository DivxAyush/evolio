import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/state_widgets.dart';
import 'evopace_model.dart';
import 'evopace_provider.dart';

class EvoBadgeDefinition {
  const EvoBadgeDefinition({
    required this.id,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.requirementText,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tagText,
    required this.featured,
  });

  final String id;
  final String code;
  final String title;
  final String subtitle;
  final String requirementText;
  final Color primaryColor;
  final Color secondaryColor;
  final String tagText;
  final bool featured;
}

class EvoBadgeProgress {
  const EvoBadgeProgress({
    required this.definition,
    required this.unlocked,
    required this.progress,
    required this.progressLabel,
  });

  final EvoBadgeDefinition definition;
  final bool unlocked;
  final double progress;
  final String progressLabel;
}

const List<EvoBadgeDefinition> evoBadgeCatalog = [
  EvoBadgeDefinition(
    id: 'first_stride',
    code: '1ST',
    title: 'First Stride',
    subtitle: 'Track and finish your very first outdoor GPS run on EvoPace.',
    requirementText: 'Complete 1 tracked run',
    primaryColor: Color(0xFFEF4444),
    secondaryColor: Color(0xFFF97316),
    tagText: 'Starter',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'dash_1k',
    code: '1K',
    title: '1K Dash',
    subtitle: 'Lock in a solid 1.0 km single run with live pace tracking.',
    requirementText: 'Run 1.0 km in a single session',
    primaryColor: Color(0xFF22C55E),
    secondaryColor: Color(0xFF4ADE80),
    tagText: 'Start Running',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'finisher_5k',
    code: '5K',
    title: '5K Finisher',
    subtitle: 'Push your endurance and conquer a complete 5.0 km distance.',
    requirementText: 'Complete a 5.0 km single run',
    primaryColor: Color(0xFFD97706),
    secondaryColor: Color(0xFFFACC15),
    tagText: 'Popular',
    featured: true,
  ),
  EvoBadgeDefinition(
    id: 'titan_10k',
    code: '10K',
    title: '10K Titan',
    subtitle: 'Double-digit distance mastery built through steady splits.',
    requirementText: 'Complete a 10.0 km single run',
    primaryColor: Color(0xFF2563EB),
    secondaryColor: Color(0xFF60A5FA),
    tagText: 'Endurance',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'half_marathon_21k',
    code: '21K',
    title: 'Road Legend',
    subtitle: 'Accumulate a full 21.1 km total running distance across runs.',
    requirementText: 'Reach 21.1 km total distance',
    primaryColor: Color(0xFFBE123C),
    secondaryColor: Color(0xFFFB7185),
    tagText: 'Milestone',
    featured: true,
  ),
  EvoBadgeDefinition(
    id: 'step_storm_8k',
    code: '8K',
    title: 'Step Storm',
    subtitle: 'Stay active all day and cross 8,000+ steps in a single day.',
    requirementText: 'Hit 8,000 steps in one day',
    primaryColor: Color(0xFF0891B2),
    secondaryColor: Color(0xFF22D3EE),
    tagText: 'Daily Goal',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'iron_streak_7d',
    code: '7D',
    title: 'Iron Streak',
    subtitle: 'Show up across 7 active days finishing daily habits or meals.',
    requirementText: 'Complete tasks on 7 active days',
    primaryColor: Color(0xFF84CC16),
    secondaryColor: Color(0xFFC6F135),
    tagText: 'Consistency',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'sub6_racer',
    code: '6:00',
    title: 'Sub-6 Racer',
    subtitle: 'Clock an athletic pace faster than 6:00 /km on a 1+ km run.',
    requirementText: 'Best pace under 6:00 /km (min 1 km)',
    primaryColor: Color(0xFF7C3AED),
    secondaryColor: Color(0xFFC084FC),
    tagText: 'Speed',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'squad_leader',
    code: 'PACK',
    title: 'Squad Leader',
    subtitle: 'Create or join an EvoPace group and compete on live ranks.',
    requirementText: 'Join or create 1 EvoPace group',
    primaryColor: Color(0xFF4F46E5),
    secondaryColor: Color(0xFF38BDF8),
    tagText: 'Social',
    featured: false,
  ),
  EvoBadgeDefinition(
    id: 'dual_athlete',
    code: 'EVO',
    title: 'Dual Athlete',
    subtitle: 'Master both movement and routine: 5+ runs & 10+ tasks done.',
    requirementText: 'Finish 5 runs & 10 daily tasks',
    primaryColor: Color(0xFFEA580C),
    secondaryColor: Color(0xFFFDE047),
    tagText: 'All-Rounder',
    featured: false,
  ),
];

List<EvoBadgeProgress> evaluateEvoBadges(EvoPaceDashboardModel dash) {
  final life = dash.lifetimeStats;
  final pr = dash.personalRecords;
  final totalRuns = math.max(life.totalRuns, dash.monthStats.runsCount);
  final totalDist = math.max(
    life.totalDistanceMeters,
    math.max(dash.monthStats.distanceMeters, pr.bestRunDistanceMeters),
  );
  final bestDist = math.max(
    pr.bestRunDistanceMeters,
    dash.dayStats.sessions.fold<int>(
      0,
      (prev, s) => math.max(prev, s.distanceMeters),
    ),
  );
  final bestSteps = math.max(pr.bestDaySteps, dash.dayStats.steps);
  final bestPace = pr.bestPaceSecondsPerKm;
  final activeDays = life.activeTaskDaysCount;
  final groups = life.joinedGroupsCount;
  final tasksDone = life.totalCompletedTasks;

  return evoBadgeCatalog.map((def) {
    switch (def.id) {
      case 'first_stride':
        final done = totalRuns >= 1;
        return EvoBadgeProgress(
          definition: def,
          unlocked: done,
          progress: done ? 1.0 : 0.0,
          progressLabel: done ? '$totalRuns run logged' : '0 / 1 run',
        );
      case 'dash_1k':
        final p = (bestDist / 1000.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: bestDist >= 1000,
          progress: p,
          progressLabel: bestDist >= 1000
              ? 'Best: ${StridioFormat.distanceKm(bestDist)} km'
              : '${StridioFormat.distanceKm(bestDist)} / 1.00 km',
        );
      case 'finisher_5k':
        final p = (bestDist / 5000.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: bestDist >= 5000,
          progress: p,
          progressLabel: bestDist >= 5000
              ? 'Best: ${StridioFormat.distanceKm(bestDist)} km'
              : '${StridioFormat.distanceKm(bestDist)} / 5.00 km',
        );
      case 'titan_10k':
        final p = (bestDist / 10000.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: bestDist >= 10000,
          progress: p,
          progressLabel: bestDist >= 10000
              ? 'Best: ${StridioFormat.distanceKm(bestDist)} km'
              : '${StridioFormat.distanceKm(bestDist)} / 10.00 km',
        );
      case 'half_marathon_21k':
        final p = (totalDist / 21100.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: totalDist >= 21100,
          progress: p,
          progressLabel: totalDist >= 21100
              ? '${StridioFormat.distanceKm(totalDist)} km total'
              : '${StridioFormat.distanceKm(totalDist)} / 21.10 km',
        );
      case 'step_storm_8k':
        final p = (bestSteps / 8000.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: bestSteps >= 8000,
          progress: p,
          progressLabel: bestSteps >= 8000
              ? '${StridioFormat.steps(bestSteps)} best day'
              : '${StridioFormat.steps(bestSteps)} / 8,000 steps',
        );
      case 'iron_streak_7d':
        final p = (activeDays / 7.0).clamp(0.0, 1.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: activeDays >= 7,
          progress: p,
          progressLabel: activeDays >= 7
              ? '$activeDays active days'
              : '$activeDays / 7 days',
        );
      case 'sub6_racer':
        final qualified = bestDist >= 1000 && bestPace > 0 && bestPace <= 360;
        final double p = qualified
            ? 1.0
            : (bestPace > 0 && bestDist >= 1000)
                ? (360.0 / math.max(bestPace, 360)).clamp(0.2, 0.95)
                : (bestDist > 0 ? 0.15 : 0.0);
        return EvoBadgeProgress(
          definition: def,
          unlocked: qualified,
          progress: p,
          progressLabel: qualified
              ? 'Fastest ${StridioFormat.pace(bestPace)} /km'
              : (bestPace > 0
                  ? 'Best ${StridioFormat.pace(bestPace)} /km'
                  : 'Target < 6:00 /km'),
        );
      case 'squad_leader':
        final done = groups >= 1;
        return EvoBadgeProgress(
          definition: def,
          unlocked: done,
          progress: done ? 1.0 : 0.0,
          progressLabel: done ? '$groups squad joined' : '0 / 1 group',
        );
      case 'dual_athlete':
      default:
        final runRatio = (totalRuns / 5.0).clamp(0.0, 1.0);
        final taskRatio = (tasksDone / 10.0).clamp(0.0, 1.0);
        final done = totalRuns >= 5 && tasksDone >= 10;
        return EvoBadgeProgress(
          definition: def,
          unlocked: done,
          progress: ((runRatio + taskRatio) / 2.0).clamp(0.0, 1.0),
          progressLabel: done
              ? '$totalRuns runs · $tasksDone tasks'
              : '$totalRuns/5 runs · $tasksDone/10 tasks',
        );
    }
  }).toList();
}

/// Shield-crest badge modeled after classic endurance achievement shields:
/// glowing beveled border, dark metallic interior, bold center code & bottom glyph.
class EvoShieldBadge extends StatelessWidget {
  const EvoShieldBadge({
    super.key,
    required this.definition,
    required this.unlocked,
    this.size = 54,
  });

  final EvoBadgeDefinition definition;
  final bool unlocked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final pColor = unlocked
        ? definition.primaryColor
        : colors.mutedText.withValues(alpha: 0.45);
    final sColor = unlocked
        ? definition.secondaryColor
        : colors.mutedText.withValues(alpha: 0.3);

    return SizedBox(
      width: size,
      height: size * 1.12,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size * 1.12),
            painter: _ShieldPainter(
              primary: pColor,
              secondary: sColor,
              unlocked: unlocked,
              surfaceDark: colors.isDark
                  ? const Color(0xFF151519)
                  : const Color(0xFF1E221D),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: size * 0.14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  definition.code,
                  maxLines: 1,
                  style: TextStyle(
                    color: unlocked
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.52),
                    fontSize: definition.code.length >= 4
                        ? size * 0.24
                        : size * 0.30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    height: 1.0,
                  ),
                ),
                SizedBox(height: size * 0.06),
                Icon(
                  unlocked ? LucideIcons.zap : LucideIcons.lock,
                  size: size * 0.18,
                  color: unlocked
                      ? definition.secondaryColor
                      : Colors.white.withValues(alpha: 0.38),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter({
    required this.primary,
    required this.secondary,
    required this.unlocked,
    required this.surfaceDark,
  });

  final Color primary;
  final Color secondary;
  final bool unlocked;
  final Color surfaceDark;

  Path _shieldPath(Size s, double inset) {
    final w = s.width;
    final h = s.height;
    final left = inset;
    final right = w - inset;
    final top = inset;
    final midY = h * 0.58;
    final cx = w / 2;

    return Path()
      ..moveTo(cx, top)
      ..lineTo(right - w * 0.06, top + h * 0.08)
      ..quadraticBezierTo(right, top + h * 0.11, right, top + h * 0.2)
      ..lineTo(right - w * 0.02, midY)
      ..quadraticBezierTo(
        right - w * 0.06,
        h * 0.80,
        cx,
        h - inset,
      )
      ..quadraticBezierTo(
        left + w * 0.06,
        h * 0.80,
        left + w * 0.02,
        midY,
      )
      ..lineTo(left, top + h * 0.2)
      ..quadraticBezierTo(left, top + h * 0.11, left + w * 0.06, top + h * 0.08)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _shieldPath(size, 1.5);
    final inner = _shieldPath(size, size.width * 0.105);

    if (unlocked) {
      canvas.drawShadow(outer, primary.withValues(alpha: 0.55), 7, false);
    }

    final borderPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [secondary, primary],
      ).createShader(Offset.zero & size);
    canvas.drawPath(outer, borderPaint);

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: unlocked
            ? [
                Color.lerp(surfaceDark, primary, 0.24)!,
                surfaceDark,
              ]
            : [
                surfaceDark.withValues(alpha: 0.92),
                const Color(0xFF0E0E12),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(inner, fillPaint);

    final rimHighlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: unlocked ? 0.28 : 0.08);
    canvas.drawPath(inner, rimHighlight);
  }

  @override
  bool shouldRepaint(covariant _ShieldPainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.unlocked != unlocked;
}

class EvoBadgesScreen extends ConsumerWidget {
  const EvoBadgesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(evoPaceDashboardProvider);

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Soft left-side atmospheric light bleed matching reference UI
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-1.12, -0.42),
                        radius: 1.05,
                        colors: [
                          colors.accent.withValues(
                            alpha: colors.isDark ? 0.24 : 0.14,
                          ),
                          colors.accent.withValues(
                            alpha: colors.isDark ? 0.08 : 0.04,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                AppHeader(
                  title: 'EvoPace Badges',
                  onBack: () => context.pop(),
                ),
                Expanded(
                  child: dashAsync.when(
                    skipLoadingOnReload: true,
                    skipLoadingOnRefresh: true,
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: LoadingSkeleton(itemCount: 4),
                    ),
                    error: (_, __) => ErrorState(
                      message: 'Unable to load badge progress.',
                      onRetry: () => ref.invalidate(evoPaceDashboardProvider),
                    ),
                    data: (dash) {
                      final badges = evaluateEvoBadges(dash);
                      final unlockedCount =
                          badges.where((b) => b.unlocked).length;
                      return RefreshIndicator(
                        color: colors.accent,
                        onRefresh: () async {
                          ref.invalidate(evoPaceDashboardProvider);
                          await ref.read(evoPaceDashboardProvider.future);
                        },
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '10 Athletic Milestones',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Earn shield badges automatically from your runs, daily steps, streaks & squad activity.',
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
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$unlockedCount / ${badges.length}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: colors.accentText,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            for (final badge in badges)
                              _BadgeShowcaseCard(
                                badge: badge,
                                onTap: () => _openBadgeDetail(context, badge),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openBadgeDetail(BuildContext context, EvoBadgeProgress badge) {
    final colors = context.evolioColors;
    final def = badge.definition;
    AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: def.title,
        maxHeightFactor: 0.56,
        child: Column(
          children: [
            const SizedBox(height: 8),
            EvoShieldBadge(
              definition: def,
              unlocked: badge.unlocked,
              size: 86,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: badge.unlocked
                    ? def.primaryColor.withValues(alpha: 0.16)
                    : colors.elevatedSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: badge.unlocked
                      ? def.secondaryColor.withValues(alpha: 0.55)
                      : colors.border,
                ),
              ),
              child: Text(
                badge.unlocked ? 'BADGE EARNED' : def.tagText.toUpperCase(),
                style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                      color: badge.unlocked
                          ? def.secondaryColor
                          : colors.secondaryText,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              def.subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        def.requirementText,
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        '${(badge.progress * 100).round()}%',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              color: colors.accent,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: badge.progress,
                      minHeight: 7,
                      backgroundColor: colors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        badge.unlocked ? def.secondaryColor : colors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    badge.progressLabel,
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          color: colors.mutedText,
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

class _BadgeShowcaseCard extends StatelessWidget {
  const _BadgeShowcaseCard({
    required this.badge,
    required this.onTap,
  });

  final EvoBadgeProgress badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final def = badge.definition;
    final showTopChip = badge.unlocked || def.featured;
    final topChipLabel = badge.unlocked ? 'Unlocked' : 'Milestone';
    final topChipColor =
        badge.unlocked ? colors.success : def.primaryColor;

    return Padding(
      padding: EdgeInsets.only(bottom: 14, top: showTopChip ? 8 : 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: badge.unlocked
                        ? def.primaryColor.withValues(alpha: 0.45)
                        : colors.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EvoShieldBadge(
                          definition: def,
                          unlocked: badge.unlocked,
                          size: 50,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                def.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                def.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: colors.secondaryText,
                                      height: 1.35,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: badge.progress,
                        minHeight: 5,
                        backgroundColor: colors.elevatedSurface,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          badge.unlocked ? def.secondaryColor : colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: badge.unlocked
                            ? def.primaryColor.withValues(alpha: 0.14)
                            : colors.elevatedSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: badge.unlocked
                              ? def.secondaryColor.withValues(alpha: 0.5)
                              : colors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            badge.unlocked
                                ? LucideIcons.circleCheck
                                : LucideIcons.target,
                            size: 14,
                            color: badge.unlocked
                                ? def.secondaryColor
                                : colors.secondaryText,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              '${def.requirementText} · ${badge.progressLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: badge.unlocked
                                        ? colors.primaryText
                                        : colors.secondaryText,
                                    fontWeight: FontWeight.w700,
                                  ),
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
          if (showTopChip)
            Positioned(
              top: -9,
              left: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: topChipColor,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  topChipLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
