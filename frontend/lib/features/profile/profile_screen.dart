import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/user_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/membership_provider.dart';
import '../../shared/providers/pro_unlock_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/evo_brand_marks.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/pro_upgrade_gate.dart';
import '../../shared/widgets/settings_widgets.dart';
import 'body_profile_sheet.dart';
import 'profile_sheets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final ScrollController _scrollController =
      ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System Default',
    };
  }

  String? _formatProRemaining(UserModel? user) {
    if (user == null || !user.isProActive) return null;
    final expiry = user.proExpiresAt;
    if (expiry == null) return 'Your Evo Pass is active';
    final diffMs =
        expiry.toLocal().millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch;
    if (diffMs <= 0) return null;
    final days = (diffMs / Duration.millisecondsPerDay).ceil();
    if (days <= 0) return 'Your Evo Pass expires today';
    return 'Evo Pass · $days ${days == 1 ? 'day' : 'days'} left';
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
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final prefs = ref.watch(preferencesProvider);
    final themeMode = ref.watch(themeProvider);

    final notificationSummary = !prefs.notificationsEnabled
        ? 'Paused'
        : prefs.dailyReminderEnabled
            ? 'Daily ${EvolioDateUtils.formatDisplayTime(prefs.dailyReminderTime)}'
            : 'Enabled';

    final isProActive = user?.isProActive == true;
    final proDaysText = _formatProRemaining(user);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          controller: _scrollController,
          primary: false,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 114),
          children: [
            // Page Heading
            Text(
              'Settings',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 14),

            // Unified Profile Identity + Body & Nutrition Card
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.border,
                              width: 1.2,
                            ),
                          ),
                          child: AppAvatar(
                            contentPath: user?.profileMediaContentPath,
                            size: 62,
                            onTap: () => AppAvatar.showPreviewDialog(
                              context,
                              contentPath: user?.profileMediaContentPath,
                              userName: user?.fullName,
                              subtitle: user?.email,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user?.fullName ?? 'Evolio User',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                  ),
                                  if (isProActive) ...[
                                    const SizedBox(width: 7),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.isDark
                                            ? EvolioColors.limeGreen
                                            : colors.accent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          EvoPassLogo(
                                            size: 12,
                                            color: colors.accentText,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'PRO',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: colors.accentText,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 10,
                                                  letterSpacing: 0.6,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (user?.userCode != null &&
                                  user!.userCode!.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                GestureDetector(
                                  onTap: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: user.userCode!),
                                    );
                                    if (context.mounted) {
                                      EvolioToast.show(
                                        context,
                                        'User ID copied: ${user.userCode}',
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.isDark
                                          ? colors.elevatedSurface
                                          : colors.neutralCalendar,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'ID: ${user.userCode}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colors.primaryText,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.7,
                                              ),
                                        ),
                                        const SizedBox(width: 5),
                                        Icon(
                                          LucideIcons.copy,
                                          size: 11,
                                          color: colors.secondaryText,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (proDaysText != null) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    EvoPassLogo(
                                      size: 13,
                                      color: colors.isDark
                                          ? EvolioColors.limeGreen
                                          : colors.success,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        proDaysText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: colors.isDark
                                                  ? EvolioColors.limeGreen
                                                  : colors.success,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => EditProfileSheet.show(context),
                          tooltip: 'Edit profile',
                          style: IconButton.styleFrom(
                            backgroundColor: colors.isDark
                                ? colors.elevatedSurface
                                : colors.neutralCalendar,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 17,
                            color: colors.primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.border),
                  _BodyProfileSection(user: user),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (!isProActive) ...[
              // Minimal Evo Pass Entry Card (Free users only)
              Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  onTap: () {
                    unawaited(
                      ref
                          .read(proUnlockProvider.notifier)
                          .markFeatureSeen(ProFeatureDot.evolioPro),
                    );
                    context.push('/premium');
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      children: [
                        ProDotBadge(
                          show: ref
                              .watch(proUnlockProvider)
                              .hasDot(ProFeatureDot.evolioPro),
                          top: -2,
                          right: -2,
                          borderColor: colors.surface,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: EvoPassLogo(
                              size: 18,
                              color: colors.isDark
                                  ? colors.accent
                                  : colors.primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Evo Pass',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                  ),
                                  const SizedBox(width: 8),
                                  Builder(
                                    builder: (context) {
                                      final payCfg = ref
                                          .watch(paymentStatusProvider)
                                          .valueOrNull;
                                      final badge =
                                          payCfg?.effectiveSavingsLabel ??
                                              'Save 30%+';
                                      if (badge.isEmpty) {
                                        return const SizedBox.shrink();
                                      }
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.accent,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          badge,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colors.accentText,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 10,
                                              ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Builder(
                                builder: (context) {
                                  final payCfg = ref
                                      .watch(paymentStatusProvider)
                                      .valueOrNull;
                                  final monthly = payCfg?.amountInr ?? 39;
                                  final yearly = payCfg?.yearlyAmountInr ?? 299;
                                  return Text(
                                    '₹$monthly/mo or ₹$yearly/yr · All Pro features',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  );
                                },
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
              const SizedBox(height: 18),
            ] else
              const SizedBox(height: 6),

            // Preferences Card
            const _SectionLabel('PREFERENCES'),
            SettingsGroupCard(
              children: [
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
                SettingsRow(
                  icon: LucideIcons.bell,
                  title: 'Notifications',
                  subtitle: 'Reminders, sound & lock-screen privacy',
                  trailingText: notificationSummary,
                  onTap: () => context.push('/profile/notifications'),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Account & Security Card
            const _SectionLabel('ACCOUNT & SECURITY'),
            SettingsGroupCard(
              children: [
                SettingsRow(
                  icon: LucideIcons.messageSquare,
                  title: 'Contact Us',
                  subtitle: 'Report an issue or message Evolio team',
                  onTap: () => context.push('/profile/contact'),
                ),
                SettingsRow(
                  icon: LucideIcons.shieldCheck,
                  title: 'Privacy Policy',
                  onTap: () => PrivacyPolicySheet.show(context),
                ),
                SettingsRow(
                  icon: LucideIcons.fileText,
                  title: 'Terms & Conditions',
                  onTap: () => TermsOfServiceSheet.show(context),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Application Card
            const _SectionLabel('APPLICATION'),
            SettingsGroupCard(
              children: [
                SettingsRow(
                  icon: LucideIcons.info,
                  title: 'About Evolio',
                  onTap: () => AboutEvolioSheet.show(context),
                ),
                SettingsRow(
                  icon: LucideIcons.logOut,
                  title: 'Log out',
                  destructive: true,
                  onTap: () => _confirmLogout(context, ref),
                ),
                SettingsRow(
                  icon: LucideIcons.trash2,
                  title: 'Delete Account',
                  destructive: true,
                  onTap: () => DeleteAccountSheet.show(context),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: Column(
                children: [
                  Text(
                    AppConstants.developerCredit,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'App Version ${AppConstants.appVersion}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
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

class _BodyProfileSection extends StatelessWidget {
  const _BodyProfileSection({required this.user});

  final UserModel? user;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final hasBody = user?.hasBodyProfile == true;
    final targets = user?.nutritionTargets;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BODY & NUTRITION',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.mutedText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasBody ? targets!.goalLabel : 'Set height, weight & goal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      hasBody
                          ? 'Personalized calorie & macro targets'
                          : 'Unlock tailored daily nutrition goals',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => BodyProfileSheet.show(context),
                style: TextButton.styleFrom(
                  backgroundColor: colors.isDark
                      ? colors.elevatedSurface
                      : colors.neutralCalendar,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  hasBody ? 'Edit' : 'Set up',
                  style: TextStyle(
                    color: colors.isDark ? colors.accent : colors.primaryText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (hasBody && targets != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _BodyMetricPill(
                    label: 'Height',
                    value: '${user!.heightCm!.round()} cm',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _BodyMetricPill(
                    label: 'Weight',
                    value:
                        '${user!.weightKg!.toStringAsFixed(user!.weightKg! == user!.weightKg!.roundToDouble() ? 0 : 1)} kg',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _BodyMetricPill(
                    label: 'Daily Goal',
                    value: '${targets.targetCalories} kcal',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BodyMetricPill extends StatelessWidget {
  const _BodyMetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.elevatedSurface : colors.neutralCalendar,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                  fontSize: 10.5,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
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
