import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_bottom_sheet.dart';
import 'app_buttons.dart';

class ProUpgradeSheet {
  ProUpgradeSheet._();

  static Future<void> show(
    BuildContext context, {
    required String featureTitle,
    required String featureSubtitle,
    IconData icon = LucideIcons.crown,
  }) {
    final colors = context.evolioColors;
    return AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Evo Pass Feature',
        maxHeightFactor: 0.54,
        stickyFooter: PrimaryButton(
          label: 'Unlock Evo Pass · ₹1 / month',
          icon: LucideIcons.crown,
          onPressed: () {
            Navigator.of(ctx).pop();
            context.push('/premium');
          },
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 22,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        featureTitle,
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      Text(
                        'Included with ₹1/month Evo Pass',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              featureSubtitle,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                'Includes 10× EvoBite AI Scans (20/day vs 2/day Free), full Nutrition Dashboard, EvoPace Photo Flex cards, and the exclusive PRO crown & app icon.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays an unobtrusive red badge dot at the top-right of an unlocked Pro
/// feature icon until the user clicks that feature.
class ProDotBadge extends StatelessWidget {
  const ProDotBadge({
    super.key,
    required this.show,
    required this.child,
    this.top = -1,
    this.right = -1,
    this.size = 9,
    this.borderColor,
  });

  final bool show;
  final Widget child;
  final double top;
  final double right;
  final double size;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    final colors = context.evolioColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: top,
          right: right,
          child: IgnorePointer(
            child: Semantics(
              label: 'New Pro feature',
              child: Container(
                key: const ValueKey('pro_red_dot'),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor ?? colors.surface,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                      blurRadius: 6,
                    ),
                  ],
                ),
              )
                  .animate()
                  .scale(
                    begin: const Offset(0.2, 0.2),
                    duration: 240.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(duration: 180.ms),
            ),
          ),
        ),
      ],
    );
  }
}

/// Wraps a profile avatar with a Pro green ring and a tilted green crown at
/// top-right ONLY when the user has an active Evolio Pro membership.
class ProAvatarFrame extends StatelessWidget {
  const ProAvatarFrame({
    super.key,
    required this.isPro,
    required this.child,
    this.borderWidth = 2.0,
    this.crownSize = 14,
    this.ringPadding = 2.0,
    this.inactiveBorderColor,
  });

  final bool isPro;
  final Widget child;
  final double borderWidth;
  final double crownSize;
  final double ringPadding;
  final Color? inactiveBorderColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final proRingColor = colors.isDark ? EvolioColors.limeGreen : colors.accent;

    if (!isPro) {
      if (inactiveBorderColor == null) return child;
      return Container(
        padding: EdgeInsets.all(ringPadding),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: inactiveBorderColor!,
            width: 1.2,
          ),
        ),
        child: child,
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: EdgeInsets.all(ringPadding),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: proRingColor,
              width: borderWidth,
            ),
          ),
          child: child,
        ),
        Positioned(
          top: -6,
          right: -5,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: 0.38,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colors.isDark
                      ? EvolioColors.matteBlack
                      : colors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: proRingColor,
                    width: 1.2,
                  ),
                ),
                child: Icon(
                  LucideIcons.crown,
                  size: crownSize,
                  color: proRingColor,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
