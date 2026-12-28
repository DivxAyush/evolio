import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/evolio_logo.dart';

/// Fixed electric lime accent used across the Evolio sign-in experience.
const Color kLoginLime = Color(0xFFBEFA51);

class LoginSlideSpec {
  const LoginSlideSpec({
    required this.assetPath,
    required this.semanticLabel,
    required this.alignment,
  });

  final String assetPath;
  final String semanticLabel;
  final Alignment alignment;
}

const List<LoginSlideSpec> kLoginSlides = [
  LoginSlideSpec(
    assetPath: 'assets/login/02-daily-goals.png',
    semanticLabel: 'Daily goals',
    alignment: Alignment(-0.70, -0.24),
  ),
  LoginSlideSpec(
    assetPath: 'assets/login/03-weekly-distance.png',
    semanticLabel: 'Weekly distance',
    alignment: Alignment(0.0, -0.40),
  ),
  LoginSlideSpec(
    assetPath: 'assets/login/04-mountain-run.png',
    semanticLabel: 'Mountain run',
    alignment: Alignment(0.0, -0.40),
  ),
];

/// Outline running shoe icon matched to Lucide 1.75dp stroke geometry.
class LoginShoeIcon extends StatelessWidget {
  const LoginShoeIcon({
    super.key,
    this.size = 20,
    this.color = kLoginLime,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * (26 / 24), size),
      painter: _ShoeIconPainter(color: color),
    );
  }
}

class _ShoeIconPainter extends CustomPainter {
  const _ShoeIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 26.0;
    final sy = size.height / 24.0;
    Offset p(double x, double y) => Offset(x * sx, y * sy);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75 * ((sx + sy) * 0.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final upper = Path()
      ..moveTo(p(2, 15).dx, p(2, 15).dy)
      ..cubicTo(p(2, 13).dx, p(2, 13).dy, p(6, 14.2).dx, p(6, 14.2).dy,
          p(8, 12).dx, p(8, 12).dy)
      ..cubicTo(p(10, 10.1).dx, p(10, 10.1).dy, p(11, 7.4).dx, p(11, 7.4).dy,
          p(12, 5.4).dx, p(12, 5.4).dy)
      ..cubicTo(p(12.8, 3.9).dx, p(12.8, 3.9).dy, p(14.5, 5.1).dx,
          p(14.5, 5.1).dy, p(14.7, 6.0).dx, p(14.7, 6.0).dy)
      ..cubicTo(p(15.7, 9.0).dx, p(15.7, 9.0).dy, p(19.6, 10.0).dx,
          p(19.6, 10.0).dy, p(21.1, 7.5).dx, p(21.1, 7.5).dy)
      ..cubicTo(p(22.5, 5.6).dx, p(22.5, 5.6).dy, p(23.2, 8.1).dx,
          p(23.2, 8.1).dy, p(23.2, 9.5).dx, p(23.2, 9.5).dy)
      ..lineTo(p(24.1, 18.3).dx, p(24.1, 18.3).dy)
      ..cubicTo(p(23.1, 19.3).dx, p(23.1, 19.3).dy, p(19.1, 19.1).dx,
          p(19.1, 19.1).dy, p(17.1, 19.1).dx, p(17.1, 19.1).dy)
      ..lineTo(p(14.1, 18.3).dx, p(14.1, 18.3).dy)
      ..cubicTo(p(11.1, 20.1).dx, p(11.1, 20.1).dy, p(3.6, 19.1).dx,
          p(3.6, 19.1).dy, p(2.1, 17.3).dx, p(2.1, 17.3).dy)
      ..close();
    canvas.drawPath(upper, paint);

    final sole = Path()
      ..moveTo(p(2, 15).dx, p(2, 15).dy)
      ..quadraticBezierTo(
          p(7, 16.5).dx, p(7, 16.5).dy, p(12.2, 15.6).dx, p(12.2, 15.6).dy)
      ..quadraticBezierTo(
          p(15.2, 15.0).dx, p(15.2, 15.0).dy, p(17.5, 16.0).dx, p(17.5, 16.0).dy)
      ..lineTo(p(24, 15.7).dx, p(24, 15.7).dy);
    canvas.drawPath(sole, paint);

    canvas.drawLine(p(11.5, 7.8), p(13.7, 9.2), paint);
    canvas.drawLine(p(10.2, 10.3), p(12.2, 11.6), paint);
  }

  @override
  bool shouldRepaint(covariant _ShoeIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Horizontally sliding three-photo hero with fixed logo, feature strip, and
/// pagination indicators anchored above the stationary login panel.
class LoginHeroCarousel extends StatefulWidget {
  const LoginHeroCarousel({
    super.key,
    required this.height,
    required this.safeTop,
    required this.collapsed,
    required this.autoplayPaused,
    required this.reduceMotion,
    this.showFeatureStrip = true,
    this.showMountainElevationLabel = true,
    this.targetSlideIndex,
    this.leadingAction,
  });

  final double height;
  final double safeTop;
  final bool collapsed;
  final bool autoplayPaused;
  final bool reduceMotion;
  final bool showFeatureStrip;
  final bool showMountainElevationLabel;
  final int? targetSlideIndex;
  final Widget? leadingAction;

  @override
  State<LoginHeroCarousel> createState() => _LoginHeroCarouselState();
}

class _LoginHeroCarouselState extends State<LoginHeroCarousel> {
  static const int _virtualPageCount = 6000;
  static const int _initialVirtualPage = 3000;
  static const double _panelOverlap = 16.0;
  static const Duration _idleDelay = Duration(seconds: 4);
  static const Duration _slideDuration = Duration(milliseconds: 450);
  static const Curve _slideCurve = Cubic(0.22, 0.7, 0.18, 1.0);

  late final PageController _pageController;
  int _virtualPage = _initialVirtualPage;
  Timer? _autoTimer;
  bool _pointerDown = false;
  bool _scrollActive = false;
  bool _programmaticSlide = false;
  bool _precached = false;

  int get _activeIndex =>
      ((_virtualPage % kLoginSlides.length) + kLoginSlides.length) %
      kLoginSlides.length;

  @override
  void initState() {
    super.initState();
    final startOffset = widget.targetSlideIndex != null
        ? _initialVirtualPage +
            ((widget.targetSlideIndex! % kLoginSlides.length) +
                    kLoginSlides.length) %
                kLoginSlides.length
        : _initialVirtualPage;
    _virtualPage = startOffset;
    _pageController = PageController(initialPage: startOffset);
    _scheduleAutoAdvance();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final slide in kLoginSlides) {
        unawaited(precacheImage(AssetImage(slide.assetPath), context));
      }
    }
  }

  @override
  void didUpdateWidget(covariant LoginHeroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.targetSlideIndex != null &&
        widget.targetSlideIndex != oldWidget.targetSlideIndex &&
        widget.targetSlideIndex != _activeIndex) {
      _selectSlide(widget.targetSlideIndex!);
    }
    if (widget.autoplayPaused != oldWidget.autoplayPaused ||
        widget.reduceMotion != oldWidget.reduceMotion ||
        widget.collapsed != oldWidget.collapsed) {
      if (_shouldPauseAutoplay) {
        _cancelAutoAdvance();
      } else {
        _scheduleAutoAdvance();
      }
    }
  }

  @override
  void dispose() {
    _cancelAutoAdvance();
    _pageController.dispose();
    super.dispose();
  }

  bool get _shouldPauseAutoplay =>
      widget.autoplayPaused ||
      widget.reduceMotion ||
      widget.collapsed ||
      _pointerDown ||
      _scrollActive ||
      _programmaticSlide;

  void _cancelAutoAdvance() {
    _autoTimer?.cancel();
    _autoTimer = null;
  }

  void _scheduleAutoAdvance() {
    _cancelAutoAdvance();
    if (!mounted || _shouldPauseAutoplay) return;
    _autoTimer = Timer(_idleDelay, _onAutoTick);
  }

  Future<void> _onAutoTick() async {
    _autoTimer = null;
    if (!mounted || _shouldPauseAutoplay || !_pageController.hasClients) return;
    await _animateToVirtualPage(_virtualPage + 1);
  }

  Future<void> _animateToVirtualPage(int targetVirtual) async {
    if (!mounted || !_pageController.hasClients) return;
    if (_programmaticSlide || _scrollActive) return;

    _cancelAutoAdvance();
    if (widget.reduceMotion) {
      setState(() => _virtualPage = targetVirtual);
      _pageController.jumpToPage(targetVirtual);
      _scheduleAutoAdvance();
      return;
    }

    _programmaticSlide = true;
    try {
      await _pageController.animateToPage(
        targetVirtual,
        duration: _slideDuration,
        curve: _slideCurve,
      );
    } finally {
      _programmaticSlide = false;
      if (mounted) {
        _scheduleAutoAdvance();
      }
    }
  }

  void _selectSlide(int targetIndex) {
    final current = _activeIndex;
    if (targetIndex == current) {
      _scheduleAutoAdvance();
      return;
    }
    final delta = ((targetIndex - current + 4) % 3) - 1;
    unawaited(_animateToVirtualPage(_virtualPage + delta));
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _scrollActive = true;
        _cancelAutoAdvance();
      }
    } else if (notification is ScrollEndNotification) {
      _scrollActive = false;
      _scheduleAutoAdvance();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final totalSlideHeight =
        math.max(1.0, widget.height + (widget.collapsed ? 0.0 : _panelOverlap));
    final isCompactHero = widget.height < 330;
    final logoTop = widget.safeTop + (widget.collapsed ? 10.0 : (isCompactHero ? 8.0 : 14.0));
    final logoFontSize = widget.collapsed ? 24.0 : (isCompactHero ? 23.0 : 27.0);
    final logoMarkSize = logoFontSize * 1.12;

    return AnimatedContainer(
      duration:
          widget.reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: widget.height,
      width: double.infinity,
      color: const Color(0xFF090A0A),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final activeIdx = _activeIndex;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Horizontal photo pager extends briefly behind the panel corners.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: widget.collapsed ? 0 : -_panelOverlap,
                child: Offstage(
                  offstage: widget.collapsed,
                  child: Semantics(
                    container: true,
                    label: 'Evolio fitness highlights',
                    child: Listener(
                      onPointerDown: (_) {
                        _pointerDown = true;
                        _cancelAutoAdvance();
                      },
                      onPointerUp: (_) {
                        _pointerDown = false;
                        if (!_scrollActive && !_programmaticSlide) {
                          _scheduleAutoAdvance();
                        }
                      },
                      onPointerCancel: (_) {
                        _pointerDown = false;
                        if (!_scrollActive && !_programmaticSlide) {
                          _scheduleAutoAdvance();
                        }
                      },
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScrollNotification,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _virtualPageCount,
                          physics: const PageScrollPhysics(),
                          onPageChanged: (page) {
                            if (mounted) {
                              setState(() => _virtualPage = page);
                            }
                          },
                          itemBuilder: (context, index) {
                            final slideIdx =
                                ((index % kLoginSlides.length) +
                                        kLoginSlides.length) %
                                    kLoginSlides.length;
                            return _HeroSlidePage(
                              slideIndex: slideIdx,
                              spec: kLoginSlides[slideIdx],
                              width: width,
                              height: totalSlideHeight,
                              safeTop: widget.safeTop,
                              compact: isCompactHero,
                              hasFeatureStrip: widget.showFeatureStrip,
                              showMountainElevationLabel:
                                  widget.showMountainElevationLabel,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Stationary Evolio brand lockup centered inside top safe area.
              Positioned(
                top: logoTop,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        EvolioLogo(
                          size: logoMarkSize,
                          backgroundColor: Colors.transparent,
                          strokeColor: const Color(0xFFCDF953),
                          paddingFraction: 0.04,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppConstants.brandWordmark,
                          textScaler: MediaQuery.textScalerOf(context).clamp(
                            minScaleFactor: 1.0,
                            maxScaleFactor: 1.25,
                          ),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: Colors.white,
                            fontSize: logoFontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.1,
                            height: 1.0,
                            shadows: const [
                              Shadow(
                                color: Color(0x73000000),
                                blurRadius: 8,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (widget.leadingAction != null)
                Positioned(
                  top: logoTop - 6,
                  left: 10,
                  child: widget.leadingAction!,
                ),

              if (!widget.collapsed) ...[
                if (widget.showFeatureStrip)
                  // Fixed informational feature strip above indicators.
                  Positioned(
                    left: width < 350 ? 16 : 24,
                    right: width < 350 ? 16 : 24,
                    bottom: isCompactHero ? 32 : 38,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: _FixedFeatureStrip(compact: isCompactHero),
                      ),
                    ),
                  ),

                // Centered slide indicators above rounded login panel.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: isCompactHero ? 2 : 6,
                  child: _SlideIndicators(
                    activeIndex: activeIdx,
                    reduceMotion: widget.reduceMotion,
                    onSelect: _selectSlide,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HeroSlidePage extends StatelessWidget {
  const _HeroSlidePage({
    required this.slideIndex,
    required this.spec,
    required this.width,
    required this.height,
    required this.safeTop,
    required this.compact,
    required this.hasFeatureStrip,
    required this.showMountainElevationLabel,
  });

  // Gentle desaturation (0.74) + softened contrast/exposure (0.84, +10 lift)
  // so hero photography blends calmly into the dark auth palette.
  static const ColorFilter _mutedPhotoFilter = ColorFilter.matrix(<double>[
    0.6680, 0.1562, 0.0158, 0.0, 10.0,
    0.0464, 0.7778, 0.0158, 0.0, 10.0,
    0.0464, 0.1562, 0.6374, 0.0, 10.0,
    0.0,    0.0,    0.0,    1.0,  0.0,
  ]);

  final int slideIndex;
  final LoginSlideSpec spec;
  final double width;
  final double height;
  final double safeTop;
  final bool compact;
  final bool hasFeatureStrip;
  final bool showMountainElevationLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(
            colorFilter: _mutedPhotoFilter,
            child: Image.asset(
              spec.assetPath,
              fit: BoxFit.cover,
              alignment: spec.alignment,
              width: width,
              height: height,
              opacity: const AlwaysStoppedAnimation<double>(0.88),
              gaplessPlayback: true,
            ),
          ),

          // Muted top-to-bottom veil: softens highlight glare, tones down lighting,
          // and fades smoothly into the obsidian auth panel.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xA8000000),
                    Color(0x3D090A0A),
                    Color(0x45090A0A),
                    Color(0x6E070908),
                    Color(0xF2080A09),
                    Color(0xFF090A0A),
                  ],
                  stops: [0.0, 0.24, 0.54, 0.65, 0.89, 1.0],
                ),
              ),
            ),
          ),

          // Slide-specific typography & vector metrics (travel with photo).
          Positioned.fill(
            child: IgnorePointer(
              child: switch (slideIndex) {
                0 => _DailyGoalsOverlay(
                    width: width,
                    height: height,
                    safeTop: safeTop,
                    compact: compact,
                    hasFeatureStrip: hasFeatureStrip,
                  ),
                1 => _WeeklyDistanceOverlay(
                    width: width,
                    height: height,
                    compact: compact,
                  ),
                _ => _MountainRunOverlay(
                    width: width,
                    height: height,
                    safeTop: safeTop,
                    compact: compact,
                    hasFeatureStrip: hasFeatureStrip,
                    showElevationLabel: showMountainElevationLabel,
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyGoalsOverlay extends StatelessWidget {
  const _DailyGoalsOverlay({
    required this.width,
    required this.height,
    required this.safeTop,
    required this.compact,
    this.hasFeatureStrip = true,
  });

  final double width;
  final double height;
  final double safeTop;
  final bool compact;
  final bool hasFeatureStrip;

  @override
  Widget build(BuildContext context) {
    final headlineSize = compact
        ? 20.0
        : (math.min(width, height) * 0.072).clamp(21.0, 30.0);
    final ringSize = compact
        ? 68.0
        : (math.min(width, height) * 0.31).clamp(84.0, 126.0);
    final topOffset = compact
        ? math.max(safeTop + 36.0, height * 0.17)
        : math.max(safeTop + 56.0, height * 0.21);
    // Account for _panelOverlap (16dp) plus strip + indicators or dots alone.
    final bottomReserve = hasFeatureStrip
        ? (compact ? 76.0 : 84.0)
        : (compact ? 48.0 : 54.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: topOffset,
          bottom: bottomReserve,
          right: width * 0.055,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                _HeroHeadline(
                  whiteLine: 'Small steps.',
                  limeLine: 'Daily wins.',
                  fontSize: headlineSize,
                  textAlign: TextAlign.right,
                ),
                SizedBox(height: compact ? 8 : height * 0.036),
                Padding(
                  padding: EdgeInsets.only(right: width * 0.02),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomPaint(
                        size: Size.square(ringSize),
                        painter: const _GoalRingsPainter(),
                      ),
                      if (hasFeatureStrip) ...[
                        SizedBox(height: compact ? 4 : 6),
                        Text(
                          'Daily goals',
                          textScaler: MediaQuery.textScalerOf(context).clamp(
                            minScaleFactor: 1.0,
                            maxScaleFactor: 1.2,
                          ),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: Colors.white.withValues(alpha: 0.94),
                            fontSize: (width * 0.034).clamp(11.5, 14.5),
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WeeklyDistanceOverlay extends StatelessWidget {
  const _WeeklyDistanceOverlay({
    required this.width,
    required this.height,
    required this.compact,
  });

  final double width;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bottomOffset = compact ? 74.0 : (height * 0.23).clamp(78.0, 108.0);
    final labelSize = (width * 0.032).clamp(11.0, 13.5);
    final metricSize = (width * 0.06).clamp(18.0, 25.0);
    final chartHeight = compact ? 36.0 : (height * 0.105).clamp(38.0, 50.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: width * 0.05,
          right: width * 0.05,
          bottom: bottomOffset,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: width * 0.036,
                  vertical: compact ? 10 : 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0x50DDFFAC),
                    width: 1,
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xD911150F),
                      Color(0xBD0B1009),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    LoginShoeIcon(
                      size: (width * 0.062).clamp(20.0, 25.0),
                      color: kLoginLime,
                    ),
                    SizedBox(width: width * 0.025),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Weekly distance',
                          textScaler: MediaQuery.textScalerOf(context).clamp(
                            minScaleFactor: 1.0,
                            maxScaleFactor: 1.15,
                          ),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: const Color(0xFFEAECE8),
                            fontSize: labelSize,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '24.8 km',
                          textScaler: MediaQuery.textScalerOf(context).clamp(
                            minScaleFactor: 1.0,
                            maxScaleFactor: 1.15,
                          ),
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: Colors.white,
                            fontSize: metricSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: chartHeight,
                      margin: EdgeInsets.symmetric(horizontal: width * 0.03),
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                    Expanded(
                      child: SizedBox(
                        height: chartHeight,
                        child: CustomPaint(
                          painter: const _SparklinePainter(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MountainRunOverlay extends StatelessWidget {
  const _MountainRunOverlay({
    required this.width,
    required this.height,
    required this.safeTop,
    required this.compact,
    this.hasFeatureStrip = true,
    this.showElevationLabel = true,
  });

  final double width;
  final double height;
  final double safeTop;
  final bool compact;
  final bool hasFeatureStrip;
  final bool showElevationLabel;

  @override
  Widget build(BuildContext context) {
    final headlineSize =
        (math.min(width, height) * 0.076).clamp(22.0, 30.0);
    final labelSize = (width * 0.032).clamp(11.0, 13.5);
    final metricSize = (width * 0.06).clamp(18.0, 25.0);
    final topHeadline = math.max(safeTop + 58.0, height * 0.27);
    final profileHeight = compact ? 38.0 : (height * 0.135).clamp(44.0, 62.0);
    final profileBottom = hasFeatureStrip
        ? (compact ? 64.0 : (height * 0.185).clamp(74.0, 92.0))
        : (compact ? 42.0 : 52.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: topHeadline,
          left: width * 0.055,
          child: _HeroHeadline(
            whiteLine: 'Go further.',
            limeLine: 'Every day.',
            fontSize: headlineSize,
            textAlign: TextAlign.left,
          ),
        ),
        if (showElevationLabel)
          Positioned(
            left: width * 0.055,
            bottom: profileBottom + profileHeight + (compact ? 6 : 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.mountain,
                  size: (width * 0.062).clamp(20.0, 25.0),
                  color: kLoginLime,
                ),
                SizedBox(width: width * 0.025),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Elevation gain',
                      textScaler: MediaQuery.textScalerOf(context).clamp(
                        minScaleFactor: 1.0,
                        maxScaleFactor: 1.15,
                      ),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: const Color(0xFFEAECE8),
                        fontSize: labelSize,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      '320 m',
                      textScaler: MediaQuery.textScalerOf(context).clamp(
                        minScaleFactor: 1.0,
                        maxScaleFactor: 1.15,
                      ),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: Colors.white,
                        fontSize: metricSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        height: 1.1,
                        shadows: const [
                          Shadow(
                            color: Color(0x88000000),
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        Positioned(
          left: width * 0.05,
          right: width * 0.05,
          bottom: profileBottom,
          height: profileHeight,
          child: const CustomPaint(
            painter: _ElevationProfilePainter(),
          ),
        ),
      ],
    );
  }
}

class _HeroHeadline extends StatelessWidget {
  const _HeroHeadline({
    required this.whiteLine,
    required this.limeLine,
    required this.fontSize,
    required this.textAlign,
  });

  final String whiteLine;
  final String limeLine;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.18,
    );
    final baseStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.06,
      letterSpacing: -0.9,
      shadows: const [
        Shadow(
          color: Color(0x55000000),
          blurRadius: 12,
          offset: Offset(0, 1),
        ),
      ],
    );

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$whiteLine\n',
            style: baseStyle.copyWith(color: Colors.white),
          ),
          TextSpan(
            text: limeLine,
            style: baseStyle.copyWith(color: kLoginLime),
          ),
        ],
      ),
      textAlign: textAlign,
      textScaler: scaler,
    );
  }
}

class _FixedFeatureStrip extends StatelessWidget {
  const _FixedFeatureStrip({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 18.0 : 21.0;
    final labelStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      color: Colors.white,
      fontSize: compact ? 12.0 : 13.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.15,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _FeatureBadge(
              icon: LoginShoeIcon(size: iconSize, color: kLoginLime),
              label: 'Running',
              style: labelStyle,
              scaler: scaler,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _FeatureBadge(
              icon: Icon(LucideIcons.utensils, size: iconSize, color: kLoginLime),
              label: 'Nutrition',
              style: labelStyle,
              scaler: scaler,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _FeatureBadge(
              icon: Icon(LucideIcons.circleCheck,
                  size: iconSize, color: kLoginLime),
              label: 'Habits',
              style: labelStyle,
              scaler: scaler,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeatureBadge extends StatelessWidget {
  const _FeatureBadge({
    required this.icon,
    required this.label,
    required this.style,
    required this.scaler,
  });

  final Widget icon;
  final String label;
  final TextStyle style;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 7),
        Text(
          label,
          style: style,
          textScaler: scaler,
        ),
      ],
    );
  }
}

class _SlideIndicators extends StatelessWidget {
  const _SlideIndicators({
    required this.activeIndex,
    required this.reduceMotion,
    required this.onSelect,
  });

  final int activeIndex;
  final bool reduceMotion;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(kLoginSlides.length, (i) {
        final selected = i == activeIndex;
        final slide = kLoginSlides[i];
        return Semantics(
          button: true,
          selected: selected,
          label: '${slide.semanticLabel}, slide ${i + 1} of ${kLoginSlides.length}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(i),
            child: SizedBox(
              width: 30,
              height: 32,
              child: Center(
                child: AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: selected ? 20 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: selected ? kLoginLime : const Color(0xFF878B84),
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _GoalRingsPainter extends CustomPainter {
  const _GoalRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 136.0;
    final center = Offset(size.width / 2, size.height / 2);
    final strokeW = 10.0 * scale;

    final trackPaint = Paint()
      ..color = const Color(0xFF252822)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    final radii = [61.0 * scale, 46.0 * scale, 31.0 * scale];
    for (final r in radii) {
      canvas.drawCircle(center, r, trackPaint);
    }

    const startAngle = -math.pi / 2;
    final arcs = [
      (r: radii[0], sweep: 2 * math.pi * (263.0 / 383.0), color: const Color(0xFFBFFE46)),
      (r: radii[1], sweep: 2 * math.pi * (210.0 / 289.0), color: const Color(0xFFD0FFAA)),
      (r: radii[2], sweep: 2 * math.pi * (109.0 / 195.0), color: const Color(0xFF95CE30)),
    ];

    for (final arc in arcs) {
      final paint = Paint()
        ..color = arc.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: arc.r),
        startAngle,
        arc.sweep,
        false,
        paint,
      );
    }

    final checkPaint = Paint()
      ..color = const Color(0xFFBDFF53)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final checkPath = Path()
      ..moveTo(59 * scale, 69 * scale)
      ..lineTo(65 * scale, 75 * scale)
      ..lineTo(78 * scale, 60 * scale);
    canvas.drawPath(checkPath, checkPaint);
  }

  @override
  bool shouldRepaint(covariant _GoalRingsPainter oldDelegate) => false;
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 168.0;
    final sy = size.height / 46.0;
    Offset pt(double x, double y) => Offset(x * sx, y * sy);

    const coords = [
      (3.0, 42.0),
      (26.0, 29.0),
      (45.0, 33.0),
      (67.0, 16.0),
      (87.0, 21.0),
      (111.0, 9.0),
      (132.0, 17.0),
      (161.0, 5.0),
    ];

    final area = Path()..moveTo(pt(coords.first.$1, coords.first.$2).dx,
        pt(coords.first.$1, coords.first.$2).dy);
    final line = Path()..moveTo(pt(coords.first.$1, coords.first.$2).dx,
        pt(coords.first.$1, coords.first.$2).dy);

    for (final c in coords.skip(1)) {
      final p = pt(c.$1, c.$2);
      area.lineTo(p.dx, p.dy);
      line.lineTo(p.dx, p.dy);
    }
    area
      ..lineTo(pt(161, 46).dx, pt(161, 46).dy)
      ..lineTo(pt(3, 46).dx, pt(3, 46).dy)
      ..close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x8CA9F42B),
          Color(0x00A9F42B),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(area, fillPaint);

    // Subtle vertical guide below active endpoint.
    final guidePaint = Paint()
      ..color = const Color(0xFFB6FF34)
      ..strokeWidth = 1.0;
    final endPt = pt(161, 5);
    for (double y = endPt.dy + 4; y < size.height; y += 3.5) {
      canvas.drawLine(
        Offset(endPt.dx, y),
        Offset(endPt.dx, math.min(size.height, y + 1.4)),
        guidePaint,
      );
    }

    final strokePaint = Paint()
      ..color = const Color(0xFFBBFB41)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, strokePaint);

    canvas.drawCircle(
      endPt,
      6.0,
      Paint()..color = const Color(0x45BBFC3C),
    );
    canvas.drawCircle(
      endPt,
      3.2,
      Paint()..color = const Color(0xFFC5FC46),
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => false;
}

class _ElevationProfilePainter extends CustomPainter {
  const _ElevationProfilePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 350.0;
    final sy = size.height / 56.0;
    Offset pt(double x, double y) => Offset(x * sx, y * sy);

    const coords = [
      (4.0, 49.0),
      (30.0, 41.0),
      (54.0, 47.0),
      (81.0, 36.0),
      (98.0, 36.0),
      (119.0, 28.0),
      (138.0, 34.0),
      (158.0, 21.0),
      (176.0, 30.0),
      (192.0, 26.0),
      (206.0, 30.0),
      (222.0, 18.0),
      (248.0, 11.0),
      (269.0, 17.0),
      (284.0, 18.0),
      (304.0, 6.0),
      (326.0, 14.0),
      (346.0, 4.0),
    ];

    final area = Path()..moveTo(pt(coords.first.$1, coords.first.$2).dx,
        pt(coords.first.$1, coords.first.$2).dy);
    final line = Path()..moveTo(pt(coords.first.$1, coords.first.$2).dx,
        pt(coords.first.$1, coords.first.$2).dy);

    for (final c in coords.skip(1)) {
      final p = pt(c.$1, c.$2);
      area.lineTo(p.dx, p.dy);
      line.lineTo(p.dx, p.dy);
    }
    area
      ..lineTo(pt(346, 56).dx, pt(346, 56).dy)
      ..lineTo(pt(4, 56).dx, pt(4, 56).dy)
      ..close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x87B6FE36),
          Color(0x00B6FE36),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(area, fillPaint);

    final strokePaint = Paint()
      ..color = const Color(0xFFBCFF4A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, strokePaint);

    final startPt = pt(coords.first.$1, coords.first.$2);
    final endPt = pt(coords.last.$1, coords.last.$2);

    canvas.drawCircle(startPt, 3.0, Paint()..color = const Color(0xFF090A0A));
    canvas.drawCircle(
      startPt,
      3.0,
      Paint()
        ..color = const Color(0xFFBCFF4A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    canvas.drawCircle(
      endPt,
      6.0,
      Paint()..color = const Color(0x45BCFF4A),
    );
    canvas.drawCircle(
      endPt,
      3.5,
      Paint()..color = const Color(0xFFBCFF4A),
    );
  }

  @override
  bool shouldRepaint(covariant _ElevationProfilePainter oldDelegate) => false;
}
