import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_buttons.dart';

class ProWelcomeModal extends StatelessWidget {
  const ProWelcomeModal({
    super.key,
    required this.firstName,
    this.proExpiresAt,
    required this.onContinue,
  });

  final String firstName;
  final DateTime? proExpiresAt;
  final VoidCallback onContinue;

  static Future<void> show(
    BuildContext context, {
    required String firstName,
    DateTime? proExpiresAt,
    VoidCallback? onClosed,
  }) async {
    await HapticFeedback.mediumImpact();
    if (!context.mounted) return;
    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Welcome to Evolio Pro',
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogCtx, _, __) {
        return SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Material(
                color: Colors.transparent,
                child: ProWelcomeModal(
                  firstName: firstName,
                  proExpiresAt: proExpiresAt,
                  onContinue: () => Navigator.of(dialogCtx).pop(),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
    onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final cleanName = firstName.trim().isEmpty ? 'Champion' : firstName.trim();
    final validityText = proExpiresAt != null
        ? 'Active till ${DateFormat('dd MMM yyyy').format(proExpiresAt!.toLocal())}'
        : 'Evolio Pro Membership Active';

    const perks = [
      (
        icon: LucideIcons.scanLine,
        title: 'AI Food Scan · 10×',
        subtitle: '20 meal scans/day (10× more than Free) with instant macros',
      ),
      (
        icon: LucideIcons.flame,
        title: 'Nutrition Dashboard',
        subtitle: 'Daily calorie targets, macros & Monthly Insights',
      ),
      (
        icon: LucideIcons.camera,
        title: 'Smart Athletics Photo Flex',
        subtitle: 'Share your run stats & route on any photo',
      ),
      (
        icon: LucideIcons.sparkles,
        title: 'Exclusive PRO App Icon',
        subtitle: 'Your launcher icon now carries the PRO badge',
      ),
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: colors.accent.withValues(alpha: 0.55),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.accent.withValues(alpha: colors.isDark ? 0.14 : 0.16),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Crown halo emblem
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.accent.withValues(alpha: 0.14),
                  ),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0.65, 0.65),
                      duration: 420.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(duration: 280.ms),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.accent,
                    boxShadow: [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    LucideIcons.crown,
                    size: 25,
                    color: colors.accentText,
                  ),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0.55, 0.55),
                      duration: 460.ms,
                      curve: Curves.elasticOut,
                    )
                    .fadeIn(duration: 240.ms),
              ],
            ),
            const SizedBox(height: 10),

            // Membership pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.badgeCheck,
                    size: 13,
                    color: colors.isDark ? colors.accent : colors.success,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'EVOLIO PRO MEMBER',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.isDark ? colors.accent : colors.primaryText,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 80.ms, duration: 240.ms),

            const SizedBox(height: 10),
            Text(
              'Welcome to Evolio Pro, $cleanName!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
            )
                .animate()
                .fadeIn(delay: 120.ms, duration: 260.ms)
                .slideY(begin: 0.12, end: 0),

            const SizedBox(height: 6),
            Text(
              'You are now an official Evolio Pro Member. Your premium wellness toolkit is live and ready to explore.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                    height: 1.35,
                  ),
            ).animate().fadeIn(delay: 160.ms, duration: 260.ms),

            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.calendarCheck,
                    size: 14,
                    color: colors.isDark ? colors.accent : colors.success,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    validityText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.primaryText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 200.ms, duration: 240.ms),

            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < perks.length; i++) ...[
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            perks[i].icon,
                            size: 16,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                perks[i].title,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                perks[i].subtitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: colors.secondaryText),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          LucideIcons.check,
                          size: 16,
                          color: colors.isDark ? colors.accent : colors.success,
                        ),
                      ],
                    )
                        .animate()
                        .fadeIn(delay: (220 + i * 65).ms, duration: 240.ms)
                        .slideX(begin: 0.06, end: 0),
                    if (i < perks.length - 1) const SizedBox(height: 8),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    'Follow the red dots on unlocked icons to explore new features.',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondaryText,
                        ),
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 460.ms, duration: 240.ms),

            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Start Exploring Pro',
              icon: LucideIcons.sparkles,
              onPressed: onContinue,
            ).animate().fadeIn(delay: 500.ms, duration: 240.ms),
          ],
        ),
      ),
    );
  }
}
