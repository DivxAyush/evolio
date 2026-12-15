import 'package:flutter/material.dart';
import '../../core/theme/evolio_colors.dart';

class EvolioLogo extends StatelessWidget {
  const EvolioLogo({
    super.key,
    this.size = 56,
    this.backgroundColor,
    this.strokeColor = EvolioColors.limeGreen,
  });

  final double size;
  final Color? backgroundColor;
  final Color strokeColor;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? EvolioColors.charcoal;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: CustomPaint(
        painter: _EvolioMarkPainter(strokeColor: strokeColor),
      ),
    );
  }
}

class _EvolioMarkPainter extends CustomPainter {
  const _EvolioMarkPainter({required this.strokeColor});

  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.052
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.width / 2;
    final left = size.width * 0.24;
    final right = size.width * 0.76;

    // Top isometric diamond
    final topY = size.height * 0.23;
    final midTopY = size.height * 0.365;
    final midBottomY = size.height * 0.50;

    final diamond = Path()
      ..moveTo(cx, topY)
      ..lineTo(right, midTopY)
      ..lineTo(cx, midBottomY)
      ..lineTo(left, midTopY)
      ..close();
    canvas.drawPath(diamond, paint);

    // Middle chevron layer
    final layer2LeftY = size.height * 0.50;
    final layer2TipY = size.height * 0.635;
    final layer2 = Path()
      ..moveTo(left, layer2LeftY)
      ..lineTo(cx, layer2TipY)
      ..lineTo(right, layer2LeftY);
    canvas.drawPath(layer2, paint);

    // Bottom chevron layer
    final layer3LeftY = size.height * 0.635;
    final layer3TipY = size.height * 0.77;
    final layer3 = Path()
      ..moveTo(left, layer3LeftY)
      ..lineTo(cx, layer3TipY)
      ..lineTo(right, layer3LeftY);
    canvas.drawPath(layer3, paint);
  }

  @override
  bool shouldRepaint(covariant _EvolioMarkPainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor;
}
