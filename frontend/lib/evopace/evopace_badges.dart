import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/evo_brand_marks.dart';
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
    required this.category,
    required this.rarity,
    required this.coachingTip,
    required this.xpPoints,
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
  final String category;
  final String rarity;
  final String coachingTip;
  final int xpPoints;
}

class EvoBadgeProgress {
  const EvoBadgeProgress({
    required this.definition,
    required this.unlocked,
    required this.progress,
    required this.progressLabel,
    required this.targetSummary,
    required this.currentSummary,
    required this.remainingSummary,
  });

  final EvoBadgeDefinition definition;
  final bool unlocked;
  final double progress;
  final String progressLabel;
  final String targetSummary;
  final String currentSummary;
  final String remainingSummary;
}

const List<EvoBadgeDefinition> evoBadgeCatalog = [
  EvoBadgeDefinition(
    id: 'starter_3k',
    code: '3K',
    title: '3K Ignition',
    subtitle: 'Hold a clean outdoor running stride for 3.0 km in a single session.',
    requirementText: 'Run 3.0 km in a single session',
    primaryColor: Color(0xFF16A34A),
    secondaryColor: Color(0xFF4ADE80),
    tagText: 'Single Run',
    featured: false,
    category: 'Single Run',
    rarity: 'Common',
    coachingTip: 'Keep an easy conversational breathing rhythm for the first 1.5 km before opening your stride.',
    xpPoints: 100,
  ),
  EvoBadgeDefinition(
    id: 'finisher_5k',
    code: '5K',
    title: '5K Finisher',
    subtitle: 'Push through fatigue and lock in a verified 5.0 km single GPS run.',
    requirementText: 'Complete a 5.0 km single run',
    primaryColor: Color(0xFFD97706),
    secondaryColor: Color(0xFFFACC15),
    tagText: 'Benchmark',
    featured: true,
    category: 'Single Run',
    rarity: 'Common',
    coachingTip: 'Hydrate 30 minutes pre-run and pace km 1–3 slightly slower than your finish km.',
    xpPoints: 150,
  ),
  EvoBadgeDefinition(
    id: 'grinder_10k',
    code: '10K',
    title: '10K Grinder',
    subtitle: 'Double-digit endurance forged with consistent splits across 10 km.',
    requirementText: 'Complete a 10.0 km single run',
    primaryColor: Color(0xFF2563EB),
    secondaryColor: Color(0xFF60A5FA),
    tagText: 'Endurance',
    featured: false,
    category: 'Single Run',
    rarity: 'Rare',
    coachingTip: 'Lock your cadence around 168–176 spm after km 5 so posture stays tall as legs tire.',
    xpPoints: 300,
  ),
  EvoBadgeDefinition(
    id: 'trail_15k',
    code: '15K',
    title: '15K Long Haul',
    subtitle: 'Sustained aerobic grit across 15.0 continuous kilometers outdoors.',
    requirementText: 'Run 15.0 km in a single session',
    primaryColor: Color(0xFF0D9488),
    secondaryColor: Color(0xFF5EEAD4),
    tagText: 'Aerobic',
    featured: false,
    category: 'Single Run',
    rarity: 'Rare',
    coachingTip: 'Build up gradually from 10 km long runs by adding 1.5–2 km each week.',
    xpPoints: 450,
  ),
  EvoBadgeDefinition(
    id: 'half_21k',
    code: '21K',
    title: 'Half Marathoner',
    subtitle: 'Conquer all 21.1 kilometers in one unbroken endurance effort.',
    requirementText: 'Complete a 21.1 km single run',
    primaryColor: Color(0xFFBE123C),
    secondaryColor: Color(0xFFFB7185),
    tagText: 'Half Marathon',
    featured: true,
    category: 'Single Run',
    rarity: 'Epic',
    coachingTip: 'Take water or electrolytes around 45 minutes in and break the distance into three 7 km blocks.',
    xpPoints: 750,
  ),
  EvoBadgeDefinition(
    id: 'marathon_42k',
    code: '42K',
    title: 'Marathon Titan',
    subtitle: 'The crown of road running: complete a full 42.2 km marathon run.',
    requirementText: 'Complete a 42.2 km single run',
    primaryColor: Color(0xFF9333EA),
    secondaryColor: Color(0xFFE879F9),
    tagText: 'Apex Endurance',
    featured: true,
    category: 'Single Run',
    rarity: 'Mythic',
    coachingTip: 'Respect race fuel every 35–40 minutes and hold steady aerobic effort through km 32.',
    xpPoints: 1500,
  ),
  EvoBadgeDefinition(
    id: 'road_50k',
    code: '50K',
    title: '50K Road Builder',
    subtitle: 'Build a serious mileage foundation with 50 km logged across sessions.',
    requirementText: 'Accumulate 50.0 km total run distance',
    primaryColor: Color(0xFF0284C7),
    secondaryColor: Color(0xFF38BDF8),
    tagText: 'Volume',
    featured: false,
    category: 'Distance',
    rarity: 'Common',
    coachingTip: 'Stack three 4–6 km runs each week and 50 km comes fast without injury risk.',
    xpPoints: 200,
  ),
  EvoBadgeDefinition(
    id: 'century_100k',
    code: '100K',
    title: '100K Centurion',
    subtitle: 'Cross triple-digit cumulative GPS running mileage on EvoPace.',
    requirementText: 'Accumulate 100.0 km total run distance',
    primaryColor: Color(0xFF4F46E5),
    secondaryColor: Color(0xFF818CF8),
    tagText: 'Centurion',
    featured: false,
    category: 'Distance',
    rarity: 'Rare',
    coachingTip: 'Log every easy shakeout and tempo session — volume compounds week over week.',
    xpPoints: 400,
  ),
  EvoBadgeDefinition(
    id: 'ultra_250k',
    code: '250K',
    title: '250K Ultra',
    subtitle: 'Quarter-thousand kilometers proving true seasonal commitment.',
    requirementText: 'Accumulate 250.0 km total run distance',
    primaryColor: Color(0xFFB45309),
    secondaryColor: Color(0xFFFBBF24),
    tagText: 'Quarter Grand',
    featured: false,
    category: 'Distance',
    rarity: 'Epic',
    coachingTip: 'Alternate easy recovery days with progressive weekend long runs to sustain 25+ km weekly.',
    xpPoints: 700,
  ),
  EvoBadgeDefinition(
    id: 'apex_500k',
    code: '500K',
    title: '500K Legend',
    subtitle: 'Half a thousand kilometers tracked under verified GPS anti-cheat.',
    requirementText: 'Accumulate 500.0 km lifetime distance',
    primaryColor: Color(0xFFDC2626),
    secondaryColor: Color(0xFFF97316),
    tagText: 'Hall of Fame',
    featured: true,
    category: 'Distance',
    rarity: 'Mythic',
    coachingTip: 'Consistency over intensity wins 500 km — rotate running shoes every 400+ km.',
    xpPoints: 1200,
  ),
  EvoBadgeDefinition(
    id: 'sub530_pacer',
    code: '5:30',
    title: 'Sub-5:30 Pacer',
    subtitle: 'Hold an athletic sub-5:30 /km split pace across at least 3.0 km.',
    requirementText: 'Pace <= 5:30 /km on a 3.0+ km run',
    primaryColor: Color(0xFF7C3AED),
    secondaryColor: Color(0xFFC084FC),
    tagText: 'Tempo',
    featured: false,
    category: 'Speed',
    rarity: 'Rare',
    coachingTip: 'Warm up 1 km easy, then run negative splits pushing harder on the final kilometer.',
    xpPoints: 350,
  ),
  EvoBadgeDefinition(
    id: 'sub430_bolt',
    code: '4:30',
    title: 'Sub-4:30 Bolt',
    subtitle: 'Blistering race-level speed: sustain <= 4:30 /km over 5.0+ km.',
    requirementText: 'Pace <= 4:30 /km on a 5.0+ km run',
    primaryColor: Color(0xFFE11D48),
    secondaryColor: Color(0xFFFB7185),
    tagText: 'Elite Speed',
    featured: true,
    category: 'Speed',
    rarity: 'Mythic',
    coachingTip: 'Add 400m track intervals once weekly so 4:30 /km feels smooth and controlled.',
    xpPoints: 1000,
  ),
  EvoBadgeDefinition(
    id: 'step_10k',
    code: '10S',
    title: '10K Stepper',
    subtitle: 'Stay relentlessly active and clear 10,000 steps in one full day.',
    requirementText: 'Hit 10,000+ steps in a single day',
    primaryColor: Color(0xFF0891B2),
    secondaryColor: Color(0xFF22D3EE),
    tagText: 'Daily Base',
    featured: false,
    category: 'Daily Steps',
    rarity: 'Common',
    coachingTip: 'Combine a short morning run with post-meal 10-minute walks to cross 10K effortlessly.',
    xpPoints: 120,
  ),
  EvoBadgeDefinition(
    id: 'step_15k',
    code: '15S',
    title: '15K March',
    subtitle: 'Elevate daily movement and hit 15,000+ steps before midnight.',
    requirementText: 'Hit 15,000+ steps in a single day',
    primaryColor: Color(0xFF0F766E),
    secondaryColor: Color(0xFF2DD4BF),
    tagText: 'High Output',
    featured: false,
    category: 'Daily Steps',
    rarity: 'Rare',
    coachingTip: 'Take calls walking and pair an evening 5 km run with your daytime routine.',
    xpPoints: 260,
  ),
  EvoBadgeDefinition(
    id: 'step_25k',
    code: '25S',
    title: '25K Step Storm',
    subtitle: 'Unstoppable footwork — cross 25,000 steps inside a single day.',
    requirementText: 'Hit 25,000+ steps in a single day',
    primaryColor: Color(0xFF6D28D9),
    secondaryColor: Color(0xFFA78BFA),
    tagText: 'Extreme Day',
    featured: false,
    category: 'Daily Steps',
    rarity: 'Epic',
    coachingTip: 'An 8–10 km morning run plus full active errands pushes daily volume past 25,000.',
    xpPoints: 550,
  ),
  EvoBadgeDefinition(
    id: 'runs_15',
    code: '15R',
    title: '15 Run Discipline',
    subtitle: 'Build a real runner identity with 15 completed outdoor sessions.',
    requirementText: 'Finish 15 tracked GPS runs',
    primaryColor: Color(0xFF65A30D),
    secondaryColor: Color(0xFFC6F135),
    tagText: 'Habit Lock',
    featured: false,
    category: 'Consistency',
    rarity: 'Common',
    coachingTip: 'Schedule 3 fixed run days per week in Evolio Tasks so weather never breaks momentum.',
    xpPoints: 220,
  ),
  EvoBadgeDefinition(
    id: 'runs_50',
    code: '50R',
    title: '50 Run Iron',
    subtitle: 'Half a century of laced shoes, grit, and tracked GPS telemetry.',
    requirementText: 'Finish 50 tracked GPS runs',
    primaryColor: Color(0xFFC2410C),
    secondaryColor: Color(0xFFFB923C),
    tagText: 'Veteran',
    featured: false,
    category: 'Consistency',
    rarity: 'Epic',
    coachingTip: 'Treat short 3 km recovery runs just as proudly as long efforts — every start counts.',
    xpPoints: 650,
  ),
  EvoBadgeDefinition(
    id: 'iron_21d',
    code: '21D',
    title: '21-Day Steel',
    subtitle: 'Show up across 21 active days completing habits or tracked meals.',
    requirementText: 'Complete tasks on 21 active days',
    primaryColor: Color(0xFF84CC16),
    secondaryColor: Color(0xFFC6F135),
    tagText: 'Streak Steel',
    featured: false,
    category: 'Consistency',
    rarity: 'Rare',
    coachingTip: 'Set an evening reminder in Notification Settings to close remaining habits before bed.',
    xpPoints: 380,
  ),
  EvoBadgeDefinition(
    id: 'burn_10k',
    code: '10KC',
    title: '10,000 kcal Furnace',
    subtitle: 'Torch 10,000 cumulative active calories through outdoor sessions.',
    requirementText: 'Burn 10,000+ kcal across runs',
    primaryColor: Color(0xFFEA580C),
    secondaryColor: Color(0xFFFDE047),
    tagText: 'Metabolic',
    featured: false,
    category: 'Burn',
    rarity: 'Epic',
    coachingTip: 'Steady 40–60 minute aerobic runs burn deep fat calories without burning out joints.',
    xpPoints: 600,
  ),
  EvoBadgeDefinition(
    id: 'hybrid_elite',
    code: 'EVO',
    title: 'Hybrid Elite',
    subtitle: 'Master full-spectrum wellness: 25+ runs & 60+ completed daily tasks.',
    requirementText: 'Finish 25 runs & 60 daily tasks',
    primaryColor: Color(0xFF15803D),
    secondaryColor: Color(0xFFC6F135),
    tagText: 'Supreme',
    featured: true,
    category: 'Hybrid',
    rarity: 'Mythic',
    coachingTip: 'Balance outdoor mileage, daily protein targets in EvoBite, and iron habit discipline.',
    xpPoints: 1400,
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
  final tasksDone = life.totalCompletedTasks;
  final totalCal = math.max(life.totalCalories, dash.monthStats.caloriesBurned);

  EvoBadgeProgress distSingle(EvoBadgeDefinition def, int targetMeters) {
    final p = (bestDist / targetMeters).clamp(0.0, 1.0);
    final unlocked = bestDist >= targetMeters;
    final targetKm = (targetMeters / 1000).toStringAsFixed(1);
    final remKm = math.max(0, targetMeters - bestDist) / 1000.0;
    return EvoBadgeProgress(
      definition: def,
      unlocked: unlocked,
      progress: p,
      progressLabel: unlocked
          ? 'Best: ${StridioFormat.distanceKm(bestDist)} km'
          : '${StridioFormat.distanceKm(bestDist)} / $targetKm km',
      targetSummary: '$targetKm km run',
      currentSummary: '${StridioFormat.distanceKm(bestDist)} km best',
      remainingSummary: unlocked ? 'Completed' : '${remKm.toStringAsFixed(2)} km needed',
    );
  }

  EvoBadgeProgress distCumulative(EvoBadgeDefinition def, int targetMeters) {
    final p = (totalDist / targetMeters).clamp(0.0, 1.0);
    final unlocked = totalDist >= targetMeters;
    final targetKm = (targetMeters / 1000).toStringAsFixed(0);
    final remKm = math.max(0, targetMeters - totalDist) / 1000.0;
    return EvoBadgeProgress(
      definition: def,
      unlocked: unlocked,
      progress: p,
      progressLabel: unlocked
          ? '${StridioFormat.distanceKm(totalDist)} km logged'
          : '${StridioFormat.distanceKm(totalDist)} / $targetKm km',
      targetSummary: '$targetKm km total',
      currentSummary: '${StridioFormat.distanceKm(totalDist)} km',
      remainingSummary: unlocked ? 'Completed' : '${remKm.toStringAsFixed(1)} km left',
    );
  }

  EvoBadgeProgress stepsGoal(EvoBadgeDefinition def, int targetSteps) {
    final p = (bestSteps / targetSteps).clamp(0.0, 1.0);
    final unlocked = bestSteps >= targetSteps;
    final rem = math.max(0, targetSteps - bestSteps);
    return EvoBadgeProgress(
      definition: def,
      unlocked: unlocked,
      progress: p,
      progressLabel: unlocked
          ? '${StridioFormat.steps(bestSteps)} best day'
          : '${StridioFormat.steps(bestSteps)} / ${StridioFormat.steps(targetSteps)} steps',
      targetSummary: '${StridioFormat.steps(targetSteps)} steps/day',
      currentSummary: '${StridioFormat.steps(bestSteps)} best',
      remainingSummary: unlocked ? 'Completed' : '${StridioFormat.steps(rem)} steps short',
    );
  }

  EvoBadgeProgress speedGoal(
    EvoBadgeDefinition def, {
    required int targetPaceSec,
    required int minDistMeters,
  }) {
    final hasDistance = bestDist >= minDistMeters;
    final qualified = hasDistance && bestPace > 0 && bestPace <= targetPaceSec;
    final double p = qualified
        ? 1.0
        : (hasDistance && bestPace > 0)
            ? (targetPaceSec / math.max(bestPace, targetPaceSec)).clamp(0.2, 0.95)
            : (bestDist / minDistMeters * 0.45).clamp(0.0, 0.45);
    final targetMin = StridioFormat.pace(targetPaceSec);
    return EvoBadgeProgress(
      definition: def,
      unlocked: qualified,
      progress: p,
      progressLabel: qualified
          ? 'Fastest ${StridioFormat.pace(bestPace)} /km'
          : (bestPace > 0
              ? 'Best ${StridioFormat.pace(bestPace)} /km'
              : 'Target <= $targetMin /km'),
      targetSummary: '<= $targetMin /km (${(minDistMeters / 1000).toStringAsFixed(0)}+ km)',
      currentSummary: bestPace > 0 ? '${StridioFormat.pace(bestPace)} /km' : 'No split yet',
      remainingSummary: qualified
          ? 'Completed'
          : (!hasDistance
              ? 'Need ${(minDistMeters / 1000).toStringAsFixed(0)} km single run'
              : 'Shave ${math.max(1, bestPace - targetPaceSec)}s/km'),
    );
  }

  return evoBadgeCatalog.map((def) {
    switch (def.id) {
      case 'starter_3k':
        return distSingle(def, 3000);
      case 'finisher_5k':
        return distSingle(def, 5000);
      case 'grinder_10k':
        return distSingle(def, 10000);
      case 'trail_15k':
        return distSingle(def, 15000);
      case 'half_21k':
        return distSingle(def, 21100);
      case 'marathon_42k':
        return distSingle(def, 42200);
      case 'road_50k':
        return distCumulative(def, 50000);
      case 'century_100k':
        return distCumulative(def, 100000);
      case 'ultra_250k':
        return distCumulative(def, 250000);
      case 'apex_500k':
        return distCumulative(def, 500000);
      case 'sub530_pacer':
        return speedGoal(def, targetPaceSec: 330, minDistMeters: 3000);
      case 'sub430_bolt':
        return speedGoal(def, targetPaceSec: 270, minDistMeters: 5000);
      case 'step_10k':
        return stepsGoal(def, 10000);
      case 'step_15k':
        return stepsGoal(def, 15000);
      case 'step_25k':
        return stepsGoal(def, 25000);
      case 'runs_15':
        final p15 = (totalRuns / 15.0).clamp(0.0, 1.0);
        final u15 = totalRuns >= 15;
        return EvoBadgeProgress(
          definition: def,
          unlocked: u15,
          progress: p15,
          progressLabel: u15 ? '$totalRuns runs logged' : '$totalRuns / 15 runs',
          targetSummary: '15 GPS runs',
          currentSummary: '$totalRuns runs',
          remainingSummary: u15 ? 'Completed' : '${15 - totalRuns} runs left',
        );
      case 'runs_50':
        final p50 = (totalRuns / 50.0).clamp(0.0, 1.0);
        final u50 = totalRuns >= 50;
        return EvoBadgeProgress(
          definition: def,
          unlocked: u50,
          progress: p50,
          progressLabel: u50 ? '$totalRuns runs logged' : '$totalRuns / 50 runs',
          targetSummary: '50 GPS runs',
          currentSummary: '$totalRuns runs',
          remainingSummary: u50 ? 'Completed' : '${50 - totalRuns} runs left',
        );
      case 'iron_21d':
        final pDays = (activeDays / 21.0).clamp(0.0, 1.0);
        final uDays = activeDays >= 21;
        return EvoBadgeProgress(
          definition: def,
          unlocked: uDays,
          progress: pDays,
          progressLabel: uDays ? '$activeDays active days' : '$activeDays / 21 days',
          targetSummary: '21 active days',
          currentSummary: '$activeDays days',
          remainingSummary: uDays ? 'Completed' : '${21 - activeDays} days left',
        );
      case 'burn_10k':
        final pCal = (totalCal / 10000.0).clamp(0.0, 1.0);
        final uCal = totalCal >= 10000;
        return EvoBadgeProgress(
          definition: def,
          unlocked: uCal,
          progress: pCal,
          progressLabel: uCal ? '$totalCal kcal burned' : '$totalCal / 10,000 kcal',
          targetSummary: '10,000 kcal',
          currentSummary: '$totalCal kcal',
          remainingSummary: uCal ? 'Completed' : '${10000 - totalCal} kcal left',
        );
      case 'hybrid_elite':
      default:
        final runRatio = (totalRuns / 25.0).clamp(0.0, 1.0);
        final taskRatio = (tasksDone / 60.0).clamp(0.0, 1.0);
        final done = totalRuns >= 25 && tasksDone >= 60;
        return EvoBadgeProgress(
          definition: def,
          unlocked: done,
          progress: ((runRatio + taskRatio) / 2.0).clamp(0.0, 1.0),
          progressLabel: done
              ? '$totalRuns runs · $tasksDone tasks'
              : '$totalRuns/25 runs · $tasksDone/60 tasks',
          targetSummary: '25 runs + 60 tasks',
          currentSummary: '$totalRuns runs · $tasksDone tasks',
          remainingSummary: done
              ? 'Completed'
              : '${math.max(0, 25 - totalRuns)} runs · ${math.max(0, 60 - tasksDone)} tasks left',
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
                        ? size * 0.22
                        : size * 0.29,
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
                          primary: false,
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
                                        '20 Athletic Milestones',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Challenging endurance, pace & discipline shields earned automatically.',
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
                                          color: Colors.black,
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
    final rarityColor = switch (def.rarity) {
      'Mythic' => const Color(0xFFE879F9),
      'Epic' => const Color(0xFFFB923C),
      'Rare' => const Color(0xFF60A5FA),
      _ => colors.secondaryText,
    };

    AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: def.title,
        maxHeightFactor: 0.74,
        child: Column(
          children: [
            // Hero badge stage with scalloped XP seal & radial glow
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.0,
                  colors: [
                    (badge.unlocked ? def.primaryColor : colors.accent)
                        .withValues(alpha: 0.22),
                    colors.elevatedSurface.withValues(alpha: 0.75),
                  ],
                ),
                border: Border.all(
                  color: badge.unlocked
                      ? def.secondaryColor.withValues(alpha: 0.48)
                      : colors.border,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    right: 4,
                    top: 0,
                    child: ScallopedSavingsSeal(
                      size: 46,
                      topLabel: 'XP',
                      headline: '+${def.xpPoints}',
                      bottomLabel: '',
                      gradientColors: badge.unlocked
                          ? [def.secondaryColor, def.primaryColor]
                          : const [Color(0xFF33363F), Color(0xFF1F2127)],
                      textColor: badge.unlocked
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  Column(
                    children: [
                      EvoShieldBadge(
                        definition: def,
                        unlocked: badge.unlocked,
                        size: 92,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badge.unlocked
                                  ? EvolioColors.limeGreen
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: badge.unlocked
                                    ? EvolioColors.limeGreen
                                    : colors.border,
                              ),
                            ),
                            child: Text(
                              badge.unlocked ? 'UNLOCKED' : 'IN PROGRESS',
                              style:
                                  Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                        color: badge.unlocked
                                            ? Colors.black
                                            : colors.secondaryText,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.7,
                                      ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: rarityColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: rarityColor.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              '${def.rarity.toUpperCase()} · ${def.category.toUpperCase()}',
                              style:
                                  Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                        color: rarityColor,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                      ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              def.subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 14),

            // Progress & Target/Current/Remaining Breakdown Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          def.requirementText,
                          style:
                              Theme.of(ctx).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(badge.progress * 100).round()}%',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              color: badge.unlocked
                                  ? EvolioColors.limeGreen
                                  : colors.accent,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: badge.progress,
                      minHeight: 8,
                      backgroundColor: colors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        badge.unlocked ? def.secondaryColor : colors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _BadgeStatTile(
                          label: 'TARGET',
                          value: badge.targetSummary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _BadgeStatTile(
                          label: 'CURRENT',
                          value: badge.currentSummary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _BadgeStatTile(
                          label: 'STATUS',
                          value: badge.remainingSummary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Coach Tip Card using reference stacked tilted icon tile
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: -0.16,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: def.primaryColor.withValues(alpha: 0.28),
                            ),
                          ),
                        ),
                        Transform.rotate(
                          angle: 0.08,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: LinearGradient(
                                colors: [def.secondaryColor, def.primaryColor],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.flame,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'COACH STRATEGY',
                          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                color: def.secondaryColor,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          def.coachingTip,
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                color: colors.secondaryText,
                                height: 1.38,
                              ),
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

class _BadgeStatTile extends StatelessWidget {
  const _BadgeStatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.mutedText,
                  fontSize: 9.5,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.primaryText,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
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
        badge.unlocked ? EvolioColors.limeGreen : def.primaryColor;
    final topChipTextColor = badge.unlocked ? Colors.black : Colors.white;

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
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      def.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  Text(
                                    def.rarity,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.mutedText,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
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
                  style: TextStyle(
                    color: topChipTextColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
