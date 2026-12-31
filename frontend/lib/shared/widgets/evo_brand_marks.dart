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
    final stroke = (w * 0.095).clamp(1.4, 3.6);

    final bracketPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Subtle 4-corner AI food-scan viewfinder brackets.
    final corners = [
      Path()
        ..moveTo(w * 0.12, h * 0.28)
        ..lineTo(w * 0.12, h * 0.15)
        ..quadraticBezierTo(w * 0.12, h * 0.10, w * 0.17, h * 0.10)
        ..lineTo(w * 0.30, h * 0.10),
      Path()
        ..moveTo(w * 0.70, h * 0.10)
        ..lineTo(w * 0.83, h * 0.10)
        ..quadraticBezierTo(w * 0.88, h * 0.10, w * 0.88, h * 0.15)
        ..lineTo(w * 0.88, h * 0.28),
      Path()
        ..moveTo(w * 0.12, h * 0.72)
        ..lineTo(w * 0.12, h * 0.85)
        ..quadraticBezierTo(w * 0.12, h * 0.90, w * 0.17, h * 0.90)
        ..lineTo(w * 0.30, h * 0.90),
      Path()
        ..moveTo(w * 0.70, h * 0.90)
        ..lineTo(w * 0.83, h * 0.90)
        ..quadraticBezierTo(w * 0.88, h * 0.90, w * 0.88, h * 0.85)
        ..lineTo(w * 0.88, h * 0.72),
    ];
    for (final c in corners) {
      canvas.drawPath(c, bracketPaint);
    }

    // Crisp filled bitten-fruit emblem inside the scanner frame (Path.combine cuts bite cleanly).
    final fruitBody = Path()
      ..moveTo(w * 0.50, h * 0.36)
      ..cubicTo(w * 0.58, h * 0.33, w * 0.72, h * 0.37, w * 0.72, h * 0.55)
      ..cubicTo(w * 0.72, h * 0.71, w * 0.62, h * 0.80, w * 0.54, h * 0.79)
      ..quadraticBezierTo(w * 0.50, h * 0.77, w * 0.46, h * 0.79)
      ..cubicTo(w * 0.38, h * 0.80, w * 0.28, h * 0.71, w * 0.28, h * 0.55)
      ..cubicTo(w * 0.28, h * 0.37, w * 0.42, h * 0.33, w * 0.50, h * 0.36)
      ..close();

    final biteCutout = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(w * 0.73, h * 0.51),
          radius: w * 0.115,
        ),
      );

    final bittenFruit = Path.combine(
      PathOperation.difference,
      fruitBody,
      biteCutout,
    );

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(bittenFruit, fillPaint);

    // Sleek tilted leaf above the fruit.
    final leaf = Path()
      ..moveTo(w * 0.50, h * 0.32)
      ..quadraticBezierTo(w * 0.51, h * 0.20, w * 0.63, h * 0.20)
      ..quadraticBezierTo(w * 0.60, h * 0.32, w * 0.50, h * 0.32)
      ..close();
    canvas.drawPath(leaf, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _EvoBiteLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
