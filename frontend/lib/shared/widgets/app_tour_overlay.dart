import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import 'evo_brand_marks.dart';

class AppTourStep {
  const AppTourStep({
    required this.tabIndex,
    required this.tag,
    required this.title,
    required this.description,
    required this.icon,
    this.useEvoBiteLogo = false,
  });

  final int tabIndex;
  final String tag;
  final String title;
  final String description;
  final IconData icon;
  final bool useEvoBiteLogo;
}

class AppTourOverlay extends StatefulWidget {
  const AppTourOverlay({
    super.key,
    required this.stepIndex,
    required this.tabKeys,
    required this.onStepSelected,
    required this.onSkip,
    required this.onFinish,
  });

  final int stepIndex;
  final List<GlobalKey> tabKeys;
  final ValueChanged<int> onStepSelected;
  final VoidCallback onSkip;
  final VoidCallback onFinish;

  static const List<AppTourStep> steps = [
    AppTourStep(
      tabIndex: 0,
      tag: 'TODAY',
      title: 'Your Daily Command Center',
      description:
          'Check off daily tasks, follow streak momentum, and start EvoPace runs straight from Home.',
      icon: LucideIcons.house,
    ),
    AppTourStep(
      tabIndex: 1,
      tag: 'ROUTINES',
      title: 'Build Habits & Food Tasks',
      description:
          'Organize recurring habits or meal plans with custom reminder times so every routine stays on schedule.',
      icon: LucideIcons.listChecks,
    ),
    AppTourStep(
      tabIndex: 2,
      tag: 'EVOBITE AI',
      title: 'Snap & Analyze Meals',
      description:
          'Tap the center EvoBite AI button anytime to photograph your food and estimate calories and macros.',
      icon: LucideIcons.scanLine,
      useEvoBiteLogo: true,
    ),
    AppTourStep(
      tabIndex: 3,
      tag: 'NUTRITION',
      title: 'Track Calories & Macros',
      description:
          'Monitor your calorie gauge, Protein/Carbs/Fat targets, logged meals, and monthly nutrition insights.',
      icon: LucideIcons.flame,
    ),
    AppTourStep(
      tabIndex: 4,
      tag: 'PROFILE & RUNS',
      title: 'Goals, Runs & Preferences',
      description:
          'Update body targets, view EvoPace route history, tune notifications, or replay this guide anytime.',
      icon: LucideIcons.userRound,
    ),
  ];

  @override
  State<AppTourOverlay> createState() => _AppTourOverlayState();
}

class _AppTourOverlayState extends State<AppTourOverlay>
    with SingleTickerProviderStateMixin {
  final GlobalKey _overlayKey = GlobalKey();
  late final AnimationController _animController;
  Rect? _fromRect;
  Rect? _toRect;
  Size? _lastSize;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _scheduleRectResolve();
  }

  @override
  void didUpdateWidget(covariant AppTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepIndex != widget.stepIndex) {
      _scheduleRectResolve();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _scheduleRectResolve() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final step = AppTourOverlay.steps[widget.stepIndex];
      final keyIndex = step.tabIndex;
      if (keyIndex < 0 || keyIndex >= widget.tabKeys.length) return;

      final overlayObj = _overlayKey.currentContext?.findRenderObject();
      final targetObj =
          widget.tabKeys[keyIndex].currentContext?.findRenderObject();
      if (overlayObj is! RenderBox ||
          targetObj is! RenderBox ||
          !overlayObj.hasSize ||
          !targetObj.hasSize) {
        return;
      }

      final topLeft = targetObj.localToGlobal(Offset.zero, ancestor: overlayObj);
      final nextRect = topLeft & targetObj.size;
      if (_toRect == nextRect) return;

      setState(() {
        _fromRect = _currentSpotlightRect() ?? nextRect;
        _toRect = nextRect;
      });
      _animController.forward(from: 0);
    });
  }

  Rect? _currentSpotlightRect() {
    if (_toRect == null) return null;
    if (_fromRect == null) return _toRect;
    final t = Curves.easeOutCubic.transform(_animController.value);
    return Rect.lerp(_fromRect, _toRect, t);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final step = AppTourOverlay.steps[widget.stepIndex];
    final isFirst = widget.stepIndex == 0;
    final isLast = widget.stepIndex == AppTourOverlay.steps.length - 1;

    final cardBg = colors.isDark ? EvolioColors.charcoal : colors.surface;
    final cardFg = colors.isDark ? EvolioColors.offWhite : colors.primaryText;
    final cardBorder = colors.isDark
        ? colors.accent.withValues(alpha: 0.35)
        : colors.border;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          widget.onSkip();
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
        builder: (context, constraints) {
          final currentSize = Size(constraints.maxWidth, constraints.maxHeight);
          if (_lastSize != currentSize) {
            _lastSize = currentSize;
            _scheduleRectResolve();
          }

          const cardHorizontalMargin = 20.0;
          final cardWidth =
              (constraints.maxWidth - cardHorizontalMargin * 2).clamp(240.0, 440.0);
          final cardLeft = (constraints.maxWidth - cardWidth) / 2;

          return AnimatedBuilder(
            animation: _animController,
            builder: (context, child) {
              final spotlightRect = _currentSpotlightRect();
              final spotlightCenter = spotlightRect?.center ??
                  Offset(constraints.maxWidth / 2, constraints.maxHeight - 44);
              final bottomOffset = spotlightRect != null
                  ? (constraints.maxHeight - spotlightRect.top + 16)
                      .clamp(92.0, constraints.maxHeight * 0.55)
                  : 108.0;
              final pointerX = (spotlightCenter.dx - cardLeft)
                  .clamp(28.0, cardWidth - 28.0)
                  .toDouble();

              return Stack(
                key: _overlayKey,
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                      child: CustomPaint(
                        painter: _SpotlightBackdropPainter(
                          targetRect: spotlightRect,
                          accentColor: colors.accent,
                        ),
                      ),
                    ),
                  ),

                  // Top Bar: Tour indicator + prominent Skip button
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg.withValues(alpha: 0.92),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.capsule),
                                border: Border.all(
                                  color: cardFg.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Text(
                                'QUICK TOUR · ${widget.stepIndex + 1}/${AppTourOverlay.steps.length}',
                                style: TextStyle(
                                  color: cardFg,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                            Semantics(
                              button: true,
                              label: 'Skip tour',
                              child: GestureDetector(
                                onTap: widget.onSkip,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cardBg.withValues(alpha: 0.94),
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.capsule,
                                    ),
                                    border: Border.all(
                                      color: cardFg.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Skip',
                                        style: TextStyle(
                                          color: cardFg,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Icon(
                                        LucideIcons.x,
                                        size: 14,
                                        color: cardFg,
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
                  ),

                  // Coachmark Card pointing directly to the active bottom tab
                  Positioned(
                    left: cardLeft,
                    width: cardWidth,
                    bottom: bottomOffset,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: Container(
                            key: ValueKey(widget.stepIndex),
                            width: cardWidth,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: cardBorder),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.30),
                                  blurRadius: 24,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 5-step progress segments
                                Row(
                                  children: List.generate(
                                    AppTourOverlay.steps.length,
                                    (idx) {
                                      final active = idx <= widget.stepIndex;
                                      return Expanded(
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 220),
                                          height: 3.5,
                                          margin: EdgeInsets.only(
                                            right: idx ==
                                                    AppTourOverlay.steps.length -
                                                        1
                                                ? 0
                                                : 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: active
                                                ? colors.accent
                                                : cardFg
                                                    .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: colors.accent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      alignment: Alignment.center,
                                      child: step.useEvoBiteLogo
                                          ? EvoBiteLogo(
                                              size: 19,
                                              color: colors.accentText,
                                            )
                                          : Icon(
                                              step.icon,
                                              size: 19,
                                              color: colors.accentText,
                                            ),
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'STEP ${widget.stepIndex + 1} · ${step.tag}',
                                            style: TextStyle(
                                              color: colors.accent,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.8,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            step.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: cardFg,
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  step.description,
                                  style: TextStyle(
                                    color: cardFg.withValues(alpha: 0.8),
                                    fontSize: 13.5,
                                    height: 1.45,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    if (!isFirst)
                                      TextButton.icon(
                                        onPressed: () => widget.onStepSelected(
                                          widget.stepIndex - 1,
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              cardFg.withValues(alpha: 0.82),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                        ),
                                        icon: const Icon(
                                          LucideIcons.chevronLeft,
                                          size: 16,
                                        ),
                                        label: const Text('Back'),
                                      )
                                    else
                                      TextButton(
                                        onPressed: widget.onSkip,
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              cardFg.withValues(alpha: 0.65),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                        ),
                                        child: const Text('Skip tour'),
                                      ),
                                    const Spacer(),
                                    ElevatedButton(
                                      onPressed: isLast
                                          ? widget.onFinish
                                          : () => widget.onStepSelected(
                                                widget.stepIndex + 1,
                                              ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: colors.accent,
                                        foregroundColor: colors.accentText,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 11,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            AppRadii.capsule,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            isLast ? 'Get Started' : 'Next',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Icon(
                                            isLast
                                                ? LucideIcons.check
                                                : LucideIcons.chevronRight,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardWidth,
                          height: 11,
                          child: CustomPaint(
                            painter: _DownwardPointerPainter(
                              pointerX: pointerX,
                              fillColor: cardBg,
                              borderColor: cardBorder,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
        ),
      ),
    );
  }
}

class _SpotlightBackdropPainter extends CustomPainter {
  const _SpotlightBackdropPainter({
    required this.targetRect,
    required this.accentColor,
  });

  final Rect? targetRect;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    canvas.saveLayer(fullRect, Paint());

    canvas.drawRect(
      fullRect,
      Paint()..color = Colors.black.withValues(alpha: 0.72),
    );

    if (targetRect != null) {
      final center = targetRect!.center;
      final radius = (targetRect!.shortestSide * 0.56).clamp(26.0, 36.0);
      canvas.drawCircle(
        center,
        radius,
        Paint()..blendMode = BlendMode.dstOut,
      );
    }

    canvas.restore();

    if (targetRect != null) {
      final center = targetRect!.center;
      final radius = (targetRect!.shortestSide * 0.56).clamp(26.0, 36.0);
      canvas.drawCircle(
        center,
        radius + 2,
        Paint()
          ..color = accentColor.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightBackdropPainter oldDelegate) =>
      oldDelegate.targetRect != targetRect ||
      oldDelegate.accentColor != accentColor;
}

class _DownwardPointerPainter extends CustomPainter {
  const _DownwardPointerPainter({
    required this.pointerX,
    required this.fillColor,
    required this.borderColor,
  });

  final double pointerX;
  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const halfBase = 9.0;
    final tipX = pointerX.clamp(halfBase + 4, size.width - halfBase - 4);
    final path = Path()
      ..moveTo(tipX - halfBase, 0)
      ..lineTo(tipX, size.height)
      ..lineTo(tipX + halfBase, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);

    final edgePath = Path()
      ..moveTo(tipX - halfBase, 0)
      ..lineTo(tipX, size.height)
      ..lineTo(tipX + halfBase, 0);
    canvas.drawPath(
      edgePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _DownwardPointerPainter oldDelegate) =>
      oldDelegate.pointerX != pointerX ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}
