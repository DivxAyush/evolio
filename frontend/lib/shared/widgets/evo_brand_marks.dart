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
    final stroke = (w * 0.085).clamp(1.25, 3.4);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Top-left & bottom-right diagonal scan brackets.
    final tlBracket = Path()
      ..moveTo(w * 0.11, h * 0.33)
      ..lineTo(w * 0.11, h * 0.17)
      ..quadraticBezierTo(w * 0.11, h * 0.11, w * 0.17, h * 0.11)
      ..lineTo(w * 0.33, h * 0.11);
    canvas.drawPath(tlBracket, paint);

    final brBracket = Path()
      ..moveTo(w * 0.67, h * 0.89)
      ..lineTo(w * 0.83, h * 0.89)
      ..quadraticBezierTo(w * 0.89, h * 0.89, w * 0.89, h * 0.83)
      ..lineTo(w * 0.89, h * 0.67);
    canvas.drawPath(brBracket, paint);

    // Center nutrition bowl silhouette.
    final bowl = Path()
      ..moveTo(w * 0.24, h * 0.51)
      ..lineTo(w * 0.76, h * 0.51)
      ..cubicTo(
        w * 0.76,
        h * 0.70,
        w * 0.64,
        h * 0.78,
        w * 0.50,
        h * 0.78,
      )
      ..cubicTo(
        w * 0.36,
        h * 0.78,
        w * 0.24,
        h * 0.70,
        w * 0.24,
        h * 0.51,
      )
      ..close();
    canvas.drawPath(bowl, paint);

    // Minimal slanted leaf/sprout accent above the bowl.
    final leaf = Path()
      ..moveTo(w * 0.46, h * 0.40)
      ..quadraticBezierTo(w * 0.47, h * 0.24, w * 0.63, h * 0.23)
      ..quadraticBezierTo(w * 0.61, h * 0.38, w * 0.46, h * 0.40);
    canvas.drawPath(leaf, paint);
  }

  @override
  bool shouldRepaint(covariant _EvoBiteLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
