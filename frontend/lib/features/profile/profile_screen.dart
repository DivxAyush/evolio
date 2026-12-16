import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/settings_widgets.dart';
import 'body_profile_sheet.dart';
import 'profile_sheets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System Default',
    };
  }

  void _openThemeSheet(BuildContext context, WidgetRef ref, ThemeMode current) {
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Appearance',
        maxHeightFactor: 0.45,
        child: ThemeSelector(
          currentMode: current,
          onSelect: (mode) async {
            Navigator.of(ctx).pop();
            await ref.read(themeProvider.notifier).setThemeMode(mode);
            final code = switch (mode) {
              ThemeMode.light => 'LIGHT',
              ThemeMode.dark => 'DARK',
              ThemeMode.system => 'SYSTEM',
            };
            try {
              await ref
                  .read(authProvider.notifier)
                  .updatePreferences({'themePreference': code});
            } catch (_) {}
          },
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Log out?',
        message:
            'Your local reminders on this device will be paused until you sign back in.',
        confirmLabel: 'Logout',
        destructive: false,
        onConfirm: () async {
          await ref.read(authProvider.notifier).logout();
          if (ctx.mounted) Navigator.of(ctx).pop();
          if (context.mounted) context.go('/login');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final prefs = ref.watch(preferencesProvider);
    final themeMode = ref.watch(themeProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
          children: [
            // Centered Profile Header
            Center(
              child: Column(
                children: [
                  AppAvatar(
                    contentPath: user?.profileMediaContentPath,
                    size: 76,
                    onTap: () => AppAvatar.showPreviewDialog(
                      context,
                      contentPath: user?.profileMediaContentPath,
                      userName: user?.fullName,
                      subtitle: user?.email,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user?.fullName ?? 'Evolio User',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user?.email ?? '',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => EditProfileSheet.show(context),
                    icon: Icon(
                      LucideIcons.pencil,
                      size: 14,
                      color: colors.primaryText,
                    ),
                    label: Text(
                      'Edit Profile',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.primaryText,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Minimal Evolio Pro Card
            GestureDetector(
              onTap: () => context.push('/premium'),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: colors.progressCard,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        LucideIcons.crown,
                        size: 20,
                        color: colors.accentText,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Evolio Pro · ₹30/month',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: EvolioColors.offWhite,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          Text(
                            'AI Food Scan & Stridio Running',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: EvolioColors.offWhite
                                      .withValues(alpha: 0.72),
                                ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: colors.accent,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Body & Nutrition Targets Card
            _SectionLabel('Body & Goal'),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          user?.hasBodyProfile == true
                              ? '${user!.heightCm!.round()} cm · ${user.weightKg!.toStringAsFixed(user.weightKg! == user.weightKg!.roundToDouble() ? 0 : 1)} kg · ${user.nutritionTargets.goalLabel}'
                              : 'Set height, weight & goal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () => BodyProfileSheet.show(context),
                        child: Text(
                          user?.hasBodyProfile == true ? 'Edit' : 'Set up',
                          style: TextStyle(
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user?.hasBodyProfile == true
                        ? 'Daily Target: ${user!.nutritionTargets.targetCalories} kcal · ${user.nutritionTargets.targetProteinGrams}g protein'
                        : 'Used to calculate your personalized daily calorie and protein targets.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _SectionLabel('Appearance'),
            SettingsRow(
              icon: switch (themeMode) {
                ThemeMode.light => LucideIcons.sun,
                ThemeMode.dark => LucideIcons.moon,
                ThemeMode.system => LucideIcons.monitor,
              },
              title: 'Theme',
              trailingText: _themeLabel(themeMode),
              onTap: () => _openThemeSheet(context, ref, themeMode),
            ),
            const Divider(),
            const SizedBox(height: 18),

            _SectionLabel('Notifications'),
            SettingsRow(
              icon: LucideIcons.bell,
              title: 'Notification preferences',
              subtitle: prefs.notificationsEnabled ? 'Enabled' : 'Paused',
              onTap: () => context.push('/profile/notifications'),
            ),
            const Divider(),
            SettingsRow(
              icon: LucideIcons.clock,
              title: 'Daily reminder',
              trailingText: prefs.dailyReminderEnabled
                  ? EvolioDateUtils.formatDisplayTime(prefs.dailyReminderTime)
                  : 'Off',
              onTap: () => context.push('/profile/notifications'),
            ),
            const Divider(),
            const SizedBox(height: 18),

            _SectionLabel('Account'),
            SettingsRow(
              icon: LucideIcons.userRound,
              title: 'Edit Profile',
              onTap: () => EditProfileSheet.show(context),
            ),
            const Divider(),
            SettingsRow(
              icon: LucideIcons.settings,
              title: 'Change Password',
              onTap: () => ChangePasswordSheet.show(context),
            ),
            const Divider(),
            SettingsRow(
              icon: LucideIcons.shieldCheck,
              title: 'Privacy Policy',
              onTap: () => PrivacyPolicySheet.show(context),
            ),
            const Divider(),
            SettingsRow(
              icon: LucideIcons.trash2,
              title: 'Delete Account',
              destructive: true,
              onTap: () => DeleteAccountSheet.show(context),
            ),
            const Divider(),
            const SizedBox(height: 18),

            _SectionLabel('Application'),
            SettingsRow(
              icon: LucideIcons.info,
              title: 'About Evolio',
              onTap: () => AboutEvolioSheet.show(context),
            ),
            const Divider(),
            const SettingsRow(
              icon: LucideIcons.layers,
              title: 'Application version',
              trailingText: AppConstants.appVersion,
            ),
            const Divider(),
            const SizedBox(height: 18),

            SettingsRow(
              icon: LucideIcons.logOut,
              title: 'Logout',
              destructive: true,
              onTap: () => _confirmLogout(context, ref),
            ),
            const SizedBox(height: 22),
            Center(
              child: Text(
                AppConstants.developerCredit,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: colors.secondaryText,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
