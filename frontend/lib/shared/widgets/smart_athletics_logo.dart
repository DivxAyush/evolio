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
      ..strokeWidth = w * 0.135
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Upper-left -> Top Peak -> Right-upper hook (A-peak + upper S shoulder gap)
    final topArc = Path()
      ..moveTo(w * 0.67, h * 0.42)
      ..lineTo(w * 0.54, h * 0.21)
      ..quadraticBezierTo(w * 0.50, h * 0.145, w * 0.46, h * 0.21)
      ..lineTo(w * 0.34, h * 0.41)
      ..quadraticBezierTo(w * 0.305, h * 0.47, w * 0.375, h * 0.475)
      ..lineTo(w * 0.635, h * 0.495)
      ..quadraticBezierTo(w * 0.72, h * 0.505, w * 0.76, h * 0.58)
      ..lineTo(w * 0.835, h * 0.715)
      ..quadraticBezierTo(w * 0.875, h * 0.785, w * 0.79, h * 0.76)
      ..lineTo(w * 0.535, h * 0.665)
      ..quadraticBezierTo(w * 0.50, h * 0.65, w * 0.465, h * 0.665)
      ..lineTo(w * 0.21, h * 0.76)
      ..quadraticBezierTo(w * 0.125, h * 0.785, w * 0.165, h * 0.715)
      ..lineTo(w * 0.245, h * 0.575);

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
