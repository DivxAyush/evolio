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

class EvoPaceLiveScreen extends ConsumerStatefulWidget {
  const EvoPaceLiveScreen({
    super.key,
    this.initialActivityType = EvoPaceActivityType.run,
  });

  final EvoPaceActivityType initialActivityType;

  @override
  ConsumerState<EvoPaceLiveScreen> createState() => _EvoPaceLiveScreenState();
}

class _EvoPaceLiveScreenState extends ConsumerState<EvoPaceLiveScreen> {
  LatLng? _initialCenter;
  late EvoPaceActivityType _selectedMode;
  bool _starting = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialActivityType;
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
          'Turn on GPS to start tracking.',
          actionLabel: 'Turn On',
          onAction: native.openLocationSettings,
        );
        return;
      }

      if (!perm.batteryIgnored) {
        await native.requestIgnoreBatteryOptimization();
      }

      final pos = await native.getLastKnownPosition();
      if (!mounted) return;
      if (pos != null) {
        setState(() => _initialCenter = LatLng(pos.lat, pos.lng));
      }

      await ref
          .read(activeRunProvider.notifier)
          .startRun(activityType: _selectedMode);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _finishRun(ActiveRunSnapshot snap) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final outcome =
          await AppBottomSheet.show<({bool cancelled, RunModel? saved})>(
        context: context,
        builder: (_) => _FinishSessionSheet(
          snap: snap,
          onConfirmSave: (title) => ref
              .read(activeRunProvider.notifier)
              .finishAndSaveRun(customTitle: title),
        ),
      );

      if (outcome == null || outcome.cancelled || !mounted) return;
      final saved = outcome.saved;
      if (saved == null) {
        EvolioToast.error(context, 'Activity too short (<15m) to save.');
      } else {
        await _showSessionCompletedSheet(saved);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSessionCompletedSheet(RunModel run) async {
    final colors = context.evolioColors;
    final isWalk = run.activityType == EvoPaceActivityType.walk;
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: isWalk ? 'Walk Saved' : 'Run Saved',
        maxHeightFactor: 0.72,
        stickyFooter: Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Dashboard',
                icon: LucideIcons.layoutDashboard,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (mounted) context.pop();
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
                if (isWalk)
                  WalkingShoeIcon(
                    size: 22,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
                  )
                else
                  RunningShoeIcon(
                    size: 22,
                    color:
                        colors.isDark ? EvolioColors.limeGreen : colors.accent,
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
              '${StridioFormat.steps(run.steps)} steps · Pace ${StridioFormat.pace(run.avgPaceSecondsPerKm)} /km · ${StridioFormat.duration(run.movingSeconds)} · ${run.caloriesBurned} kcal',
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
                    LucideIcons.camera,
                    size: 16,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tap "Took Your Result" to print your route & stats onto a photo for Status or Story.',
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
        title: 'Discard active session?',
        message: 'This removes the current unsaved recording.',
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
    final isRunning = snap.status == StridioRunStatus.running;
    final isPaused = snap.status == StridioRunStatus.paused;
    final isActive = snap.isActive;
    final activeType = isActive ? snap.activityType : _selectedMode;
    final isWalk = activeType == EvoPaceActivityType.walk;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: isActive
                  ? (isWalk ? 'Live Walk' : 'Live Run')
                  : (isWalk ? 'Start Walk' : 'Start Run'),
              onBack: () => context.pop(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isWalk)
                    WalkingShoeIcon(
                      size: 21,
                      color: colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent,
                    )
                  else
                    RunningShoeIcon(
                      size: 21,
                      color: colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent,
                    ),
                  const SizedBox(width: 8),
                  _LiveStatusBadge(
                    isActive: isActive,
                    isPaused: isPaused,
                    gpsLocked: snap.gpsLocked,
                    vehicleDetected: snap.vehicleDetected,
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
                    height: isActive ? 310 : 260,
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
                              'Vehicle speed (>25 km/h) detected — distance paused.',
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
                  if (!isActive) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _LiveModeToggleTile(
                            label: 'Walking',
                            selected: _selectedMode == EvoPaceActivityType.walk,
                            icon: WalkingShoeIcon(
                              size: 22,
                              color: _selectedMode == EvoPaceActivityType.walk
                                  ? colors.accentText
                                  : colors.primaryText,
                            ),
                            onTap: () => setState(
                                () => _selectedMode = EvoPaceActivityType.walk),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _LiveModeToggleTile(
                            label: 'Running',
                            selected: _selectedMode == EvoPaceActivityType.run,
                            icon: RunningShoeIcon(
                              size: 22,
                              color: _selectedMode == EvoPaceActivityType.run
                                  ? colors.accentText
                                  : colors.primaryText,
                            ),
                            onTap: () => setState(
                                () => _selectedMode = EvoPaceActivityType.run),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.progressCard,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'DISTANCE (KM)',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.progressCardText
                                              .withValues(alpha: 0.62),
                                          letterSpacing: 1.0,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    StridioFormat.distanceKm(
                                        snap.distanceMeters),
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall
                                        ?.copyWith(
                                          color: colors.accent,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 38,
                                          height: 1.05,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'STEPS',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.progressCardText
                                            .withValues(alpha: 0.62),
                                        letterSpacing: 1.0,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  StridioFormat.steps(snap.steps),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: colors.progressCardText,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: colors.progressCardText.withValues(alpha: 0.12),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _LiveMetricCell(
                                label: 'TIME',
                                value: StridioFormat.duration(
                                  snap.durationSeconds,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _LiveMetricCell(
                                label: isRunning &&
                                        snap.currentPaceSecondsPerKm > 0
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
                              child: _LiveMetricCell(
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
                  if (!isActive) ...[
                    PrimaryButton(
                      label: _selectedMode == EvoPaceActivityType.walk
                          ? 'Start Walking'
                          : 'Start Running',
                      customIcon: _selectedMode == EvoPaceActivityType.walk
                          ? WalkingShoeIcon(
                              size: 20,
                              color: colors.accentText,
                            )
                          : RunningShoeIcon(
                              size: 20,
                              color: colors.accentText,
                            ),
                      isLoading: _starting,
                      onPressed: _activateAndStart,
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
                            tooltip: 'Discard session',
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

class _LiveModeToggleTile extends StatelessWidget {
  const _LiveModeToggleTile({
    required this.label,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? colors.accent : colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: selected ? colors.accentText : colors.primaryText,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveStatusBadge extends StatelessWidget {
  const _LiveStatusBadge({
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
    if (vehicleDetected) {
      label = 'VEHICLE PAUSED';
      dotColor = colors.failure;
    } else if (isPaused) {
      label = 'PAUSED';
      dotColor = const Color(0xFFF59E0B);
    } else if (isActive && !gpsLocked) {
      label = 'GPS SEARCH';
      dotColor = const Color(0xFFF59E0B);
    } else if (isActive) {
      label = 'LIVE GPS';
      dotColor = colors.success;
    } else {
      label = gpsLocked ? 'READY' : 'GPS WAIT';
      dotColor = gpsLocked ? colors.success : colors.mutedText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
          ),
        ],
      ),
    );
  }
}

class _LiveMetricCell extends StatelessWidget {
  const _LiveMetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.progressCardText.withValues(alpha: 0.6),
                fontSize: 10.5,
              ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.progressCardText,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
  }
}

class _FinishSessionSheet extends StatefulWidget {
  const _FinishSessionSheet({
    required this.snap,
    required this.onConfirmSave,
  });

  final ActiveRunSnapshot snap;
  final Future<RunModel?> Function(String title) onConfirmSave;

  @override
  State<_FinishSessionSheet> createState() => _FinishSessionSheetState();
}

class _FinishSessionSheetState extends State<_FinishSessionSheet> {
  late final TextEditingController _titleCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(
      text: StridioFormat.defaultSessionTitle(
        widget.snap.activityType.apiValue,
        DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.onConfirmSave(_titleCtrl.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop((cancelled: false, saved: saved));
    } catch (_) {
      if (mounted) {
        EvolioToast.error(context, 'Could not finish session. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isWalk = widget.snap.activityType == EvoPaceActivityType.walk;
    return AppBottomSheet(
      title: isWalk ? 'Finish & Save Walk?' : 'Finish & Save Run?',
      maxHeightFactor: 0.56,
      stickyFooter: Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: 'Keep Going',
              onPressed: _saving
                  ? null
                  : () => Navigator.of(context).pop((cancelled: true, saved: null)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: PrimaryButton(
              label: isWalk ? 'Save Walk' : 'Save Run',
              isLoading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                _ConfirmStat(
                  label: 'Distance',
                  value: '${StridioFormat.distanceKm(widget.snap.distanceMeters)} km',
                ),
                _ConfirmStat(
                  label: 'Steps',
                  value: StridioFormat.steps(widget.snap.steps),
                ),
                _ConfirmStat(
                  label: 'Time',
                  value: StridioFormat.duration(widget.snap.durationSeconds),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _titleCtrl,
            label: isWalk ? 'Walk Title' : 'Run Title',
            hint: isWalk ? 'Evening Walk' : 'Morning 5K',
          ),
        ],
      ),
    );
  }
}

class _ConfirmStat extends StatelessWidget {
  const _ConfirmStat({required this.label, required this.value});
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
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
