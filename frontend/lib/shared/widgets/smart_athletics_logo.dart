import 'package:flutter/material.dart';
import '../../core/theme/evolio_colors.dart';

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
          'Smart Athletics',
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
