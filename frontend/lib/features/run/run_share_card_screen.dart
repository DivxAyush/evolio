import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/run_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/pro_unlock_provider.dart';
import '../../shared/providers/run_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/pro_upgrade_gate.dart';
import '../../shared/widgets/smart_athletics_logo.dart';

class RunShareHelper {
  RunShareHelper._();

  static final ImagePicker _picker = ImagePicker();

  static Future<void> pickPhotoAndOpen(
    BuildContext context,
    RunModel run,
  ) async {
    final container = ProviderScope.containerOf(context);
    final user = container.read(userProvider);
    if (!(user?.isProActive ?? false)) {
      await ProUpgradeSheet.show(
        context,
        featureTitle: 'Smart Athletics Photo Flex',
        featureSubtitle:
            'Print your run distance, pace, and route map onto your photo for WhatsApp Status & Instagram Stories.',
        icon: LucideIcons.camera,
      );
      return;
    }

    unawaited(
      container
          .read(proUnlockProvider.notifier)
          .markFeatureSeen(ProFeatureDot.photoFlex),
    );

    final colors = context.evolioColors;
    final source = await AppBottomSheet.show<ImageSource>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Took Your Result',
        maxHeightFactor: 0.36,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pick or snap a photo to print your run stats & route on it (never uploaded to server).',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(LucideIcons.camera, color: colors.accent),
              title: const Text('Take Photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: Icon(LucideIcons.image, color: colors.primaryText),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;

    XFile? picked;
    try {
      picked = await _picker.pickImage(source: source, imageQuality: 95);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open camera or gallery. Check permissions.'),
        ),
      );
      return;
    }
    if (picked == null || !context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RunShareCardScreen(
          photoFile: File(picked!.path),
          run: run,
        ),
      ),
    );
  }
}

class RunShareCardScreen extends ConsumerStatefulWidget {
  const RunShareCardScreen({
    super.key,
    required this.photoFile,
    required this.run,
  });

  final File photoFile;
  final RunModel run;

  @override
  ConsumerState<RunShareCardScreen> createState() => _RunShareCardScreenState();
}

class _RunShareCardScreenState extends ConsumerState<RunShareCardScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  late File _photoFile;
  bool _limeAccent = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _photoFile = widget.photoFile;
  }

  String _formatVerboseTime(int totalSeconds) {
    if (totalSeconds <= 0) return '0s';
    final hrs = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    if (hrs > 0) return '${hrs}h ${mins}m';
    if (mins > 0) return '${mins}m ${secs}s';
    return '${secs}s';
  }

  Future<Uint8List?> _renderPngBytes() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _saveToGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _renderPngBytes();
      if (bytes == null) return;
      final ok = await ref.read(stridioNativeServiceProvider).saveImageToGallery(
            bytes,
            fileName: 'smart_athletics_${DateTime.now().millisecondsSinceEpoch}.png',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Saved to Gallery (Pictures/Smart Athletics).'
                : 'Unable to save image to gallery.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(String target) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _renderPngBytes();
      if (bytes == null) return;
      await ref.read(stridioNativeServiceProvider).shareRunCard(
            bytes,
            target: target,
            fileName: 'smart_athletics_result.png',
          );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (picked != null && mounted) {
        setState(() => _photoFile = File(picked.path));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to pick image. Check gallery permissions.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final accentColor = _limeAccent ? const Color(0xFFCCF954) : Colors.white;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Took Your Result',
              onBack: () => Navigator.of(context).pop(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIconButton(
                    icon: LucideIcons.palette,
                    semanticLabel: 'Toggle color accent',
                    size: 36,
                    iconSize: 17,
                    onPressed: () => setState(() => _limeAccent = !_limeAccent),
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    icon: LucideIcons.image,
                    semanticLabel: 'Change photo',
                    size: 36,
                    iconSize: 17,
                    onPressed: _changePhoto,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final h = box.maxHeight;
                            final w = box.maxWidth;
                            final distFont = (w * 0.135).clamp(30.0, 44.0).toDouble();
                            final metricFont = (w * 0.082).clamp(20.0, 27.0).toDouble();
                            final routeHeight = (h * 0.30).clamp(110.0, 190.0).toDouble();

                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.file(_photoFile, fit: BoxFit.cover),
                                // Balanced top & bottom vignette for crisp legibility
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withValues(alpha: 0.62),
                                        Colors.black.withValues(alpha: 0.12),
                                        Colors.black.withValues(alpha: 0.16),
                                        Colors.black.withValues(alpha: 0.68),
                                      ],
                                      stops: const [0.0, 0.34, 0.66, 1.0],
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: w * 0.075,
                                    vertical: h * 0.052,
                                  ),
                                  child: Column(
                                    children: [
                                      _HeroStatBlock(
                                        label: 'DISTANCE',
                                        value:
                                            '${StridioFormat.distanceKm(run.distanceMeters)} km',
                                        fontSize: distFont,
                                      ),
                                      SizedBox(height: h * 0.026),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _HeroStatBlock(
                                              label: 'PACE',
                                              value:
                                                  '${StridioFormat.pace(run.avgPaceSecondsPerKm)} /km',
                                              fontSize: metricFont,
                                            ),
                                          ),
                                          Container(
                                            width: 1,
                                            height: metricFont * 1.45,
                                            color: Colors.white.withValues(alpha: 0.28),
                                          ),
                                          Expanded(
                                            child: _HeroStatBlock(
                                              label: 'TIME',
                                              value:
                                                  _formatVerboseTime(run.movingSeconds),
                                              fontSize: metricFont,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (run.caloriesBurned > 0) ...[
                                        SizedBox(height: h * 0.016),
                                        Text(
                                          '${run.caloriesBurned} kcal',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.88),
                                            fontSize: (w * 0.044).clamp(13.0, 16.0).toDouble(),
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.4,
                                            shadows: const [
                                              Shadow(color: Colors.black54, blurRadius: 8),
                                            ],
                                          ),
                                        ),
                                      ],
                                      const Spacer(),
                                      if (run.routePoints.length >= 2)
                                        SizedBox(
                                          width: double.infinity,
                                          height: routeHeight,
                                          child: CustomPaint(
                                            painter: _PureRouteTracePainter(
                                              points: run.routePoints,
                                              color: accentColor,
                                            ),
                                          ),
                                        ),
                                      const Spacer(),
                                      // Bottom-center larger brand lockup (no quotations)
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SmartAthleticsLockup(
                                            iconSize: (w * 0.095).clamp(26.0, 34.0).toDouble(),
                                            fontSize: (w * 0.072).clamp(20.0, 26.0).toDouble(),
                                            iconColor: accentColor,
                                            textColor: Colors.white,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            AppConstants.brandWordmark,
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.78),
                                              fontSize: (w * 0.042).clamp(12.0, 15.0).toDouble(),
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.6,
                                              shadows: const [
                                                Shadow(
                                                  color: Colors.black54,
                                                  blurRadius: 8,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: _ShareActionPill(
                      icon: LucideIcons.download,
                      label: 'Save Gallery',
                      accent: true,
                      busy: _busy,
                      onTap: _saveToGallery,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ShareActionPill(
                      icon: LucideIcons.messageCircle,
                      label: 'WA Status',
                      busy: _busy,
                      onTap: () => _share('whatsapp'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ShareActionPill(
                      icon: LucideIcons.aperture,
                      label: 'Insta Story',
                      busy: _busy,
                      onTap: () => _share('instagram_story'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ShareActionPill(
                    icon: LucideIcons.share2,
                    label: 'More',
                    compact: true,
                    busy: _busy,
                    onTap: () => _share('system'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStatBlock extends StatelessWidget {
  const _HeroStatBlock({
    required this.label,
    required this.value,
    required this.fontSize,
  });

  final String label;
  final String value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              height: 1.05,
              letterSpacing: -0.6,
              fontFeatures: const [FontFeature.tabularFigures()],
              shadows: const [Shadow(color: Colors.black54, blurRadius: 10)],
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareActionPill extends StatelessWidget {
  const _ShareActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
    this.compact = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;
  final bool compact;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final bg = accent ? colors.accent : colors.surface;
    final fg = accent ? colors.accentText : colors.primaryText;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 8,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: accent ? null : Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PureRouteTracePainter extends CustomPainter {
  const _PureRouteTracePainter({
    required this.points,
    required this.color,
  });

  final List<RunPoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    double minLat = points.first.lat;
    double maxLat = points.first.lat;
    double minLng = points.first.lng;
    double maxLng = points.first.lng;
    for (final p in points) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLng = math.min(minLng, p.lng);
      maxLng = math.max(maxLng, p.lng);
    }

    final spanLat = math.max(maxLat - minLat, 0.0001);
    final cosLat = math.cos(((minLat + maxLat) / 2.0) * math.pi / 180.0);
    final spanLng = math.max((maxLng - minLng) * cosLat, 0.0001);

    const pad = 12.0;
    final drawW = size.width - pad * 2;
    final drawH = size.height - pad * 2;
    final scale = math.min(drawW / spanLng, drawH / spanLat);
    final offsetX = (size.width - spanLng * scale) / 2.0;
    final offsetY = (size.height - spanLat * scale) / 2.0;

    const maxDrawPoints = 600;
    final step = points.length > maxDrawPoints
        ? (points.length / maxDrawPoints).ceil()
        : 1;

    final path = Path();
    Offset? startPt;
    Offset? endPt;
    for (int i = 0; i < points.length; i += step) {
      final p = points[i];
      final x = offsetX + ((p.lng - minLng) * cosLat) * scale;
      final y = offsetY + (maxLat - p.lat) * scale;
      if (i == 0) {
        startPt = Offset(x, y);
        path.moveTo(x, y);
      } else {
        endPt = Offset(x, y);
        path.lineTo(x, y);
      }
    }
    if ((points.length - 1) % step != 0) {
      final last = points.last;
      final x = offsetX + ((last.lng - minLng) * cosLat) * scale;
      final y = offsetY + (maxLat - last.lat) * scale;
      endPt = Offset(x, y);
      path.lineTo(x, y);
    }

    // Crisp subtle shadow casing instead of heavy neon glow.
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, shadow);
    canvas.drawPath(path, stroke);

    if (startPt != null) {
      canvas.drawCircle(startPt, 5.5, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawCircle(startPt, 3.6, Paint()..color = Colors.white);
    }
    if (endPt != null) {
      canvas.drawCircle(endPt, 6.2, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawCircle(endPt, 4.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _PureRouteTracePainter oldDelegate) {
    if (oldDelegate.color != color ||
        oldDelegate.points.length != points.length) {
      return true;
    }
    if (points.isEmpty) return false;
    return oldDelegate.points.first.lat != points.first.lat ||
        oldDelegate.points.first.lng != points.first.lng ||
        oldDelegate.points.last.lat != points.last.lat ||
        oldDelegate.points.last.lng != points.last.lng;
  }
}
