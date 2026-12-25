import 'dart:async';

import 'package:flutter/material.dart';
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
import '../../shared/widgets/evolio_permission_prompt.dart';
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
  bool _osPermissionGranted = true;
  bool _exactAlarmsAllowed = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _checkOsPermissions();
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
    final wasNotifGranted = await svc.arePermissionsEnabled();
    if (!wasNotifGranted) {
      if (!mounted) return;
      final shouldRequest = await EvolioPermissionPrompt.show(
        context,
        kind: EvolioPermissionKind.notifications,
      );
      if (!shouldRequest || !mounted) return;
      final granted = await svc.requestPermissions();
      final exact = await svc.canScheduleExactAlarms();
      if (!mounted) return;
      setState(() {
        _osPermissionGranted = granted;
        _exactAlarmsAllowed = exact;
      });
      if (!granted) {
        final openSettings = await EvolioPermissionPrompt.show(
          context,
          kind: EvolioPermissionKind.notifications,
          openSettingsMode: true,
        );
        if (openSettings) {
          await NativePlatformService.openAppSettings();
        }
      }
      return;
    }

    final wasExactGranted = await svc.canScheduleExactAlarms();
    if (!wasExactGranted) {
      if (!mounted) return;
      final shouldEnable = await EvolioPermissionPrompt.show(
        context,
        kind: EvolioPermissionKind.exactAlarm,
      );
      if (!shouldEnable || !mounted) return;
      await svc.requestPermissions();
    }

    final granted = await svc.arePermissionsEnabled();
    final exact = await svc.canScheduleExactAlarms();
    if (mounted) {
      setState(() {
        _osPermissionGranted = granted;
        _exactAlarmsAllowed = exact;
      });
    }
  }

  Future<void> _updatePref(Map<String, dynamic> patch) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (patch['notificationsEnabled'] == true && !_osPermissionGranted) {
        await _requestPermission();
      }
      await ref.read(authProvider.notifier).updatePreferences(patch);
      unawaited(ref.read(todayTasksProvider.notifier).resyncRemindersAndWidget());
    } on AppException catch (e) {
      if (!mounted) return;
      EvolioToast.error(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendTestNotification() async {
    final svc = ref.read(localNotificationServiceProvider);
    if (!_osPermissionGranted) {
      await _requestPermission();
      if (!_osPermissionGranted) {
        if (!mounted) return;
        EvolioToast.error(context, 'Allow notifications first');
        return;
      }
    }
    final prefs = ref.read(preferencesProvider);
    await svc.showInstantTestNotification(
      privateMode: prefs.notificationPrivacy,
      playSound: prefs.soundEnabled,
      enableVibration: prefs.vibrationEnabled,
    );
    if (!mounted) return;
    EvolioToast.show(context, 'Test notification sent');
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
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                children: [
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
                        icon: LucideIcons.sparkles,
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
                  const SizedBox(height: 18),

                  SettingsGroupCard(
                    children: [
                      SettingsRow(
                        icon: LucideIcons.bell,
                        title: 'Send Test Notification',
                        subtitle:
                            'Verify sound, lock-screen style & tap routing',
                        onTap: _sendTestNotification,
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
