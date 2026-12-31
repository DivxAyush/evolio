import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/widgets/evo_brand_marks.dart';

class NutritionLockedView extends StatelessWidget {
  const NutritionLockedView({
    super.key,
    required this.goalLabel,
    required this.onUnlock,
  });

  final String goalLabel;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final size = MediaQuery.sizeOf(context);
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final isCompact = size.height < 680 || size.width < 345;
    final navClearance = bottomSafe + 86.0;
    final bowlSize = isCompact ? 116.0 : 146.0;
    final bowlOverlap = isCompact ? 38.0 : 50.0;
    final accentColor =
        colors.isDark ? const Color(0xFFBEFA51) : colors.accent;
    final accentText =
        colors.isDark ? const Color(0xFF0A0B0A) : colors.accentText;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                // Blurred dashboard preview background
                Positioned.fill(
                  top: 58,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRect(
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: 10.0,
                            sigmaY: 10.0,
                            tileMode: TileMode.decal,
                          ),
                          child: Opacity(
                            opacity: colors.isDark ? 0.92 : 0.72,
                            child: _BlurredDashboardMockup(
                              colors: colors,
                              accentColor: accentColor,
                            ),
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              colors.background.withValues(alpha: 0.04),
                              colors.background.withValues(alpha: 0.25),
                              colors.background.withValues(alpha: 0.85),
                              colors.background,
                            ],
                            stops: const [0.0, 0.35, 0.72, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main non-blurred foreground: top bar + bottom floating card
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Nutrition',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isCompact ? 22 : 25,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: colors.primaryText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          InkWell(
                            onTap: onUnlock,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: colors.isDark
                                    ? const Color(0xFF171817)
                                    : colors.surface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: colors.isDark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : colors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.slidersHorizontal,
                                    size: 13.5,
                                    color: colors.primaryText,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    goalLabel,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.primaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: SingleChildScrollView(
                          primary: false,
                          physics: const ClampingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            14,
                            bowlOverlap + 8,
                            14,
                            navClearance,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _UnlockDiaryCard(
                                  colors: colors,
                                  accentColor: accentColor,
                                  accentText: accentText,
                                  isCompact: isCompact,
                                  bowlClearance:
                                      (bowlSize * 0.72).clamp(80.0, 118.0),
                                  onUnlock: onUnlock,
                                ),
                                Positioned(
                                  top: -bowlOverlap,
                                  right: isCompact ? 6 : 10,
                                  child: IgnorePointer(
                                    child: Container(
                                      width: bowlSize,
                                      height: bowlSize,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.50),
                                            blurRadius: 22,
                                            offset: const Offset(0, 10),
                                          ),
                                        ],
                                      ),
                                      child: Image.asset(
                                        'assets/paywall/nutrition_bowl.webp',
                                        fit: BoxFit.contain,
                                      ),
                                    ).animate().fadeIn(duration: 300.ms).scale(
                                          begin: const Offset(0.92, 0.92),
                                          end: const Offset(1.0, 1.0),
                                          duration: 320.ms,
                                          curve: Curves.easeOutCubic,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _UnlockDiaryCard extends StatelessWidget {
  const _UnlockDiaryCard({
    required this.colors,
    required this.accentColor,
    required this.accentText,
    required this.isCompact,
    required this.bowlClearance,
    required this.onUnlock,
  });

  final EvolioColors colors;
  final Color accentColor;
  final Color accentText;
  final bool isCompact;
  final double bowlClearance;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: colors.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF1A1C1A),
                  Color(0xFF111211),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.surface,
                  colors.progressCard,
                ],
              ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.isDark
              ? Colors.white.withValues(alpha: 0.12)
              : colors.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: colors.isDark ? 0.56 : 0.14),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        isCompact ? 16 : 20,
        18,
        isCompact ? 14 : 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: bowlClearance),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    EvoPassLogo(
                      size: 17,
                      color: accentColor,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Evo Pass',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    text: 'Unlock your\nfood diary',
                    style: TextStyle(
                      fontSize: isCompact ? 24 : 28,
                      fontWeight: FontWeight.w800,
                      height: 1.08,
                      letterSpacing: -0.7,
                      color: colors.primaryText,
                    ),
                    children: [
                      TextSpan(
                        text: '.',
                        style: TextStyle(color: accentColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isCompact ? 12 : 16),
          _PerkBullet(
            text: '20 EvoBite AI scans a day',
            accentColor: accentColor,
            textColor: colors.isDark
                ? const Color(0xFFE1E3E1)
                : colors.primaryText,
          ),
          const SizedBox(height: 7),
          _PerkBullet(
            text: 'Meal tracking & monthly insights',
            accentColor: accentColor,
            textColor: colors.isDark
                ? const Color(0xFFE1E3E1)
                : colors.primaryText,
          ),
          SizedBox(height: isCompact ? 14 : 18),
          SizedBox(
            width: double.infinity,
            height: isCompact ? 46 : 50,
            child: FilledButton(
              onPressed: onUnlock,
              style: FilledButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: accentText,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EvoPassLogo(size: 17, color: accentText),
                    const SizedBox(width: 8),
                    const Text(
                      'Unlock Evo Pass · From ₹39/mo',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 260.ms)
        .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic);
  }
}

class _PerkBullet extends StatelessWidget {
  const _PerkBullet({
    required this.text,
    required this.accentColor,
    required this.textColor,
  });

  final String text;
  final Color accentColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(LucideIcons.check, size: 16, color: accentColor),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: textColor,
              fontSize: 13.8,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _BlurredDashboardMockup extends StatelessWidget {
  const _BlurredDashboardMockup({
    required this.colors,
    required this.accentColor,
  });

  final EvolioColors colors;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final blockMuted = colors.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : colors.primaryText.withValues(alpha: 0.12);
    final blockSoft = colors.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : colors.primaryText.withValues(alpha: 0.07);
    final cardBg = colors.isDark
        ? const Color(0xFF171917)
        : colors.progressCard.withValues(alpha: 0.85);

    return SingleChildScrollView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Blurred summary gauge + macro bars card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(112, 112),
                        painter: _MockRingPainter(
                          trackColor: blockSoft,
                          arcColor: accentColor,
                          fraction: 0.72,
                        ),
                      ),
                      Container(
                        width: 48,
                        height: 14,
                        decoration: BoxDecoration(
                          color: (colors.isDark
                                  ? Colors.white
                                  : colors.primaryText)
                              .withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MockMacroBar(
                        labelWidth: 52,
                        fillFraction: 0.78,
                        fillColor: accentColor,
                        trackColor: blockSoft,
                        labelColor: blockMuted,
                      ),
                      const SizedBox(height: 14),
                      _MockMacroBar(
                        labelWidth: 46,
                        fillFraction: 0.64,
                        fillColor: const Color(0xFFB39646),
                        trackColor: blockSoft,
                        labelColor: blockMuted,
                      ),
                      const SizedBox(height: 14),
                      _MockMacroBar(
                        labelWidth: 40,
                        fillFraction: 0.56,
                        fillColor: const Color(0xFF4F87A4),
                        trackColor: blockSoft,
                        labelColor: blockMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: 82,
            height: 14,
            decoration: BoxDecoration(
              color: (colors.isDark ? Colors.white : colors.primaryText)
                  .withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 12),
          _MockMealRow(
            cardBg: cardBg,
            thumbColor: const Color(0xFF9E6E3B),
            titleColor: (colors.isDark ? Colors.white : colors.primaryText)
                .withValues(alpha: 0.34),
            subColor: blockMuted,
          ),
          const SizedBox(height: 10),
          _MockMealRow(
            cardBg: cardBg,
            thumbColor: const Color(0xFF8C532E),
            titleColor: (colors.isDark ? Colors.white : colors.primaryText)
                .withValues(alpha: 0.28),
            subColor: blockMuted,
          ),
          const SizedBox(height: 10),
          _MockMealRow(
            cardBg: cardBg,
            thumbColor: const Color(0xFF627D44),
            titleColor: (colors.isDark ? Colors.white : colors.primaryText)
                .withValues(alpha: 0.20),
            subColor: blockSoft,
          ),
        ],
      ),
    );
  }
}

class _MockMacroBar extends StatelessWidget {
  const _MockMacroBar({
    required this.labelWidth,
    required this.fillFraction,
    required this.fillColor,
    required this.trackColor,
    required this.labelColor,
  });

  final double labelWidth;
  final double fillFraction;
  final Color fillColor;
  final Color trackColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: labelWidth,
          height: 8,
          decoration: BoxDecoration(
            color: labelColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(height: 7),
        Container(
          height: 7,
          width: double.infinity,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: fillFraction,
            child: Container(
              height: 7,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MockMealRow extends StatelessWidget {
  const _MockMealRow({
    required this.cardBg,
    required this.thumbColor,
    required this.titleColor,
    required this.subColor,
  });

  final Color cardBg;
  final Color thumbColor;
  final Color titleColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: thumbColor.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 132,
                  height: 11,
                  decoration: BoxDecoration(
                    color: titleColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 96,
                  height: 9,
                  decoration: BoxDecoration(
                    color: subColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 52,
            height: 10,
            decoration: BoxDecoration(
              color: subColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockRingPainter extends CustomPainter {
  const _MockRingPainter({
    required this.trackColor,
    required this.arcColor,
    required this.fraction,
  });

  final Color trackColor;
  final Color arcColor;
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
