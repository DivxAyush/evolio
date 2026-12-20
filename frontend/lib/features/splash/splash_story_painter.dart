import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/evolio_colors.dart';

/// Deterministic seed helper so every particle/tile is stable across repaints
/// without allocating Random objects on each frame.
double _hash(int seed) {
  final x = math.sin(seed * 127.1 + 311.7) * 43758.5453123;
  return x - x.floorToDouble();
}

double _interval(double t, double begin, double end, [Curve curve = Curves.linear]) {
  if (t <= begin) return 0.0;
  if (t >= end) return 1.0;
  final raw = ((t - begin) / (end - begin)).clamp(0.0, 1.0).toDouble();
  return curve.transform(raw);
}

double _lerpDouble(double a, double b, double t) => a + (b - a) * t;

class _ParticleSeed {
  const _ParticleSeed({
    required this.xNorm,
    required this.baseYNorm,
    required this.speed,
    required this.driftPhase,
    required this.alphaBase,
    required this.radius,
    required this.isDiamond,
    required this.isRing,
    required this.colorSlot,
  });

  final double xNorm;
  final double baseYNorm;
  final double speed;
  final double driftPhase;
  final double alphaBase;
  final double radius;
  final bool isDiamond;
  final bool isRing;
  final int colorSlot;
}

final List<_ParticleSeed> _kParticles = List<_ParticleSeed>.generate(26, (i) {
  return _ParticleSeed(
    xNorm: _hash(i * 11 + 3),
    baseYNorm: _hash(i * 19 + 7),
    speed: 0.28 + _hash(i * 23 + 13) * 0.48,
    driftPhase: _hash(i * 29 + 5) * math.pi * 2,
    alphaBase: 0.14 + _hash(i * 37) * 0.32,
    radius: 1.6 + _hash(i * 41) * 2.6,
    isDiamond: i % 3 == 0,
    isRing: i % 5 == 0,
    colorSlot: i % 4 == 0 ? 0 : (i % 2 == 0 ? 1 : 2),
  );
}, growable: false);

/// Full-viewport procedural vector/SVG-style story animation for Evolio's splash.
///
/// Visual narrative (0.0 -> 1.0):
/// - Act 1 (0.00 - 0.28): Dark obsidian awakens into deep teal-emerald; full-screen
///   blueprint grid, diagonal light rays, and expanding seed pulses fill the screen.
/// - Act 2 (0.16 - 0.60): A diagonal wave of achievement tiles turns green across
///   the whole viewport while dual Stridio GPS ribbons and three vector pillar
///   medallions (Task Check, Nutrition Leaf, Athletic Stride) sweep in from the
///   screen corners.
/// - Act 3 (0.54 - 0.78): Convergence triggers a full-screen lime shockwave bloom,
///   radial burst rays, rising growth particles, and expanding wireframe echoes.
/// - Act 4 (0.60 - 1.00): Evolio's geometric lightning-runner "E" emblem reveals
///   itself piece-by-piece, shifts into #CDF953, and catches a diagonal sheen
///   while the full screen breathes softly.
class SplashStoryPainter extends CustomPainter {
  const SplashStoryPainter({
    required this.progress,
    required this.ambient,
    required this.heroCenterY,
    required this.heroMarkSize,
    required this.isWaiting,
    this.safePadding = EdgeInsets.zero,
  });

  final double progress;
  final double ambient;
  final double heroCenterY;
  final double heroMarkSize;
  final bool isWaiting;
  final EdgeInsets safePadding;

  // Color choreography tokens: Obsidian -> Midnight Teal -> Emerald -> Lime
  static const Color _obsidian = Color(0xFF0E1012);
  static const Color _matteFinal = Color(0xFF101010);
  static const Color _deepTeal = Color(0xFF0A2622);
  static const Color _deepForest = Color(0xFF112C1D);
  static const Color _aquaMint = Color(0xFF2FD4A4);
  static const Color _emerald = Color(0xFF28B463);
  static const Color _brightMint = Color(0xFF72F092);
  static const Color _lime = EvolioColors.limeGreen; // #C5FA78
  static const Color _limeCore = Color(0xFFE7FFB8);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final t = progress.clamp(0.0, 1.0).toDouble();
    final cx = size.width * 0.5;
    final cy = heroCenterY.clamp(size.height * 0.22, size.height * 0.65).toDouble();
    final heroCenter = Offset(cx, cy);
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    final ambientWave = math.sin(ambient * math.pi * 2);

    final activeAccent = _computeActiveAccent(t);

    _drawBackgroundAtmosphere(canvas, size, heroCenter, diag, t, ambientWave);
    _drawArchitecturalGrid(canvas, size, heroCenter, diag, t, activeAccent, ambientWave);
    _drawDiagonalAuroraShafts(canvas, size, t, activeAccent, ambientWave);
    _drawAchievementTileWave(canvas, size, heroCenter, t, ambientWave);
    _drawSeedAndShockwaveRings(canvas, heroCenter, diag, t, activeAccent, ambientWave);
    _drawRunningRouteRibbons(canvas, size, heroCenter, t, activeAccent);
    _drawPillarOrbiters(canvas, size, heroCenter, t);
    _drawConvergenceBurstRays(canvas, heroCenter, diag, t);
    _drawRisingParticles(canvas, size, t, ambient, activeAccent);
    _drawHeroWireframeEcho(canvas, heroCenter, t, activeAccent);
    _drawHeroEvolioMark(canvas, heroCenter, t, activeAccent, ambientWave);
    _drawCornerAtmosphereFrame(canvas, size, t, ambientWave);
  }

  /// Smooth color progression of the primary glowing green accent across the story.
  Color _computeActiveAccent(double t) {
    if (t < 0.28) {
      return Color.lerp(_aquaMint, _emerald, _interval(t, 0.05, 0.28, Curves.easeInOut))!;
    }
    if (t < 0.58) {
      return Color.lerp(_emerald, _brightMint, _interval(t, 0.28, 0.58, Curves.easeInOut))!;
    }
    return Color.lerp(_brightMint, _lime, _interval(t, 0.58, 0.80, Curves.easeOutCubic))!;
  }

  /// Full-bleed color-shifting dark atmosphere gradient from edge to edge.
  void _drawBackgroundAtmosphere(
    Canvas canvas,
    Size size,
    Offset center,
    double diag,
    double t,
    double ambientWave,
  ) {
    final rect = Offset.zero & size;

    // Base color morphs smoothly from Android launch_bg (#0E1012) through teal/forest to #101010.
    Color baseColor = _obsidian;
    if (t < 0.30) {
      baseColor = Color.lerp(_obsidian, _deepTeal, _interval(t, 0.0, 0.30, Curves.easeOutCubic))!;
    } else if (t < 0.60) {
      baseColor = Color.lerp(_deepTeal, _deepForest, _interval(t, 0.30, 0.60, Curves.easeInOut))!;
    } else {
      baseColor = Color.lerp(_deepForest, _matteFinal, _interval(t, 0.60, 0.92, Curves.easeOutCubic))!;
    }

    canvas.drawRect(rect, Paint()..color = baseColor);

    // Sweeping full-screen vertical mood gradient (top deep teal/emerald tint, bottom warm forest/lime floor).
    final topGlowStrength = (1.0 - _interval(t, 0.65, 1.0)) * 0.28 + 0.08;
    final bottomGlowStrength = math.sin(_interval(t, 0.12, 0.95) * math.pi) * 0.26;
    final topTint = Color.lerp(_aquaMint, _emerald, _interval(t, 0.1, 0.55))!;
    final bottomTint = Color.lerp(_emerald, _lime, _interval(t, 0.35, 0.85))!;

    final washPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(size.width * 0.15, 0),
        Offset(size.width * 0.85, size.height),
        [
          topTint.withValues(alpha: topGlowStrength * 0.42),
          Colors.transparent,
          bottomTint.withValues(alpha: bottomGlowStrength * 0.48),
        ],
        const [0.0, 0.52, 1.0],
      );
    canvas.drawRect(rect, washPaint);

    // Act 3 luminous green-lime central bloom pulsing across the whole screen.
    final bloomIn = _interval(t, 0.42, 0.62, Curves.easeOutCubic);
    final bloomSettle = _interval(t, 0.62, 0.96, Curves.easeOutCubic);
    final breathing = isWaiting ? 0.035 * ambientWave : 0.02 * ambientWave;
    final bloomAlpha = (bloomIn * 0.34) - (bloomSettle * 0.20) +
        (_interval(t, 0.04, 0.24) * 0.10) +
        breathing;

    if (bloomAlpha > 0.002) {
      final haloRadius = diag * _lerpDouble(0.28, 0.62, bloomIn) * (1.0 + ambientWave * 0.02);
      final haloColor = Color.lerp(_emerald, _lime, _interval(t, 0.45, 0.72))!;
      final haloPaint = Paint()
        ..shader = ui.Gradient.radial(
          center,
          haloRadius,
          [
            haloColor.withValues(alpha: bloomAlpha.clamp(0.0, 0.42).toDouble()),
            _emerald.withValues(alpha: (bloomAlpha * 0.36).clamp(0.0, 0.18).toDouble()),
            Colors.transparent,
          ],
          const [0.0, 0.46, 1.0],
        );
      canvas.drawRect(rect, haloPaint);
    }

    // Secondary edge ambient light from top-right during Act 2 and bottom-left during Act 4.
    final orbT = _interval(t, 0.08, 0.85);
    if (orbT > 0.0 && orbT < 1.0) {
      final orbPos = Offset(
        _lerpDouble(size.width * 0.88, size.width * 0.18, orbT),
        _lerpDouble(size.height * 0.14, size.height * 0.82, orbT),
      );
      final orbAlpha = math.sin(orbT * math.pi) * 0.18;
      final orbPaint = Paint()
        ..shader = ui.Gradient.radial(
          orbPos,
          size.shortestSide * 0.75,
          [
            _aquaMint.withValues(alpha: orbAlpha),
            Colors.transparent,
          ],
        );
      canvas.drawRect(rect, orbPaint);
    }

    // Soft bottom vignette horizon glow matching Evolio lime after the mark lands.
    final finalHorizon = _interval(t, 0.68, 0.96, Curves.easeOutCubic);
    if (finalHorizon > 0.0) {
      final horizonPaint = Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.5, size.height * 1.02),
          size.width * 0.95,
          [
            _lime.withValues(alpha: (0.10 + ambientWave * 0.018) * finalHorizon),
            _emerald.withValues(alpha: 0.045 * finalHorizon),
            Colors.transparent,
          ],
          const [0.0, 0.42, 1.0],
        );
      canvas.drawRect(rect, horizonPaint);
    }
  }

  /// Subtle full-viewport architectural blueprint grid that ripples awake from center.
  void _drawArchitecturalGrid(
    Canvas canvas,
    Size size,
    Offset center,
    double diag,
    double t,
    Color accent,
    double ambientWave,
  ) {
    final reveal = _interval(t, 0.02, 0.30, Curves.easeOutCubic);
    final fadeOut = _interval(t, 0.68, 1.0, Curves.easeInOut);
    final baseAlpha = reveal * _lerpDouble(0.11, 0.036, fadeOut);
    if (baseAlpha <= 0.004) return;

    final step = (size.shortestSide / 10.5).clamp(32.0, 46.0).toDouble();
    final linePaint = Paint()
      ..color = accent.withValues(alpha: baseAlpha)
      ..strokeWidth = 0.7;

    final revealRadius = diag * 0.68 * reveal;

    // Vertical grid lines
    for (double x = center.dx % step; x <= size.width; x += step) {
      final dx = (x - center.dx).abs();
      if (dx > revealRadius) continue;
      final fade = (1.0 - dx / (diag * 0.65)).clamp(0.0, 1.0).toDouble();
      linePaint.color = accent.withValues(alpha: baseAlpha * fade * 0.95);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }

    // Horizontal grid lines
    for (double y = center.dy % step; y <= size.height; y += step) {
      final dy = (y - center.dy).abs();
      if (dy > revealRadius) continue;
      final fade = (1.0 - dy / (diag * 0.65)).clamp(0.0, 1.0).toDouble();
      linePaint.color = accent.withValues(alpha: baseAlpha * fade * 0.95);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Subtle glowing intersection crosses on every second step during Acts 1-3.
    final crossAlpha = reveal * (1.0 - fadeOut * 0.75) * (0.16 + 0.02 * ambientWave);
    if (crossAlpha > 0.01) {
      final crossPaint = Paint()
        ..color = accent.withValues(alpha: crossAlpha)
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;

      final bigStep = step * 2;
      final startX = (center.dx % bigStep) - bigStep;
      final startY = (center.dy % bigStep) - bigStep;
      for (double x = startX; x <= size.width + bigStep; x += bigStep) {
        for (double y = startY; y <= size.height + bigStep; y += bigStep) {
          final dist = (Offset(x, y) - center).distance;
          if (dist > revealRadius || dist < heroMarkSize * 0.85) continue;
          final falloff = (1.0 - dist / (diag * 0.62)).clamp(0.0, 1.0).toDouble();
          crossPaint.color = accent.withValues(alpha: crossAlpha * falloff);
          canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), crossPaint);
          canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), crossPaint);
        }
      }
    }
  }

  /// Diagonal sweeping aurora shafts gliding edge-to-edge across the entire viewport.
  void _drawDiagonalAuroraShafts(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double ambientWave,
  ) {
    final active = math.sin(_interval(t, 0.0, 0.88) * math.pi);
    if (active <= 0.02) return;

    canvas.save();
    final sweep = _lerpDouble(-size.width * 0.45, size.width * 1.15, _interval(t, 0.0, 0.82, Curves.easeInOutCubic));
    final beamWidth = size.width * 0.34;
    final beamRect = Rect.fromLTWH(sweep - beamWidth * 0.5, -size.height * 0.25, beamWidth, size.height * 1.5);

    canvas.translate(size.width * 0.5, size.height * 0.5);
    canvas.rotate(-0.42);
    canvas.translate(-size.width * 0.5, -size.height * 0.5);

    final beamPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(beamRect.left, 0),
        Offset(beamRect.right, 0),
        [
          Colors.transparent,
          accent.withValues(alpha: 0.095 * active),
          _lime.withValues(alpha: 0.05 * active * (1.0 + 0.2 * ambientWave)),
          Colors.transparent,
        ],
        const [0.0, 0.45, 0.68, 1.0],
      );
    canvas.drawRect(beamRect, beamPaint);
    canvas.restore();

    // Subtle secondary counter-shaft during Act 2.
    final beam2T = _interval(t, 0.18, 0.72, Curves.easeInOut);
    if (beam2T > 0.0 && beam2T < 1.0) {
      final alpha2 = math.sin(beam2T * math.pi) * 0.065;
      canvas.save();
      final x2 = _lerpDouble(size.width * 1.2, -size.width * 0.25, beam2T);
      final w2 = size.width * 0.22;
      canvas.translate(size.width * 0.5, size.height * 0.5);
      canvas.rotate(0.55);
      canvas.translate(-size.width * 0.5, -size.height * 0.5);
      final p2 = Paint()
        ..shader = ui.Gradient.linear(
          Offset(x2 - w2 * 0.5, 0),
          Offset(x2 + w2 * 0.5, 0),
          [
            Colors.transparent,
            _emerald.withValues(alpha: alpha2),
            Colors.transparent,
          ],
        );
      canvas.drawRect(
        Rect.fromLTWH(x2 - w2 * 0.5, -size.height * 0.35, w2, size.height * 1.7),
        p2,
      );
      canvas.restore();
    }
  }

  /// Full-screen achievement calendar matrix that ripples green from bottom-left
  /// to top-right — directly symbolizing Evolio's green = ACHIEVED streak story.
  void _drawAchievementTileWave(
    Canvas canvas,
    Size size,
    Offset heroCenter,
    double t,
    double ambientWave,
  ) {
    final envelope = _interval(t, 0.10, 0.24, Curves.easeOutCubic) *
        (1.0 - _interval(t, 0.58, 0.80, Curves.easeInCubic));
    if (envelope <= 0.01) return;

    const cols = 7;
    final horizontalPad = size.width * 0.07;
    final availW = size.width - horizontalPad * 2;
    final gap = (availW * 0.026).clamp(6.0, 12.0).toDouble();
    final tileSize = (availW - gap * (cols - 1)) / cols;
    final step = tileSize + gap;
    final rows = ((size.height * 0.90) / step).ceil().clamp(6, 15).toInt();
    final gridH = rows * tileSize + (rows - 1) * gap;
    final startX = horizontalPad;
    final startY = (size.height - gridH) * 0.5;

    final waveFront = _lerpDouble(-0.22, 1.38, _interval(t, 0.14, 0.62, Curves.easeInOutCubic));
    final radius = Radius.circular((tileSize * 0.26).clamp(6.0, 12.0).toDouble());
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    final checkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final checkPath = Path();

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final seed = r * 31 + c * 17;
        final cx = startX + c * step + tileSize * 0.5;
        final cy = startY + r * step + tileSize * 0.5;

        // Clearer breathing room right behind the central hero mark so the focal point stays crisp.
        final distToHero = (Offset(cx, cy) - heroCenter).distance;
        final heroMask = _interval(distToHero, heroMarkSize * 0.45, heroMarkSize * 1.55);

        // Diagonal coordinate from bottom-left (0) to top-right (1).
        final diagCoord = ((c / (cols - 1)) * 0.52 + (1.0 - r / math.max(1, rows - 1)) * 0.48);
        final passed = (waveFront - diagCoord);

        // Some tiles stay neutral to evoke a realistic calendar turning green day by day.
        final willAchieve = _hash(seed) > 0.18;

        final tileRect = Rect.fromCenter(
          center: Offset(cx, cy),
          width: tileSize,
          height: tileSize,
        );

        final neutralAlpha = 0.045 * envelope * (0.45 + 0.55 * heroMask);
        fillPaint.color = const Color(0xFFFFFFFF).withValues(alpha: neutralAlpha * 0.45);
        strokePaint.color = const Color(0xFFFFFFFF).withValues(alpha: neutralAlpha * 1.15);

        if (passed > 0.0 && willAchieve) {
          final ignite = (passed / 0.18).clamp(0.0, 1.0).toDouble();
          final crest = math.max(0.0, 1.0 - (passed - 0.08).abs() / 0.16);
          final tileColor = Color.lerp(
            _emerald,
            _lime,
            (crest * 0.85 + _interval(t, 0.36, 0.62) * 0.45).clamp(0.0, 1.0).toDouble(),
          )!;
          final alpha = (0.06 + ignite * 0.11 + crest * 0.16 + ambientWave * 0.01) *
              envelope *
              (0.35 + 0.65 * heroMask);

          final scale = 1.0 + crest * 0.08;
          final rrect = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, cy),
              width: tileSize * scale,
              height: tileSize * scale,
            ),
            radius,
          );
          fillPaint.color = tileColor.withValues(alpha: alpha);
          canvas.drawRRect(rrect, fillPaint);

          strokePaint.color = tileColor.withValues(alpha: (alpha * 1.85).clamp(0.0, 0.48).toDouble());
          canvas.drawRRect(rrect, strokePaint);

          // Tiny checkmark inside crest tiles for storytelling clarity.
          if (crest > 0.45 && heroMask > 0.65 && _hash(seed + 7) > 0.55) {
            checkPaint.color = _limeCore.withValues(alpha: crest * envelope * 0.55);
            final s = tileSize * 0.22;
            checkPath
              ..reset()
              ..moveTo(cx - s * 0.85, cy + s * 0.05)
              ..lineTo(cx - s * 0.15, cy + s * 0.72)
              ..lineTo(cx + s * 0.9, cy - s * 0.65);
            canvas.drawPath(checkPath, checkPaint);
          }
        } else {
          final rrect = RRect.fromRectAndRadius(tileRect, radius);
          canvas.drawRRect(rrect, fillPaint);
          canvas.drawRRect(rrect, strokePaint);
        }
      }
    }
  }

  /// Expanding edge-to-edge seed pulses (Act 1) and dramatic lime shockwave (Act 3).
  void _drawSeedAndShockwaveRings(
    Canvas canvas,
    Offset center,
    double diag,
    double t,
    Color accent,
    double ambientWave,
  ) {
    // Act 1 seed core & two soft teal pulse rings reaching beyond the viewport.
    final seedAlpha = _interval(t, 0.0, 0.10, Curves.easeOut) *
        (1.0 - _interval(t, 0.42, 0.60));
    if (seedAlpha > 0.01) {
      for (int i = 0; i < 2; i++) {
        final rt = _interval(t, 0.02 + i * 0.09, 0.48 + i * 0.09, Curves.easeOutCubic);
        if (rt <= 0.0 || rt >= 1.0) continue;
        final radius = _lerpDouble(8.0, diag * 0.66, rt);
        final alpha = (1.0 - rt) * 0.34 * seedAlpha;
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = accent.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _lerpDouble(2.4, 0.8, rt),
        );
      }

      // Luminous seed point at the very beginning before ribbons split outward.
      final coreScale = 1.0 + math.sin(_interval(t, 0.0, 0.25) * math.pi) * 0.6;
      canvas.drawCircle(
        center,
        14.0 * coreScale,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            18.0 * coreScale,
            [
              _limeCore.withValues(alpha: 0.72 * seedAlpha),
              _aquaMint.withValues(alpha: 0.32 * seedAlpha),
              Colors.transparent,
            ],
          ),
      );
      canvas.drawCircle(
        center,
        3.5 * coreScale,
        Paint()..color = _limeCore.withValues(alpha: 0.9 * seedAlpha),
      );
    }

    // Act 3 convergence lime shockwave sweeping past all four screen corners.
    // Layered soft strokes deliver an optical glow without an offscreen blur pass.
    final wave1 = _interval(t, 0.56, 0.88, Curves.easeOutQuart);
    if (wave1 > 0.0 && wave1 < 1.0) {
      final r1 = _lerpDouble(heroMarkSize * 0.2, diag * 0.78, wave1);
      final alpha1 = (1.0 - wave1) * 0.72;
      canvas.drawCircle(
        center,
        r1,
        Paint()
          ..color = _lime.withValues(alpha: alpha1 * 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lerpDouble(24.0, 4.0, wave1),
      );
      canvas.drawCircle(
        center,
        r1,
        Paint()
          ..color = _lime.withValues(alpha: alpha1 * 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lerpDouble(10.0, 2.0, wave1),
      );
      canvas.drawCircle(
        center,
        r1,
        Paint()
          ..color = _limeCore.withValues(alpha: alpha1 * 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lerpDouble(3.0, 0.8, wave1),
      );
    }

    final wave2 = _interval(t, 0.61, 0.95, Curves.easeOutCubic);
    if (wave2 > 0.0 && wave2 < 1.0) {
      final r2 = _lerpDouble(heroMarkSize * 0.3, diag * 0.72, wave2);
      final alpha2 = (1.0 - wave2) * 0.42;
      canvas.drawCircle(
        center,
        r2,
        Paint()
          ..color = _emerald.withValues(alpha: alpha2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lerpDouble(2.0, 0.6, wave2),
      );
    }

    // Act 4 subtle orbital halo ring that softly breathes around the final emblem.
    final settledRing = _interval(t, 0.70, 0.95, Curves.easeOutCubic);
    if (settledRing > 0.0) {
      final orbitR = heroMarkSize * (1.28 + ambientWave * 0.03);
      canvas.drawCircle(
        center,
        orbitR,
        Paint()
          ..color = _lime.withValues(alpha: 0.09 * settledRing)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
      // Rotating luminous arc segment on the subtle outer orbit.
      final arcAngle = ambient * math.pi * 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: orbitR),
        arcAngle,
        math.pi * 0.42,
        false,
        Paint()
          ..color = _lime.withValues(alpha: (isWaiting ? 0.55 : 0.30) * settledRing)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Dual full-screen Stridio-inspired GPS running ribbons flowing from screen edges
  /// into the central hero convergence point, shifting Teal -> Emerald -> Lime.
  void _drawRunningRouteRibbons(
    Canvas canvas,
    Size size,
    Offset heroCenter,
    double t,
    Color activeAccent,
  ) {
    final drawIn = _interval(t, 0.16, 0.58, Curves.easeInOutCubic);
    final tailShrink = _interval(t, 0.44, 0.74, Curves.easeInCubic);
    if (drawIn <= 0.0 || tailShrink >= 1.0) return;

    final fade = 1.0 - _interval(t, 0.58, 0.76, Curves.easeOut);
    final startFrac = (tailShrink * 0.92).clamp(0.0, 0.98).toDouble();
    final endFrac = drawIn.clamp(0.0, 1.0).toDouble();
    if (endFrac <= startFrac + 0.004) return;

    // Primary ascending athletic trail sweeping from bottom-left edge across screen width.
    final primaryPath = Path()
      ..moveTo(-size.width * 0.08, size.height * 0.90)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.78,
        size.width * 0.04,
        size.height * 0.46,
        size.width * 0.36,
        size.height * 0.56,
      )
      ..cubicTo(
        size.width * 0.66,
        size.height * 0.66,
        size.width * 0.92,
        size.height * 0.58,
        size.width * 0.84,
        size.height * 0.30,
      )
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.14,
        heroCenter.dx + size.width * 0.16,
        heroCenter.dy - size.height * 0.06,
        heroCenter.dx,
        heroCenter.dy,
      );

    // Secondary counter-ribbon curving from top-right edge gracefully into center.
    final secondaryPath = Path()
      ..moveTo(size.width * 1.08, size.height * 0.12)
      ..cubicTo(
        size.width * 0.74,
        size.height * 0.06,
        size.width * 0.86,
        size.height * 0.32,
        size.width * 0.52,
        size.height * 0.24,
      )
      ..cubicTo(
        size.width * 0.20,
        size.height * 0.16,
        size.width * 0.08,
        size.height * 0.38,
        heroCenter.dx,
        heroCenter.dy,
      );

    final primaryShader = ui.Gradient.linear(
      Offset(0, size.height * 0.9),
      Offset(size.width, size.height * 0.15),
      [
        _aquaMint.withValues(alpha: 0.75 * fade),
        _emerald.withValues(alpha: 0.92 * fade),
        _lime.withValues(alpha: 1.0 * fade),
      ],
      const [0.0, 0.5, 1.0],
    );

    // Extract the visible ribbon segment ONCE, then render soft multi-width glow
    // and crisp core strokes without calling computeMetrics() twice or running blur.
    final extracted = _extractPartialPath(primaryPath, startFrac, endFrac);
    final head1 = extracted.head;
    if (extracted.path != null) {
      canvas.drawPath(
        extracted.path!,
        Paint()
          ..color = activeAccent.withValues(alpha: 0.12 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        extracted.path!,
        Paint()
          ..color = activeAccent.withValues(alpha: 0.25 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        extracted.path!,
        Paint()
          ..shader = primaryShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // Subtle secondary counter-ribbon.
    final secStart = (tailShrink * 0.95).clamp(0.0, 0.98).toDouble();
    final secEnd = _interval(t, 0.22, 0.60, Curves.easeInOutCubic);
    Offset? head2;
    if (secEnd > secStart + 0.004) {
      head2 = _drawPartialPath(
        canvas,
        secondaryPath,
        secStart,
        secEnd,
        Paint()
          ..color = Color.lerp(_aquaMint, _lime, secEnd)!.withValues(alpha: 0.58 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round,
      );
    }

    // Glowing comet heads at the leading tips of both running routes.
    if (head1 != null && fade > 0.05) {
      _drawBeaconDot(canvas, head1, activeAccent, fade, radius: 5.0);
    }
    if (head2 != null && fade > 0.05) {
      _drawBeaconDot(canvas, head2, _limeCore, fade * 0.85, radius: 3.6);
    }
  }

  /// Three clean vector pillar icons flying in from the outer screen corners along
  /// curved paths: Task Check (top-left), Nutrition Leaf+Ring (top-right), Stridio
  /// Stride Peak (bottom-right). They fuse at the hero center to build the logo.
  void _drawPillarOrbiters(Canvas canvas, Size size, Offset heroCenter, double t) {
    final moveT = _interval(t, 0.20, 0.60, Curves.easeInOutCubic);
    if (moveT <= 0.0 || moveT >= 1.0) return;

    final appear = _interval(t, 0.20, 0.30, Curves.easeOutCubic);
    final mergeFade = 1.0 - _interval(t, 0.54, 0.61, Curves.easeIn);
    final alpha = appear * mergeFade;
    if (alpha <= 0.01) return;

    // 1. Top-left -> Center (Task Check / Habits)
    final p1 = _evalCubic(
      Offset(-24, size.height * 0.16),
      Offset(size.width * 0.26, size.height * 0.08),
      Offset(size.width * 0.16, heroCenter.dy + 20),
      heroCenter,
      moveT,
    );
    _drawPillarMedallion(
      canvas,
      p1,
      _emerald,
      alpha,
      scale: _lerpDouble(0.85, 1.05, math.sin(moveT * math.pi)) * _lerpDouble(1.0, 0.45, _interval(t, 0.52, 0.60)),
      kind: 0,
    );

    // 2. Top-right -> Center (Nutrition / Leaf + Macro Ring)
    final p2 = _evalCubic(
      Offset(size.width + 24, size.height * 0.24),
      Offset(size.width * 0.78, size.height * 0.12),
      Offset(size.width * 0.86, heroCenter.dy - 14),
      heroCenter,
      moveT,
    );
    _drawPillarMedallion(
      canvas,
      p2,
      _brightMint,
      alpha,
      scale: _lerpDouble(0.85, 1.05, math.sin(moveT * math.pi)) * _lerpDouble(1.0, 0.45, _interval(t, 0.52, 0.60)),
      kind: 1,
    );

    // 3. Bottom-right -> Center (Stridio / Athletic Peak)
    final p3 = _evalCubic(
      Offset(size.width + 22, size.height * 0.82),
      Offset(size.width * 0.78, size.height * 0.72),
      Offset(size.width * 0.68, heroCenter.dy + size.height * 0.16),
      heroCenter,
      moveT,
    );
    _drawPillarMedallion(
      canvas,
      p3,
      _lime,
      alpha,
      scale: _lerpDouble(0.85, 1.05, math.sin(moveT * math.pi)) * _lerpDouble(1.0, 0.45, _interval(t, 0.52, 0.60)),
      kind: 2,
    );

    // Faint curved tether lines linking the three flying pillars to the convergence core.
    final tetherAlpha = alpha * 0.28;
    final tetherPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final entry in [(p1, _emerald), (p2, _brightMint), (p3, _lime)]) {
      tetherPaint.shader = ui.Gradient.linear(
        entry.$1,
        heroCenter,
        [
          entry.$2.withValues(alpha: tetherAlpha),
          _lime.withValues(alpha: tetherAlpha * 0.15),
        ],
      );
      canvas.drawLine(entry.$1, heroCenter, tetherPaint);
    }
  }

  void _drawPillarMedallion(
    Canvas canvas,
    Offset center,
    Color color,
    double alpha, {
    required double scale,
    required int kind,
  }) {
    final radius = 21.0 * scale;
    if (radius <= 2.0) return;

    // Soft glow halo.
    canvas.drawCircle(
      center,
      radius * 1.9,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius * 1.9,
          [
            color.withValues(alpha: 0.30 * alpha),
            Colors.transparent,
          ],
        ),
    );

    // Dark glass medallion body.
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF131915).withValues(alpha: 0.90 * alpha),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.85 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final iconPaint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final s = radius * 0.48;
    if (kind == 0) {
      // Task Checkmark glyph
      final path = Path()
        ..moveTo(center.dx - s * 0.85, center.dy + s * 0.05)
        ..lineTo(center.dx - s * 0.18, center.dy + s * 0.70)
        ..lineTo(center.dx + s * 0.88, center.dy - s * 0.62);
      canvas.drawPath(path, iconPaint);
    } else if (kind == 1) {
      // Nutrition Macro Ring + Leaf vein
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: s * 0.92),
        -math.pi * 0.4,
        math.pi * 1.42,
        false,
        iconPaint,
      );
      final leaf = Path()
        ..moveTo(center.dx - s * 0.35, center.dy + s * 0.38)
        ..quadraticBezierTo(center.dx + s * 0.08, center.dy - s * 0.50, center.dx + s * 0.42, center.dy - s * 0.38)
        ..quadraticBezierTo(center.dx + s * 0.34, center.dy + s * 0.25, center.dx - s * 0.35, center.dy + s * 0.38);
      canvas.drawPath(leaf, iconPaint);
    } else {
      // Athletic Stridio Peak / Chevron glyph
      final stride = Path()
        ..moveTo(center.dx - s * 0.88, center.dy + s * 0.48)
        ..lineTo(center.dx - s * 0.15, center.dy - s * 0.56)
        ..lineTo(center.dx + s * 0.28, center.dy + s * 0.20)
        ..lineTo(center.dx + s * 0.88, center.dy - s * 0.50);
      canvas.drawPath(stride, iconPaint);
    }
  }

  /// Crisp radial burst rays radiating across the screen when the logo ignites.
  void _drawConvergenceBurstRays(Canvas canvas, Offset center, double diag, double t) {
    final rt = _interval(t, 0.56, 0.82, Curves.easeOutCubic);
    if (rt <= 0.0 || rt >= 1.0) return;

    final alpha = math.sin(rt * math.pi) * 0.42;
    const count = 12;
    final rayPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + 0.18;
      final isMajor = i % 2 == 0;
      final inner = heroMarkSize * 0.52 + diag * 0.22 * rt;
      final len = (isMajor ? 72.0 : 40.0) * (1.0 - rt * 0.55);
      final p1 = Offset(center.dx + math.cos(angle) * inner, center.dy + math.sin(angle) * inner);
      final p2 = Offset(center.dx + math.cos(angle) * (inner + len), center.dy + math.sin(angle) * (inner + len));

      rayPaint
        ..color = (isMajor ? _limeCore : _emerald).withValues(alpha: alpha * (isMajor ? 0.95 : 0.6))
        ..strokeWidth = isMajor ? 1.8 : 1.1;
      canvas.drawLine(p1, p2, rayPaint);
    }
  }

  /// Minimal geometric growth particles rising smoothly across the entire screen.
  void _drawRisingParticles(
    Canvas canvas,
    Size size,
    double t,
    double ambient,
    Color activeAccent,
  ) {
    final envelope = _interval(t, 0.24, 0.45) * _lerpDouble(1.0, 0.52, _interval(t, 0.72, 1.0));
    if (envelope <= 0.01) return;

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final seed in _kParticles) {
      final yLoop = (seed.baseYNorm - (t * seed.speed + ambient * 0.14)) % 1.0;
      final yNorm = yLoop < 0 ? yLoop + 1.0 : yLoop;
      final x = seed.xNorm * size.width + math.sin(t * 5.0 + seed.driftPhase) * 10.0;
      final y = yNorm * size.height;

      // Soft edge fade top & bottom.
      final edgeFade = math.sin(yNorm * math.pi).clamp(0.0, 1.0).toDouble();
      final pAlpha = seed.alphaBase * envelope * edgeFade;
      final r = seed.radius;
      final color = seed.colorSlot == 0
          ? _lime
          : (seed.colorSlot == 1 ? activeAccent : _emerald);

      if (seed.isRing) {
        ringPaint.color = color.withValues(alpha: pAlpha * 0.9);
        canvas.drawCircle(Offset(x, y), r * 1.35, ringPaint);
      } else if (seed.isDiamond) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(math.pi / 4);
        fillPaint.color = color.withValues(alpha: pAlpha);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: r * 1.7, height: r * 1.7),
          fillPaint,
        );
        canvas.restore();
      } else {
        fillPaint.color = color.withValues(alpha: pAlpha);
        canvas.drawCircle(Offset(x, y), r, fillPaint);
      }
    }
  }

  /// Expanding rounded-square echo around the hero mark during Act 3.
  void _drawHeroWireframeEcho(Canvas canvas, Offset center, double t, Color accent) {
    for (int i = 0; i < 2; i++) {
      final et = _interval(t, 0.59 + i * 0.06, 0.88 + i * 0.06, Curves.easeOutCubic);
      if (et <= 0.0 || et >= 1.0) continue;

      final scale = _lerpDouble(1.0, 2.15 + i * 0.35, et);
      final echoSize = heroMarkSize * scale;
      final alpha = (1.0 - et) * 0.28;
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: echoSize, height: echoSize),
        Radius.circular(echoSize * 0.24),
      );

      canvas.drawRRect(
        rrect,
        Paint()
          ..color = Color.lerp(accent, _lime, et)!.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  /// Draws the official Evolio rounded squircle & geometric lightning-runner "E"
  /// emblem matching assets/branding/evolio_logo.svg with staged stroke/fill reveal,
  /// color morphing into #CDF953, and a diagonal specular sheen.
  void _drawHeroEvolioMark(
    Canvas canvas,
    Offset center,
    double t,
    Color activeAccent,
    double ambientWave,
  ) {
    final containerIn = _interval(t, 0.57, 0.74, Curves.easeOutBack);
    if (containerIn <= 0.001) return;

    final containerAlpha = _interval(t, 0.57, 0.69, Curves.easeOutCubic);
    final boxSize = heroMarkSize * _lerpDouble(0.76, 1.0, containerIn);
    final rect = Rect.fromCenter(center: center, width: boxSize, height: boxSize);
    final cornerRadius = Radius.circular(boxSize * 0.24);
    final rrect = RRect.fromRectAndRadius(rect, cornerRadius);

    // Subtle deep lime-emerald back glow behind the emblem.
    final glowBoost = isWaiting ? 0.06 * ambientWave : 0.025 * ambientWave;
    canvas.drawCircle(
      center,
      boxSize * 0.90,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          boxSize * 0.90,
          [
            const Color(0xFFCDF953).withValues(alpha: (0.20 + glowBoost) * containerAlpha),
            _emerald.withValues(alpha: 0.08 * containerAlpha),
            Colors.transparent,
          ],
          const [0.0, 0.52, 1.0],
        ),
    );

    // Crisp pure-black container body matching the Evolio app icon.
    final bgPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topLeft,
        rect.bottomRight,
        [
          const Color(0xFF10130E).withValues(alpha: containerAlpha),
          const Color(0xFF000000).withValues(alpha: containerAlpha),
        ],
      );
    canvas.drawRRect(rrect, bgPaint);

    // Animated gradient lime rim border.
    final borderPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topLeft,
        rect.bottomRight,
        [
          const Color(0xFFCDF953).withValues(alpha: 0.55 * containerAlpha),
          _emerald.withValues(alpha: 0.22 * containerAlpha),
          const Color(0xFFCDF953).withValues(alpha: 0.38 * containerAlpha),
        ],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(rrect, borderPaint);

    // Exact normalized coordinates matching EvolioLogo & evolio_logo.svg.
    final pad = boxSize * 0.19;
    final drawSize = boxSize - pad * 2;
    Offset pt(double nx, double ny) => Offset(
          rect.left + pad + (nx / 100.0) * drawSize,
          rect.top + pad + (ny / 100.0) * drawSize,
        );

    final p0 = pt(26.8, 23.5);
    final p1 = pt(100.0, 23.5);
    final p2 = pt(89.2, 37.2);
    final p3 = pt(37.6, 37.2);
    final p4 = pt(27.4, 51.3);
    final p5 = pt(39.8, 51.3);
    final p6 = pt(0.6, 100.0);
    final p7 = pt(17.8, 60.0);
    final p8 = pt(0.0, 60.0);

    final bodyPath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..lineTo(p5.dx, p5.dy)
      ..lineTo(p6.dx, p6.dy)
      ..lineTo(p7.dx, p7.dy)
      ..lineTo(p8.dx, p8.dy)
      ..close();

    final m0 = pt(59.2, 49.0);
    final m1 = pt(79.6, 49.0);
    final m2 = pt(66.9, 64.6);
    final m3 = pt(46.5, 64.6);

    final midBar = Path()
      ..moveTo(m0.dx, m0.dy)
      ..lineTo(m1.dx, m1.dy)
      ..lineTo(m2.dx, m2.dy)
      ..lineTo(m3.dx, m3.dy)
      ..close();

    final b0 = pt(41.5, 70.5);
    final b1 = pt(62.0, 70.5);
    final b2 = pt(49.0, 86.4);
    final b3 = pt(28.5, 86.4);

    final bottomBar = Path()
      ..moveTo(b0.dx, b0.dy)
      ..lineTo(b1.dx, b1.dy)
      ..lineTo(b2.dx, b2.dy)
      ..lineTo(b3.dx, b3.dy)
      ..close();

    const brandVolt = Color(0xFFCDF953);
    final logoColor = Color.lerp(activeAccent, brandVolt, _interval(t, 0.64, 0.86))!;

    // 1. Lightning-runner body traces outline first, then fills crisply.
    final bodyTrace = _interval(t, 0.60, 0.77, Curves.easeOutCubic);
    final bodyFill = _interval(t, 0.70, 0.84, Curves.easeOutCubic);
    if (bodyTrace > 0.0) {
      final outlinePaint = Paint()
        ..color = logoColor.withValues(alpha: (1.0 - bodyFill * 0.45) * 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round;
      _drawPartialPath(canvas, bodyPath, 0, bodyTrace, outlinePaint);
    }
    if (bodyFill > 0.0) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = logoColor.withValues(alpha: bodyFill)
          ..style = PaintingStyle.fill,
      );
    }

    // 2. Middle and bottom slanted E bars slide forward into alignment.
    final midT = _interval(t, 0.68, 0.82, Curves.easeOutCubic);
    if (midT > 0.0) {
      canvas.save();
      canvas.translate((1.0 - midT) * -drawSize * 0.14, (1.0 - midT) * drawSize * 0.04);
      canvas.drawPath(
        midBar,
        Paint()
          ..color = logoColor.withValues(alpha: midT)
          ..style = PaintingStyle.fill,
      );
      canvas.restore();
    }

    final botT = _interval(t, 0.73, 0.86, Curves.easeOutCubic);
    if (botT > 0.0) {
      canvas.save();
      canvas.translate((1.0 - botT) * -drawSize * 0.14, (1.0 - botT) * drawSize * 0.04);
      canvas.drawPath(
        bottomBar,
        Paint()
          ..color = logoColor.withValues(alpha: botT)
          ..style = PaintingStyle.fill,
      );
      canvas.restore();
    }

    // 3. Runner head circle pops in smoothly with a gentle spring overshoot.
    final headScale = _interval(t, 0.75, 0.88, Curves.easeOutBack);
    final headAlpha = _interval(t, 0.75, 0.83, Curves.easeOutCubic);
    if (headAlpha > 0.0) {
      canvas.drawCircle(
        pt(40.8, 8.8),
        (8.8 / 100.0) * drawSize * headScale,
        Paint()
          ..color = logoColor.withValues(alpha: headAlpha)
          ..style = PaintingStyle.fill,
      );
    }

    // Diagonal specular glint sweeping across the finished rounded emblem.
    final glintT = _interval(t, 0.84, 0.98, Curves.easeInOutCubic);
    if (glintT > 0.0 && glintT < 1.0) {
      canvas.save();
      canvas.clipRRect(rrect);
      final gx = _lerpDouble(rect.left - boxSize * 0.6, rect.right + boxSize * 0.6, glintT);
      final glintPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(gx - boxSize * 0.22, rect.top),
          Offset(gx + boxSize * 0.22, rect.bottom),
          [
            Colors.transparent,
            _limeCore.withValues(alpha: 0.26),
            Colors.transparent,
          ],
        );
      canvas.drawRect(rect, glintPaint);
      canvas.restore();
    }
  }

  /// Minimal high-craft corner framing brackets that trace softly near the edges
  /// of the viewport — anchoring the full-screen canvas without clutter.
  void _drawCornerAtmosphereFrame(
    Canvas canvas,
    Size size,
    double t,
    double ambientWave,
  ) {
    final alpha = _interval(t, 0.08, 0.30, Curves.easeOutCubic) *
        _lerpDouble(0.26, 0.12, _interval(t, 0.72, 1.0)) *
        (1.0 + ambientWave * 0.08);
    if (alpha <= 0.01) return;

    final left = safePadding.left + 20.0;
    final right = size.width - safePadding.right - 20.0;
    final top = safePadding.top + 16.0;
    final bottom = size.height - safePadding.bottom - 16.0;
    final len = 18.0;
    final paint = Paint()
      ..color = Color.lerp(_aquaMint, _lime, _interval(t, 0.35, 0.75))!.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawLine(Offset(left, top + len), Offset(left, top), paint);
    canvas.drawLine(Offset(left, top), Offset(left + len, top), paint);
    // Top-right
    canvas.drawLine(Offset(right - len, top), Offset(right, top), paint);
    canvas.drawLine(Offset(right, top), Offset(right, top + len), paint);
    // Bottom-left
    canvas.drawLine(Offset(left, bottom - len), Offset(left, bottom), paint);
    canvas.drawLine(Offset(left, bottom), Offset(left + len, bottom), paint);
    // Bottom-right
    canvas.drawLine(Offset(right - len, bottom), Offset(right, bottom), paint);
    canvas.drawLine(Offset(right, bottom), Offset(right, bottom - len), paint);
  }

  ({Path? path, Offset? head}) _extractPartialPath(
    Path path,
    double startFrac,
    double endFrac,
  ) {
    final s = startFrac.clamp(0.0, 1.0).toDouble();
    final e = endFrac.clamp(0.0, 1.0).toDouble();
    if (e <= s) return (path: null, head: null);

    final out = Path();
    Offset? headPoint;
    bool hasAny = false;
    for (final metric in path.computeMetrics()) {
      final len = metric.length;
      if (len <= 0) continue;
      final start = len * s;
      final end = len * e;
      if (end <= start) continue;
      out.addPath(metric.extractPath(start, end), Offset.zero);
      hasAny = true;
      final tangent = metric.getTangentForOffset(end);
      if (tangent != null) {
        headPoint = tangent.position;
      }
    }
    return (path: hasAny ? out : null, head: headPoint);
  }

  Offset? _drawPartialPath(
    Canvas canvas,
    Path path,
    double startFrac,
    double endFrac,
    Paint paint,
  ) {
    final extracted = _extractPartialPath(path, startFrac, endFrac);
    if (extracted.path != null) {
      canvas.drawPath(extracted.path!, paint);
    }
    return extracted.head;
  }

  void _drawBeaconDot(
    Canvas canvas,
    Offset center,
    Color color,
    double alpha, {
    required double radius,
  }) {
    canvas.drawCircle(
      center,
      radius * 3.4,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius * 3.4,
          [
            color.withValues(alpha: 0.45 * alpha),
            Colors.transparent,
          ],
        ),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = _limeCore.withValues(alpha: 0.95 * alpha),
    );
  }

  Offset _evalCubic(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1.0 - t;
    final tt = t * t;
    final uu = u * u;
    final uuu = uu * u;
    final ttt = tt * t;
    return Offset(
      uuu * p0.dx + 3 * uu * t * p1.dx + 3 * u * tt * p2.dx + ttt * p3.dx,
      uuu * p0.dy + 3 * uu * t * p1.dy + 3 * u * tt * p2.dy + ttt * p3.dy,
    );
  }

  @override
  bool shouldRepaint(covariant SplashStoryPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.ambient != ambient ||
        oldDelegate.heroCenterY != heroCenterY ||
        oldDelegate.heroMarkSize != heroMarkSize ||
        oldDelegate.isWaiting != isWaiting ||
        oldDelegate.safePadding != safePadding;
  }
}
