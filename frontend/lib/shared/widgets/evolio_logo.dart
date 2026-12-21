import 'package:flutter/material.dart';

class EvolioLogo extends StatelessWidget {
  const EvolioLogo({
    super.key,
    this.size = 56,
    this.backgroundColor,
    this.strokeColor = const Color(0xFFCDF953),
    this.paddingFraction = 0.19,
  });

  final double size;
  final Color? backgroundColor;
  final Color strokeColor;
  final double paddingFraction;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Colors.black;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: CustomPaint(
        painter: _EvolioMarkPainter(
          color: strokeColor,
          paddingFraction: paddingFraction,
        ),
      ),
    );
  }
}

class _EvolioMarkPainter extends CustomPainter {
  const _EvolioMarkPainter({
    required this.color,
    required this.paddingFraction,
  });

  final Color color;
  final double paddingFraction;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw the exact geometric lightning-runner "E" emblem centered with
    // balanced optical padding inside the rounded square container.
    final pad = size.width * paddingFraction;
    final drawSize = size.width - pad * 2;
    Offset pt(double nx, double ny) =>
        Offset(pad + (nx / 100.0) * drawSize, pad + (ny / 100.0) * drawSize);

    final isLime = color.toARGB32() == const Color(0xFFCDF953).toARGB32() ||
        color.toARGB32() == const Color(0xFFC5FA78).toARGB32();

    final paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    if (isLime) {
      paint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFDEFF5A),
          Color(0xFFA8F518),
          Color(0xFF7CE600),
        ],
      ).createShader(Rect.fromLTWH(pad, pad, drawSize, drawSize));
    } else {
      paint.color = color;
    }

    // Head circle
    canvas.drawCircle(pt(40.8, 8.8), (8.8 / 100.0) * drawSize, paint);

    // Lightning-runner torso + top slanted E arm
    final body = Path()
      ..moveTo(pt(26.8, 23.5).dx, pt(26.8, 23.5).dy)
      ..lineTo(pt(100.0, 23.5).dx, pt(100.0, 23.5).dy)
      ..lineTo(pt(89.2, 37.2).dx, pt(89.2, 37.2).dy)
      ..lineTo(pt(37.6, 37.2).dx, pt(37.6, 37.2).dy)
      ..lineTo(pt(27.4, 51.3).dx, pt(27.4, 51.3).dy)
      ..lineTo(pt(39.8, 51.3).dx, pt(39.8, 51.3).dy)
      ..lineTo(pt(0.6, 100.0).dx, pt(0.6, 100.0).dy)
      ..lineTo(pt(17.8, 60.0).dx, pt(17.8, 60.0).dy)
      ..lineTo(pt(0.0, 60.0).dx, pt(0.0, 60.0).dy)
      ..close();
    canvas.drawPath(body, paint);

    // Middle slanted bar of E
    final midBar = Path()
      ..moveTo(pt(59.2, 49.0).dx, pt(59.2, 49.0).dy)
      ..lineTo(pt(79.6, 49.0).dx, pt(79.6, 49.0).dy)
      ..lineTo(pt(66.9, 64.6).dx, pt(66.9, 64.6).dy)
      ..lineTo(pt(46.5, 64.6).dx, pt(46.5, 64.6).dy)
      ..close();
    canvas.drawPath(midBar, paint);

    // Bottom slanted bar of E
    final bottomBar = Path()
      ..moveTo(pt(41.5, 70.5).dx, pt(41.5, 70.5).dy)
      ..lineTo(pt(62.0, 70.5).dx, pt(62.0, 70.5).dy)
      ..lineTo(pt(49.0, 86.4).dx, pt(49.0, 86.4).dy)
      ..lineTo(pt(28.5, 86.4).dx, pt(28.5, 86.4).dy)
      ..close();
    canvas.drawPath(bottomBar, paint);
  }

  @override
  bool shouldRepaint(covariant _EvolioMarkPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.paddingFraction != paddingFraction;
}
