import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../shared/widgets/evo_brand_marks.dart';

class EvoBiteLimitPaywall extends StatelessWidget {
  const EvoBiteLimitPaywall({
    super.key,
    required this.usedScans,
    required this.freeDailyLimit,
    required this.proDailyLimit,
    required this.onBack,
    required this.onUnlock,
  });

  final int usedScans;
  final int freeDailyLimit;
  final int proDailyLimit;
  final VoidCallback onBack;
  final VoidCallback onUnlock;

  static const _canvasBlack = Color(0xFF080908);
  static const _lime = Color(0xFFBEFA51);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompact = size.height < 680;
    final topHeroHeight = isCompact
        ? (size.height * 0.45).clamp(240.0, 340.0)
        : (size.height * 0.53).clamp(320.0, 445.0);

    return Scaffold(
      backgroundColor: _canvasBlack,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Blurred food plate viewfinder with lime corner brackets
                    SizedBox(
                      height: topHeroHeight,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRect(
                            child: ImageFiltered(
                              imageFilter: ImageFilter.blur(
                                sigmaX: 7.5,
                                sigmaY: 7.5,
                                tileMode: TileMode.mirror,
                              ),
                              child: Image.asset(
                                'assets/paywall/evobite_limit_plate.jpg',
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                              ),
                            ),
                          ),
                          // Top & bottom seamless vignette into matte black
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x88080908),
                                  Color(0x36080908),
                                  Color(0x66080908),
                                  Color(0xE0080908),
                                  _canvasBlack,
                                ],
                                stops: [0.0, 0.22, 0.62, 0.88, 1.0],
                              ),
                            ),
                          ),
                          // Safe header bar over top photo
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: SafeArea(
                              bottom: false,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                child: Row(
                                  children: [
                                    Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: onBack,
                                        customBorder: const CircleBorder(),
                                        child: Ink(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1A1C1A)
                                                .withValues(alpha: 0.78),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.14),
                                            ),
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              LucideIcons.arrowLeft,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Expanded(
                                      child: Text(
                                        'EvoBite AI',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 40),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Center lime rounded brackets + counter
                          Align(
                            alignment: const Alignment(0, 0.12),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 38),
                              child: _LimitScannerFrame(
                                usedScans: usedScans,
                                freeDailyLimit: freeDailyLimit,
                                maxWidth: math.min(size.width * 0.80, 290),
                                height: isCompact ? 175 : 225,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Bottom black hero & pricing CTA
                    Expanded(
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            22,
                            isCompact ? 6 : 10,
                            22,
                            isCompact ? 14 : 20,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              const Row(
                                children: [
                                  EvoPassLogo(
                                    size: 17,
                                    color: _lime,
                                  ),
                                  SizedBox(width: 7),
                                  Text(
                                    'Evo Pass',
                                    style: TextStyle(
                                      color: _lime,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ],
                              ).animate().fadeIn(duration: 240.ms),
                              const SizedBox(height: 10),
                              Text(
                                '$proDailyLimit scans.',
                                style: TextStyle(
                                  color: const Color(0xFFF7F8F7),
                                  fontSize: isCompact ? 30 : 35,
                                  fontWeight: FontWeight.w800,
                                  height: 1.04,
                                  letterSpacing: -0.9,
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 60.ms, duration: 250.ms)
                                  .slideY(begin: 0.08, end: 0),
                              Text(
                                'Every day.',
                                style: TextStyle(
                                  color: _lime,
                                  fontSize: isCompact ? 30 : 35,
                                  fontWeight: FontWeight.w800,
                                  height: 1.06,
                                  letterSpacing: -0.9,
                                ),
                              )
                                  .animate()
                                  .fadeIn(delay: 100.ms, duration: 250.ms)
                                  .slideY(begin: 0.08, end: 0),
                              const SizedBox(height: 9),
                              const Text(
                                'Track calories and macros with every scan.',
                                style: TextStyle(
                                  color: Color(0xFFA2A5A2),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  height: 1.35,
                                ),
                              ),
                              SizedBox(height: isCompact ? 18 : 26),
                              Row(
                                children: [
                                  const Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        '₹30',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 32,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.6,
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        '/month',
                                        style: TextStyle(
                                          color: Color(0xFF969996),
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: SizedBox(
                                      height: 52,
                                      child: FilledButton(
                                        onPressed: onUnlock,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: _lime,
                                          foregroundColor:
                                              const Color(0xFF0A0B0A),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                          ),
                                        ),
                                        child: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Unlock Evo Pass',
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: -0.2,
                                                ),
                                              ),
                                              SizedBox(width: 10),
                                              Icon(
                                                LucideIcons.arrowRight,
                                                size: 18,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Center(
                                child: TextButton(
                                  onPressed: onBack,
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF8C8F8C),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: const Text(
                                    'Try again tomorrow',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LimitScannerFrame extends StatelessWidget {
  const _LimitScannerFrame({
    required this.usedScans,
    required this.freeDailyLimit,
    required this.maxWidth,
    required this.height,
  });

  final int usedScans;
  final int freeDailyLimit;
  final double maxWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final displayUsed = usedScans.clamp(0, freeDailyLimit);
    return SizedBox(
      width: maxWidth,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _LimeRoundedBracketsPainter(),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$displayUsed / $freeDailyLimit',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  height: 1.04,
                  letterSpacing: -0.8,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Free scans used today',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.90),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 280.ms).scale(
                begin: const Offset(0.95, 0.95),
                end: const Offset(1.0, 1.0),
                duration: 280.ms,
              ),
        ],
      ),
    );
  }
}

class _LimeRoundedBracketsPainter extends CustomPainter {
  const _LimeRoundedBracketsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFBEFA51)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const len = 30.0;
    const radius = 12.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(len, 0),
      paint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - radius, 0)
        ..quadraticBezierTo(w, 0, w, radius)
        ..lineTo(w, len),
      paint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - radius)
        ..quadraticBezierTo(0, h, radius, h)
        ..lineTo(len, h),
      paint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - radius, h)
        ..quadraticBezierTo(w, h, w, h - radius)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
