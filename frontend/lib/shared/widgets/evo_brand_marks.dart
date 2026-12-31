import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/evolio_colors.dart';

/// Custom notched access-pass mark for Evo Pass.
class EvoPassLogo extends StatelessWidget {
  const EvoPassLogo({
    super.key,
    this.size = 22,
    this.color = EvolioColors.limeGreen,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _EvoPassLogoPainter(color: color),
    );
  }
}

class _EvoPassLogoPainter extends CustomPainter {
  const _EvoPassLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.085).clamp(1.25, 3.4);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final corner = w * 0.085;
    final notchRadius = Radius.circular(h * 0.095);

    // Outer notched pass silhouette.
    final passOutline = Path()
      ..moveTo(w * 0.08, h * 0.21 + corner)
      ..quadraticBezierTo(w * 0.08, h * 0.21, w * 0.08 + corner, h * 0.21)
      ..lineTo(w * 0.92 - corner, h * 0.21)
      ..quadraticBezierTo(w * 0.92, h * 0.21, w * 0.92, h * 0.21 + corner)
      ..lineTo(w * 0.92, h * 0.405)
      ..arcToPoint(
        Offset(w * 0.92, h * 0.595),
        radius: notchRadius,
        clockwise: false,
      )
      ..lineTo(w * 0.92, h * 0.79 - corner)
      ..quadraticBezierTo(w * 0.92, h * 0.79, w * 0.92 - corner, h * 0.79)
      ..lineTo(w * 0.08 + corner, h * 0.79)
      ..quadraticBezierTo(w * 0.08, h * 0.79, w * 0.08, h * 0.79 - corner)
      ..lineTo(w * 0.08, h * 0.595)
      ..arcToPoint(
        Offset(w * 0.08, h * 0.405),
        radius: notchRadius,
        clockwise: false,
      )
      ..close();

    canvas.drawPath(passOutline, paint);

    // Perforated pass stub seam on the left.
    canvas.drawLine(
      Offset(w * 0.34, h * 0.32),
      Offset(w * 0.34, h * 0.44),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.34, h * 0.56),
      Offset(w * 0.34, h * 0.68),
      paint,
    );

    // Pass credential stripes on the right.
    canvas.drawLine(
      Offset(w * 0.48, h * 0.42),
      Offset(w * 0.76, h * 0.42),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.48, h * 0.58),
      Offset(w * 0.67, h * 0.58),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _EvoPassLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Custom food-scan mark for EvoBite AI (precision brackets + nutrition bowl).
class EvoBiteLogo extends StatelessWidget {
  const EvoBiteLogo({
    super.key,
    this.size = 22,
    this.color = EvolioColors.limeGreen,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _EvoBiteLogoPainter(color: color),
    );
  }
}

class _EvoBiteLogoPainter extends CustomPainter {
  const _EvoBiteLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.088).clamp(1.5, 4.2);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Camera outline with smooth top prism bump matching the finalized EvoBite emblem.
    final cameraBody = Path()
      ..moveTo(w * 0.27, h * 0.28)
      ..lineTo(w * 0.32, h * 0.28)
      ..cubicTo(
        w * 0.35,
        h * 0.28,
        w * 0.36,
        h * 0.19,
        w * 0.41,
        h * 0.19,
      )
      ..lineTo(w * 0.59, h * 0.19)
      ..cubicTo(
        w * 0.64,
        h * 0.19,
        w * 0.65,
        h * 0.28,
        w * 0.68,
        h * 0.28,
      )
      ..lineTo(w * 0.78, h * 0.28)
      ..quadraticBezierTo(w * 0.89, h * 0.28, w * 0.89, h * 0.39)
      ..lineTo(w * 0.89, h * 0.71)
      ..quadraticBezierTo(w * 0.89, h * 0.82, w * 0.78, h * 0.82)
      ..lineTo(w * 0.22, h * 0.82)
      ..quadraticBezierTo(w * 0.11, h * 0.82, w * 0.11, h * 0.71)
      ..lineTo(w * 0.11, h * 0.39)
      ..quadraticBezierTo(w * 0.11, h * 0.28, w * 0.22, h * 0.28)
      ..close();
    canvas.drawPath(cameraBody, strokePaint);

    // Top-right flash / sensor dot.
    canvas.drawCircle(
      Offset(w * 0.77, h * 0.41),
      (w * 0.045).clamp(0.9, 2.5),
      fillPaint,
    );

    // Solid tilted organic leaf inside the camera frame with a crisp vein cutout.
    final leafBody = Path()
      ..moveTo(w * 0.32, h * 0.71)
      ..cubicTo(
        w * 0.29,
        h * 0.50,
        w * 0.44,
        h * 0.37,
        w * 0.66,
        h * 0.39,
      )
      ..cubicTo(
        w * 0.67,
        h * 0.61,
        w * 0.53,
        h * 0.74,
        w * 0.32,
        h * 0.71,
      )
      ..close();

    final leafVein = Path()
      ..moveTo(w * 0.35, h * 0.68)
      ..quadraticBezierTo(w * 0.45, h * 0.54, w * 0.57, h * 0.47)
      ..quadraticBezierTo(w * 0.47, h * 0.57, w * 0.37, h * 0.69)
      ..close();

    final leafWithVein = Path.combine(
      PathOperation.difference,
      leafBody,
      leafVein,
    );
    canvas.drawPath(leafWithVein, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _EvoBiteLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Multi-point wavy scalloped seal medallion inspired by promo reward badges.
class ScallopedSavingsSeal extends StatelessWidget {
  const ScallopedSavingsSeal({
    super.key,
    this.size = 64,
    this.topLabel = 'SAVE',
    this.headline = '30%+',
    this.bottomLabel = 'OFF',
    this.gradientColors = const [
      Color(0xFFFF7A18),
      Color(0xFFE04810),
    ],
    this.textColor = Colors.white,
  });

  final double size;
  final String topLabel;
  final String headline;
  final String bottomLabel;
  final List<Color> gradientColors;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final compactHeadline = headline.length > 4;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _ScallopedSealPainter(gradientColors: gradientColors),
          ),
          Padding(
            padding: EdgeInsets.all(size * 0.14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  topLabel,
                  maxLines: 1,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.92),
                    fontSize: size * 0.14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    headline,
                    maxLines: 1,
                    style: TextStyle(
                      color: textColor,
                      fontSize: compactHeadline ? size * 0.23 : size * 0.29,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      height: 1.0,
                    ),
                  ),
                ),
                if (bottomLabel.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    bottomLabel,
                    maxLines: 1,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.9),
                      fontSize: size * 0.13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      height: 1.0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScallopedSealPainter extends CustomPainter {
  const _ScallopedSealPainter({required this.gradientColors});

  final List<Color> gradientColors;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final baseR = size.width * 0.455;
    final amp = size.width * 0.042;
    const lobes = 18;
    const steps = 180;

    final path = Path();
    for (int i = 0; i <= steps; i++) {
      final theta = (i / steps) * math.pi * 2;
      final wave = 0.5 + 0.5 * math.sin(theta * lobes);
      final r = baseR + amp * (wave * 2 - 1);
      final x = cx + r * math.cos(theta);
      final y = cy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawShadow(
      path,
      gradientColors.first.withValues(alpha: 0.45),
      8,
      false,
    );

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, fill);

    // Subtle crisp inner ring
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.022).clamp(1.0, 2.2)
      ..color = Colors.white.withValues(alpha: 0.25);
    canvas.drawCircle(Offset(cx, cy), baseR * 0.84, ring);
  }

  @override
  bool shouldRepaint(covariant _ScallopedSealPainter oldDelegate) =>
      oldDelegate.gradientColors != gradientColors;
}
