import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_buttons.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.neutralCalendar,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 26, color: colors.secondaryText),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              PrimaryButton(
                label: actionLabel!,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.circleAlert, size: 32, color: colors.failure),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: 150,
                child: SecondaryButton(
                  label: 'Try Again',
                  onPressed: onRetry,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EvolioShimmer extends StatefulWidget {
  const EvolioShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<EvolioShimmer> createState() => _EvolioShimmerState();
}

class _EvolioShimmerState extends State<EvolioShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) return widget.child;

    final baseColor =
        colors.isDark ? const Color(0xFF1E201D) : colors.neutralCalendar;
    final highlightColor =
        colors.isDark ? const Color(0xFF30342E) : const Color(0xFFF9F3E8);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value * 2.0 - 1.0; // -1.0 -> +1.0
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + t * 1.4, -0.25),
              end: Alignment(0.2 + t * 1.4, 0.25),
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.15, 0.5, 0.85],
            ).createShader(bounds);
          },
          child: child!,
        );
      },
    );
  }
}

class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = 12,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.isDark ? const Color(0xFF1E201D) : colors.neutralCalendar,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return EvolioShimmer(
      child: Column(
        children: List.generate(itemCount, (index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            height: 76,
            decoration: BoxDecoration(
              color: colors.isDark
                  ? const Color(0xFF1E201D)
                  : colors.neutralCalendar,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Row(
              children: [
                const ShimmerBox(width: 42, height: 42, radius: 13),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(
                        width: index.isEven ? 150 : 120,
                        height: 13,
                        radius: 6,
                      ),
                      const SizedBox(height: 8),
                      const ShimmerBox(width: 90, height: 10, radius: 5),
                    ],
                  ),
                ),
                const ShimmerBox(width: 24, height: 24, radius: 12),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class HomeDashboardShimmer extends StatelessWidget {
  const HomeDashboardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return EvolioShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Week strip placeholder
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              7,
              (_) => const Column(
                children: [
                  ShimmerBox(width: 18, height: 10, radius: 4),
                  SizedBox(height: 6),
                  ShimmerBox(width: 32, height: 32, radius: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Progress & Nutrition card placeholder
          const ShimmerBox(height: 168, radius: 24),
          const SizedBox(height: 18),
          // Today's tasks header placeholder
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 132, height: 20, radius: 8),
              ShimmerBox(width: 72, height: 32, radius: 16),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              ShimmerBox(width: 58, height: 32, radius: 16),
              SizedBox(width: 8),
              ShimmerBox(width: 68, height: 32, radius: 16),
              SizedBox(width: 8),
              ShimmerBox(width: 92, height: 32, radius: 16),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < 3; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              height: 76,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF1E201D)
                    : context.evolioColors.neutralCalendar,
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              child: Row(
                children: [
                  const ShimmerBox(width: 42, height: 42, radius: 13),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(
                          width: i.isEven ? 150 : 118,
                          height: 13,
                          radius: 6,
                        ),
                        const SizedBox(height: 8),
                        const ShimmerBox(width: 88, height: 10, radius: 5),
                      ],
                    ),
                  ),
                  const ShimmerBox(width: 24, height: 24, radius: 12),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class NutritionDashboardShimmer extends StatelessWidget {
  const NutritionDashboardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return EvolioShimmer(
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(height: 196, radius: 24),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: ShimmerBox(height: 86, radius: 18)),
              SizedBox(width: 10),
              Expanded(child: ShimmerBox(height: 86, radius: 18)),
              SizedBox(width: 10),
              Expanded(child: ShimmerBox(height: 86, radius: 18)),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: ShimmerBox(height: 66, radius: 18)),
              SizedBox(width: 10),
              Expanded(child: ShimmerBox(height: 66, radius: 18)),
            ],
          ),
          SizedBox(height: 18),
          ShimmerBox(height: 280, radius: 24),
        ],
      ),
    );
  }
}

class SyncingStrip extends StatelessWidget {
  const SyncingStrip({super.key, this.visible = true});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          minHeight: 2.5,
          backgroundColor: colors.neutralCalendar.withValues(alpha: 0.4),
          valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
        ),
      ),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    this.message = 'Showing cached data. Changes require a connection.',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.neutralCalendar,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.wifiOff, size: 15, color: colors.secondaryText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
