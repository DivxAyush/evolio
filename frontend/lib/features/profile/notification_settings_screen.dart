import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/reminder_widgets.dart';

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
    final granted = await svc.requestPermissions();
    final exact = await svc.canScheduleExactAlarms();
    if (mounted) {
      setState(() {
        _osPermissionGranted = granted;
        _exactAlarmsAllowed = exact;
      });
    }
  }

  Future<void> _sendInstantTest() async {
    final prefs = ref.read(preferencesProvider);
    final svc = ref.read(localNotificationServiceProvider);
    if (!_osPermissionGranted) {
      await _requestPermission();
    }
    await svc.showTestNotification(
      playSound: prefs.soundEnabled,
      enableVibration: prefs.vibrationEnabled,
    );
  }

  Future<void> _schedule5sTest() async {
    final prefs = ref.read(preferencesProvider);
    final svc = ref.read(localNotificationServiceProvider);
    if (!_osPermissionGranted || !_exactAlarmsAllowed) {
      await _requestPermission();
    }
    await svc.scheduleTestNotification(
      delaySeconds: 5,
      playSound: prefs.soundEnabled,
      enableVibration: prefs.vibrationEnabled,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Test reminder scheduled for 5 seconds (works even if app is closed).'),
      ),
    );
  }

  Future<void> _updatePref(Map<String, dynamic> patch) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (patch['notificationsEnabled'] == true && !_osPermissionGranted) {
        await _requestPermission();
      }
      await ref.read(authProvider.notifier).updatePreferences(patch);
      ref.invalidate(todayTasksProvider);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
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
              onBack: () => context.pop(),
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
                        borderRadius: BorderRadius.circular(16),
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
                  _PrefSwitchTile(
                    title: 'All notifications',
                    subtitle: 'Master control for local reminders on this device.',
                    value: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'notificationsEnabled': v}),
                  ),
                  const Divider(),
                  _PrefSwitchTile(
                    title: 'Task reminders',
                    subtitle:
                        'Remind me at each task’s scheduled time during active plan dates.',
                    value: prefs.taskRemindersEnabled,
                    enabled: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'taskRemindersEnabled': v}),
                  ),
                  const Divider(),
                  _PrefSwitchTile(
                    title: 'Daily completion reminder',
                    subtitle:
                        'Evening check-in before your local calendar day ends.',
                    value: prefs.dailyReminderEnabled,
                    enabled: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'dailyReminderEnabled': v}),
                  ),
                  if (prefs.dailyReminderEnabled &&
                      prefs.notificationsEnabled) ...[
                    const SizedBox(height: 8),
                    ReminderTimePicker(
                      hhmm: prefs.dailyReminderTime,
                      onSelected: (time) =>
                          _updatePref({'dailyReminderTime': time}),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Divider(),
                  _PrefSwitchTile(
                    title: 'Private lock-screen content',
                    subtitle:
                        'Hide specific task names on the lock screen.',
                    value: prefs.notificationPrivacy,
                    enabled: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'notificationPrivacy': v}),
                  ),
                  const Divider(),
                  _PrefSwitchTile(
                    title: 'Sound',
                    subtitle: 'Play notification sound for reminders.',
                    value: prefs.soundEnabled,
                    enabled: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'soundEnabled': v}),
                  ),
                  const Divider(),
                  _PrefSwitchTile(
                    title: 'Vibration',
                    subtitle: 'Vibrate on reminder delivery.',
                    value: prefs.vibrationEnabled,
                    enabled: prefs.notificationsEnabled,
                    onChanged: (v) => _updatePref({'vibrationEnabled': v}),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verify notification delivery',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Test compact alerts right now or after 5 seconds (close the app to verify background delivery).',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: SecondaryButton(
                                label: 'Test Now',
                                height: 42,
                                onPressed: _sendInstantTest,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PrimaryButton(
                                label: 'Test in 5s',
                                height: 42,
                                onPressed: _schedule5sTest,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Reminders are scheduled locally on your device for active plan dates only. Delivery depends on device battery optimization settings.',
                    style: Theme.of(context).textTheme.bodySmall,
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

class _PrefSwitchTile extends StatelessWidget {
  const _PrefSwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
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
          const SizedBox(width: 12),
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
