import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/app_text_fields.dart';
import '../shared/widgets/evolio_permission_prompt.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/pro_upgrade_gate.dart';
import 'evopace_logo.dart';
import 'evopace_map.dart';
import 'evopace_model.dart';
import 'evopace_provider.dart';
import 'evopace_share_card_screen.dart';

class StridioScreen extends ConsumerStatefulWidget {
  const StridioScreen({super.key});

  @override
  ConsumerState<StridioScreen> createState() => _StridioScreenState();
}

class _StridioScreenState extends ConsumerState<StridioScreen> {
  LatLng? _initialCenter;
  bool _starting = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(activeRunProvider.notifier).hydrateFromNative();
      final native = ref.read(stridioNativeServiceProvider);
      final cached = await native.getLastKnownPosition();
      if (mounted && cached != null) {
        setState(() => _initialCenter = LatLng(cached.lat, cached.lng));
      }
      final perm = await native.checkPermissions();
      if (!perm.foregroundGranted && mounted) {
        final localPrefs = ref.read(localPreferencesServiceProvider);
        if (!localPrefs.isPermissionPromptDismissed('location_auto')) {
          final shouldRequest = await EvolioPermissionPrompt.show(
            context,
            kind: EvolioPermissionKind.location,
          );
          if (shouldRequest) {
            await native.requestPermissions();
          } else {
            await localPrefs.setPermissionPromptDismissed(
              'location_auto',
              true,
            );
          }
        }
      }
      final live = await native.getCurrentPosition();
      if (mounted && live != null) {
        setState(() => _initialCenter = LatLng(live.lat, live.lng));
      }
    });
  }

  Future<void> _activateAndStart() async {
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
          'Turn on GPS to start running.',
          actionLabel: 'Turn On',
          onAction: native.openLocationSettings,
        );
        return;
      }

      if (!perm.batteryIgnored) {
        await native.requestIgnoreBatteryOptimization();
      }

      final pos = await native.getLastKnownPosition();
      if (mounted && pos != null) {
        setState(() => _initialCenter = LatLng(pos.lat, pos.lng));
      }

      await ref.read(activeRunProvider.notifier).startRun();
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _finishRun(ActiveRunSnapshot snap) async {
    if (_saving) return;
    final result = await AppBottomSheet.show<({bool save, String title})>(
      context: context,
      builder: (_) => _FinishRunConfirmSheet(snap: snap),
    );

    if (result == null || !result.save || !mounted) return;

    setState(() => _saving = true);
    try {
      final saved = await ref.read(activeRunProvider.notifier).finishAndSaveRun(
            customTitle: result.title,
          );
      if (!mounted) return;
      if (saved == null) {
        EvolioToast.error(context, 'Run too short (<15m) to save.');
      } else {
        setState(() => _saving = false);
        await _showRunCompletedSheet(saved);
      }
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _showRunCompletedSheet(RunModel run) async {
    final colors = context.evolioColors;
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Run Locked In',
        maxHeightFactor: 0.68,
        stickyFooter: Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Calendar',
                icon: LucideIcons.calendarDays,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.pushReplacement('/run/calendar');
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ProDotBadge(
                show: ref
                    .watch(proUnlockProvider)
                    .hasDot(ProFeatureDot.photoFlex),
                top: -3,
                right: 4,
                borderColor: colors.surface,
                child: PrimaryButton(
                  label: 'Took Your Result',
                  icon: LucideIcons.camera,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    RunShareHelper.pickPhotoAndOpen(context, run);
                  },
                ),
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SmartAthleticsLogo(
                  size: 22,
                  color: colors.isDark ? EvolioColors.limeGreen : colors.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${run.title} · ${StridioFormat.distanceKm(run.distanceMeters)} km',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Pace ${StridioFormat.pace(run.avgPaceSecondsPerKm)} /km · Moving ${StridioFormat.duration(run.movingSeconds)} · ${run.caloriesBurned} kcal',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            if (run.routePoints.length >= 2) ...[
              const SizedBox(height: 12),
              StridioRouteMap(
                points: run.routePoints,
                height: 160,
                borderRadius: 16,
                interactive: false,
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.sparkles,
                    size: 16,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tap "Took Your Result" to snap or pick a photo and print your stats & route right on it for WA Status or Insta Story.',
                      style: Theme.of(ctx).textTheme.bodySmall,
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

  Future<void> _discardRun() async {
    await AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Discard active run?',
        message: 'This removes the current unsaved run recording.',
        confirmLabel: 'Discard',
        onConfirm: () async {
          await ref.read(activeRunProvider.notifier).discardRun();
          if (ctx.mounted) Navigator.of(ctx).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final snap = ref.watch(activeRunProvider);
    final summaryAsync = ref.watch(runSummaryProvider);
    final summary = summaryAsync.valueOrNull ?? RunSummaryModel.empty;

    final isRunning = snap.status == StridioRunStatus.running;
    final isPaused = snap.status == StridioRunStatus.paused;
    final isActive = snap.isActive;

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
                  const SizedBox(width: 8),
                  _StatusBadge(
                    isActive: isActive,
                    isPaused: isPaused,
                    gpsLocked: snap.gpsLocked,
                    vehicleDetected: snap.vehicleDetected,
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    icon: LucideIcons.calendarDays,
                    semanticLabel: 'Running calendar',
                    size: 38,
                    iconSize: 18,
                    onPressed: () => context.push('/run/calendar'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  StridioRouteMap(
                    points: snap.routePoints,
                    centerOverride: _initialCenter,
                    height: isActive ? 310 : 250,
                    followLatest: isRunning,
                  ),
                  if (snap.vehicleDetected) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: colors.failure.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.failure.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.triangleAlert,
                            size: 16,
                            color: colors.failure,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Vehicle / cycle speed (>25 km/h) detected — distance paused. Running only.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: colors.primaryText,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Main Strava-style metrics card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.progressCard,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'DISTANCE (KM)',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: colors.progressCardText
                                    .withValues(alpha: 0.62),
                                letterSpacing: 1.0,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          StridioFormat.distanceKm(snap.distanceMeters),
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(
                                color: colors.accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 44,
                                height: 1.05,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                        ),
                        const SizedBox(height: 16),
                        Divider(
                          height: 1,
                          color: colors.progressCardText.withValues(alpha: 0.12),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _RunMetricTile(
                                label: 'TIME',
                                value: StridioFormat.duration(
                                  snap.durationSeconds,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _RunMetricTile(
                                label: isRunning && snap.currentPaceSecondsPerKm > 0
                                    ? 'PACE (/KM)'
                                    : 'AVG PACE',
                                value: StridioFormat.pace(
                                  snap.currentPaceSecondsPerKm > 0
                                      ? snap.currentPaceSecondsPerKm
                                      : snap.avgPaceSecondsPerKm,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _RunMetricTile(
                                label: 'CALORIES',
                                value: '${snap.caloriesBurned}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Action Controls
                  if (!isActive) ...[
                    PrimaryButton(
                      label: 'Activate & Start Run',
                      icon: LucideIcons.play,
                      isLoading: _starting,
                      onPressed: _activateAndStart,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Works offline & when closed · Accelerometer + Running-only GPS filter active',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: isRunning
                              ? SecondaryButton(
                                  label: 'Pause',
                                  icon: LucideIcons.pause,
                                  onPressed: () => ref
                                      .read(activeRunProvider.notifier)
                                      .pauseRun(),
                                )
                              : PrimaryButton(
                                  label: 'Resume',
                                  icon: LucideIcons.play,
                                  onPressed: () => ref
                                      .read(activeRunProvider.notifier)
                                      .resumeRun(),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            label: 'Finish',
                            icon: LucideIcons.flag,
                            isLoading: _saving,
                            onPressed: () => _finishRun(snap),
                          ),
                        ),
                        if (isPaused) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: _discardRun,
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  colors.failure.withValues(alpha: 0.14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.all(14),
                            ),
                            icon: Icon(
                              LucideIcons.trash2,
                              color: colors.failure,
                              size: 20,
                            ),
                            tooltip: 'Discard run',
                          ),
                        ],
                      ],
                    ),
                  ],

                  if (snap.splits.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Kilometer Splits',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    ...snap.splits.map(
                      (s) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'KM ${s.km}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${StridioFormat.pace(s.paceSecondsPerKm)} /km',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colors.isDark
                                        ? colors.accent
                                        : colors.primaryText,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (!isActive && summary.hasData) ...[
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: () => context.push('/run/calendar'),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colors.accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.calendarDays,
                                size: 20,
                                color: colors.isDark
                                    ? colors.accent
                                    : colors.primaryText,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'This Month: ${StridioFormat.distanceKm(summary.monthDistanceMeters)} km',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${summary.monthRunsCount} ${summary.monthRunsCount == 1 ? 'run' : 'runs'} · Tap to view running calendar',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 18,
                              color: colors.secondaryText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.isActive,
    required this.isPaused,
    required this.gpsLocked,
    required this.vehicleDetected,
  });

  final bool isActive;
  final bool isPaused;
  final bool gpsLocked;
  final bool vehicleDetected;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final String label;
    final Color dotColor;
    if (!isActive) {
      label = 'Ready';
      dotColor = colors.secondaryText;
    } else if (vehicleDetected) {
      label = 'Vehicle Guard';
      dotColor = colors.failure;
    } else if (isPaused) {
      label = 'Paused';
      dotColor = Colors.amber;
    } else if (!gpsLocked) {
      label = 'Locking GPS';
      dotColor = Colors.amber;
    } else {
      label = 'GPS Live';
      dotColor = colors.accent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.primaryText,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _RunMetricTile extends StatelessWidget {
  const _RunMetricTile({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: colors.progressCardText,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.progressCardText.withValues(alpha: 0.6),
                letterSpacing: 0.6,
              ),
        ),
      ],
    );
  }
}

class _FinishRunConfirmSheet extends StatefulWidget {
  const _FinishRunConfirmSheet({required this.snap});

  final ActiveRunSnapshot snap;

  @override
  State<_FinishRunConfirmSheet> createState() => _FinishRunConfirmSheetState();
}

class _FinishRunConfirmSheetState extends State<_FinishRunConfirmSheet> {
  final TextEditingController _titleController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.snap;
    return AppBottomSheet(
      title: 'Finish Run',
      maxHeightFactor: 0.56,
      stickyFooter: Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: 'Keep Running',
              onPressed: () =>
                  Navigator.of(context).pop((save: false, title: '')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton(
              label: 'Save Run',
              onPressed: () => Navigator.of(context)
                  .pop((save: true, title: _titleController.text)),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${StridioFormat.distanceKm(snap.distanceMeters)} km · ${StridioFormat.duration(snap.movingSeconds)} · ${StridioFormat.pace(snap.avgPaceSecondsPerKm)} /km',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            snap.distanceMeters < 15 && snap.movingSeconds < 5
                ? 'Distance is very short (<15m). Only runs >= 15m are saved to history.'
                : 'Saves instantly offline and syncs to your EvoPace calendar.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Run title (optional)',
            controller: _titleController,
            hintText: 'Morning Stride',
            maxLength: 80,
          ),
        ],
      ),
    );
  }
}
