import 'package:flutter/material.dart';
import '../core/theme/evolio_colors.dart';

class SmartAthleticsLogo extends StatelessWidget {
  const SmartAthleticsLogo({
    super.key,
    this.size = 24,
    this.color = EvolioColors.limeGreen,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SmartAthleticsLogoPainter(color: color),
    );
  }
}

class _SmartAthleticsLogoPainter extends CustomPainter {
  const _SmartAthleticsLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.052
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Larger bounding span with sleeker stroke width
    final topArc = Path()
      ..moveTo(w * 0.71, h * 0.40)
      ..lineTo(w * 0.55, h * 0.14)
      ..quadraticBezierTo(w * 0.50, h * 0.06, w * 0.45, h * 0.14)
      ..lineTo(w * 0.30, h * 0.39)
      ..quadraticBezierTo(w * 0.255, h * 0.465, w * 0.345, h * 0.475)
      ..lineTo(w * 0.67, h * 0.50)
      ..quadraticBezierTo(w * 0.77, h * 0.51, w * 0.82, h * 0.605)
      ..lineTo(w * 0.91, h * 0.775)
      ..quadraticBezierTo(w * 0.96, h * 0.865, w * 0.85, h * 0.83)
      ..lineTo(w * 0.545, h * 0.715)
      ..quadraticBezierTo(w * 0.50, h * 0.695, w * 0.455, h * 0.715)
      ..lineTo(w * 0.15, h * 0.83)
      ..quadraticBezierTo(w * 0.04, h * 0.865, w * 0.09, h * 0.775)
      ..lineTo(w * 0.19, h * 0.595);

    canvas.drawPath(topArc, paint);
  }

  @override
  bool shouldRepaint(covariant _SmartAthleticsLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

class SmartAthleticsLockup extends StatelessWidget {
  const SmartAthleticsLockup({
    super.key,
    this.iconSize = 24,
    this.fontSize = 16,
    this.iconColor = EvolioColors.limeGreen,
    this.textColor = Colors.white,
  });

  final double iconSize;
  final double fontSize;
  final Color iconColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmartAthleticsLogo(size: iconSize, color: iconColor),
        SizedBox(width: iconSize * 0.32),
        Text(
          'EvoPace',
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

/// Flat-sole walking shoe icon (planted evenly on ground).
class WalkingShoeIcon extends StatelessWidget {
  const WalkingShoeIcon({
    super.key,
    this.size = 24,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _WalkingShoePainter(color: color),
    );
  }
}

class _WalkingShoePainter extends CustomPainter {
  const _WalkingShoePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.082).clamp(1.2, 2.8);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Flat planted sneaker profile.
    final shoe = Path()
      ..moveTo(w * 0.14, h * 0.72)
      ..lineTo(w * 0.14, h * 0.42)
      ..quadraticBezierTo(w * 0.24, h * 0.48, w * 0.34, h * 0.36)
      ..lineTo(w * 0.50, h * 0.52)
      ..quadraticBezierTo(w * 0.66, h * 0.56, w * 0.80, h * 0.60)
      ..quadraticBezierTo(w * 0.88, h * 0.63, w * 0.88, h * 0.72)
      ..close();
    canvas.drawPath(shoe, paint);

    // Flat outsole resting evenly across the baseline.
    canvas.drawLine(
      Offset(w * 0.12, h * 0.80),
      Offset(w * 0.89, h * 0.80),
      paint,
    );

    // Lace tick.
    canvas.drawLine(
      Offset(w * 0.44, h * 0.49),
      Offset(w * 0.52, h * 0.44),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _WalkingShoePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Dynamic running shoe icon (pitched forward on forefoot with lifted heel).
class RunningShoeIcon extends StatelessWidget {
  const RunningShoeIcon({
    super.key,
    this.size = 24,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _RunningShoePainter(color: color),
    );
  }
}

class _RunningShoePainter extends CustomPainter {
  const _RunningShoePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.082).clamp(1.2, 2.8);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Angled running sneaker mid-stride: heel lifted high, forefoot planted forward.
    final shoe = Path()
      ..moveTo(w * 0.14, h * 0.46)
      ..lineTo(w * 0.28, h * 0.22)
      ..quadraticBezierTo(w * 0.36, h * 0.32, w * 0.48, h * 0.28)
      ..lineTo(w * 0.58, h * 0.48)
      ..quadraticBezierTo(w * 0.72, h * 0.56, w * 0.84, h * 0.66)
      ..quadraticBezierTo(w * 0.89, h * 0.72, w * 0.82, h * 0.78)
      ..lineTo(w * 0.20, h * 0.54)
      ..close();
    canvas.drawPath(shoe, paint);

    // Forefoot ground contact line + trailing speed stroke.
    canvas.drawLine(
      Offset(w * 0.56, h * 0.84),
      Offset(w * 0.86, h * 0.84),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.08, h * 0.66),
      Offset(w * 0.26, h * 0.66),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RunningShoePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Olympic-style rank medal badge for Top 3 (Gold, Silver, Bronze).
class PodiumMedalBadge extends StatelessWidget {
  const PodiumMedalBadge({
    super.key,
    required this.rank,
    this.size = 28,
  });

  final int rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color rimColor, Color fillColor, Color textColor) = switch (rank) {
      1 => (
          const Color(0xFFFDE047),
          const Color(0xFFEAB308),
          const Color(0xFF1F1600),
        ),
      2 => (
          const Color(0xFFF1F5F9),
          const Color(0xFF94A3B8),
          const Color(0xFF0F172A),
        ),
      _ => (
          const Color(0xFFFDBA74),
          const Color(0xFFC26D3A),
          const Color(0xFF1F0F05),
        ),
    };

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _MedalRibbonPainter(color: rimColor),
          ),
          Container(
            width: size * 0.72,
            height: size * 0.72,
            margin: EdgeInsets.only(top: size * 0.16),
            decoration: BoxDecoration(
              color: fillColor,
              shape: BoxShape.circle,
              border: Border.all(color: rimColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              '$rank',
              style: TextStyle(
                color: textColor,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MedalRibbonPainter extends CustomPainter {
  const _MedalRibbonPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.11).clamp(1.6, 3.4)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawLine(
      Offset(w * 0.30, h * 0.08),
      Offset(w * 0.44, h * 0.30),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.70, h * 0.08),
      Offset(w * 0.56, h * 0.30),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _MedalRibbonPainter oldDelegate) =>
      oldDelegate.color != color;
}
