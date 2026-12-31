import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/services/native_platform_service.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/reminder_widgets.dart';
import '../../shared/widgets/settings_widgets.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  final ScrollController _scrollController =
      ScrollController(keepScrollOffset: false);
  bool _osPermissionGranted = true;
  bool _exactAlarmsAllowed = true;

  @override
  void initState() {
    super.initState();
    _checkOsPermissions();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _checkOsPermissions() async {
    final svc = ref.read(localNotificationServiceProvider);
    final enabled = await svc.arePermissionsEnabled();
    final exact = await svc.canScheduleExactAlarms();
    if (mounted) {
      setState(() {
        _osPermissionGranted = enabled;
        _exactAlarmsAllowed = exact;
      });
    }
  }

  Future<void> _requestPermission() async {
    final svc = ref.read(localNotificationServiceProvider);
    final granted = await svc.requestPermissions();
    final exact = await svc.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() {
      _osPermissionGranted = granted;
      _exactAlarmsAllowed = exact;
    });
    if (!granted) {
      EvolioToast.error(
        context,
        'Enable notifications in Settings for reminders.',
        actionLabel: 'Settings',
        onAction: NativePlatformService.openAppSettings,
      );
    }
  }

  Future<void> _updatePref(Map<String, dynamic> patch) async {
    unawaited(HapticFeedback.selectionClick());
    if (patch['notificationsEnabled'] == true && !_osPermissionGranted) {
      unawaited(_requestPermission());
    }
    final updateFuture = ref.read(authProvider.notifier).updatePreferences(patch);
    // Reschedule device alarms immediately against optimistic state so toggles take effect instantly.
    unawaited(ref.read(todayTasksProvider.notifier).resyncRemindersAndWidget());
    try {
      await updateFuture;
    } on AppException catch (e) {
      // Re-sync local alarms back to reverted state if remote preference update failed.
      unawaited(ref.read(todayTasksProvider.notifier).resyncRemindersAndWidget());
      if (!mounted) return;
      EvolioToast.error(context, e.message);
    } catch (_) {
      unawaited(ref.read(todayTasksProvider.notifier).resyncRemindersAndWidget());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final prefs = ref.watch(preferencesProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Notification Settings',
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/profile');
                }
              },
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                primary: false,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                children: [
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: colors.isDark
                            ? const [
                                Color(0xFF1D3557),
                                Color(0xFF122338),
                                Color(0xFF0A141E),
                              ]
                            : const [
                                Color(0xFF234D7E),
                                Color(0xFF183457),
                                Color(0xFF0F2138),
                              ],
                      ),
                      border: Border.all(
                        color: const Color(0xFF60A5FA).withValues(alpha: 0.30),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Positioned(
                          right: -30,
                          top: -30,
                          child: Container(
                            width: 142,
                            height: 142,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EvolioColors.limeGreen
                                    .withValues(alpha: 0.24),
                                width: 12,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 6,
                          bottom: -24,
                          child: Transform.rotate(
                            angle: -0.42,
                            child: Container(
                              width: 98,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFF60A5FA)
                                    .withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 18,
                          top: 18,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: EvolioColors.limeGreen,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              LucideIcons.bellRing,
                              size: 20,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 18, 86, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Precision Rhythm',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: EvolioColors.limeGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Smart Reminders',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Control sounds, haptics & lock-screen delivery.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Colors.white.withValues(alpha: 0.8),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_osPermissionGranted || !_exactAlarmsAllowed) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: colors.failure.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: colors.failure.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.circleAlert,
                                size: 18,
                                color: colors.failure,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  !_osPermissionGranted
                                      ? 'Notification permission is disabled'
                                      : 'Exact alarm permission needed',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(color: colors.failure),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            !_osPermissionGranted
                                ? 'Local task and daily completion reminders require device notification permission.'
                                : 'Allow Alarms & Reminders so notifications deliver on time when the app is closed.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          SecondaryButton(
                            label: !_osPermissionGranted
                                ? 'Allow Notifications'
                                : 'Allow Exact Alarms',
                            height: 42,
                            onPressed: _requestPermission,
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Master Toggle
                  SettingsGroupCard(
                    children: [
                      _PrefSwitchTile(
                        icon: LucideIcons.bell,
                        title: 'All notifications',
                        subtitle:
                            'Master control for local reminders on this device.',
                        value: prefs.notificationsEnabled,
                        onChanged: (v) =>
                            _updatePref({'notificationsEnabled': v}),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  _NotifSectionHeader('SCHEDULES'),
                  SettingsGroupCard(
                    children: [
                      _PrefSwitchTile(
                        icon: LucideIcons.clock,
                        title: 'Task reminders',
                        subtitle:
                            'Remind me at each task\'s scheduled time.',
                        value: prefs.taskRemindersEnabled,
                        enabled: prefs.notificationsEnabled,
                        onChanged: (v) =>
                            _updatePref({'taskRemindersEnabled': v}),
                      ),
                      _PrefSwitchTile(
                        icon: LucideIcons.circleCheck,
                        title: 'Daily completion check-in',
                        subtitle:
                            'Alerts you at this time if today has remaining tasks.',
                        value: prefs.dailyReminderEnabled,
                        enabled: prefs.notificationsEnabled,
                        onChanged: (v) =>
                            _updatePref({'dailyReminderEnabled': v}),
                      ),
                      if (prefs.dailyReminderEnabled &&
                          prefs.notificationsEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                          child: ReminderTimePicker(
                            hhmm: prefs.dailyReminderTime,
                            onSelected: (time) =>
                                _updatePref({'dailyReminderTime': time}),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  _NotifSectionHeader('DELIVERY & PRIVACY'),
                  SettingsGroupCard(
                    children: [
                      _PrefSwitchTile(
                        icon: LucideIcons.eyeOff,
                        title: 'Private lock-screen content',
                        subtitle: 'Hide specific task names on the lock screen.',
                        value: prefs.notificationPrivacy,
                        enabled: prefs.notificationsEnabled,
                        onChanged: (v) =>
                            _updatePref({'notificationPrivacy': v}),
                      ),
                      _PrefSwitchTile(
                        icon: LucideIcons.bellRing,
                        title: 'Sound',
                        subtitle: 'Play notification sound for reminders.',
                        value: prefs.soundEnabled,
                        enabled: prefs.notificationsEnabled,
                        onChanged: (v) => _updatePref({'soundEnabled': v}),
                      ),
                      _PrefSwitchTile(
                        icon: LucideIcons.zap,
                        title: 'Vibration',
                        subtitle: 'Vibrate on reminder delivery.',
                        value: prefs.vibrationEnabled,
                        enabled: prefs.notificationsEnabled,
                        onChanged: (v) => _updatePref({'vibrationEnabled': v}),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Reminders are scheduled locally on your device. If a reminder does not fire on time, allow Alarms & Reminders and disable battery restriction for Evolio.',
                      style: Theme.of(context).textTheme.bodySmall,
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

class _NotifSectionHeader extends StatelessWidget {
  const _NotifSectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.secondaryText,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
      ),
    );
  }
}

class _PrefSwitchTile extends StatelessWidget {
  const _PrefSwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: colors.isDark
                  ? colors.elevatedSurface
                  : colors.neutralCalendar,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 17,
              color: enabled ? colors.primaryText : colors.mutedText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: enabled ? colors.primaryText : colors.mutedText,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch.adaptive(
            value: value,
            onChanged: enabled ? onChanged : null,
            activeTrackColor: colors.accent,
            activeThumbColor: colors.accentText,
          ),
        ],
      ),
    );
  }
}
