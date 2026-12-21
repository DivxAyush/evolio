import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/smart_athletics_logo.dart';

class MembershipScreen extends StatelessWidget {
  const MembershipScreen({super.key});

  void _showPreviewSheet(BuildContext context) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Evolio Pro · Preview',
        maxHeightFactor: 0.42,
        stickyFooter: PrimaryButton(
          label: 'Got It',
          onPressed: () => Navigator.of(ctx).pop(),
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
                children: [
                  Icon(
                    LucideIcons.sparkles,
                    size: 20,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Early access preview is active. Online ₹30/mo checkout will be connected shortly — AI Food Scan and Smart Athletics are currently unlocked.',
                      style: Theme.of(context).textTheme.bodyMedium,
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

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Evolio Pro',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: [
                  // Minimal Hero Price Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: colors.progressCard,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'PRO PASS',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: colors.accentText,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '₹30',
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(
                                    color: colors.progressCardText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 44,
                                  ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '/ month',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.7),
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Unlock AI nutrition scanning and Smart Athletics GPS running.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: colors.progressCardText
                                    .withValues(alpha: 0.8),
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Included features',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),

                  _ProFeatureTile(
                    icon: LucideIcons.scanLine,
                    title: 'AI Food Scan',
                    subtitle:
                        'Snap any meal for instant calorie, protein, carb & fat estimates powered by Vision AI.',
                  ),
                  const SizedBox(height: 10),
                  _ProFeatureTile(
                    customIcon: SmartAthleticsLogo(
                      size: 24,
                      color: colors.isDark
                          ? EvolioColors.limeGreen
                          : colors.accent,
                    ),
                    title: 'Smart Athletics',
                    subtitle:
                        'Dark route map tracking, running-only speed guard, offline & background recording, photo result stamps, and monthly calendar.',
                  ),
                  const SizedBox(height: 24),

                  PrimaryButton(
                    label: 'Activate Pro · ₹30 / month',
                    icon: LucideIcons.crown,
                    onPressed: () => _showPreviewSheet(context),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Cancel anytime · Minimal & transparent',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.secondaryText,
                          ),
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

class _ProFeatureTile extends StatelessWidget {
  const _ProFeatureTile({
    this.icon,
    this.customIcon,
    required this.title,
    required this.subtitle,
  });

  final IconData? icon;
  final Widget? customIcon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: customIcon ??
                Icon(
                  icon,
                  size: 20,
                  color: colors.isDark ? colors.accent : colors.primaryText,
                ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
                        height: 1.4,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
