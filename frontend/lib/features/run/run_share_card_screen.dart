import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/run_model.dart';
import '../../shared/providers/run_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/smart_athletics_logo.dart';

class RunShareHelper {
  RunShareHelper._();

  static final ImagePicker _picker = ImagePicker();

  static Future<void> pickPhotoAndOpen(
    BuildContext context,
    RunModel run,
  ) async {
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

    final picked = await _picker.pickImage(source: source, imageQuality: 95);
    if (picked == null || !context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RunShareCardScreen(
          photoFile: File(picked.path),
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
  int _sloganIdx = 0;
  bool _busy = false;

  static const _slogans = [
    'The art of showing up.',
    'Took the result. Zero excuses.',
    'Outran yesterday.',
    'Main character miles.',
    'Pace locked. Job done.',
  ];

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
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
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
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (picked != null && mounted) {
      setState(() => _photoFile = File(picked.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final run = widget.run;
    final accentColor = _limeAccent ? EvolioColors.limeGreen : Colors.white;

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
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(_photoFile, fit: BoxFit.cover),
                            // Subtle dark vignette for legibility
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.56),
                                    Colors.black.withValues(alpha: 0.14),
                                    Colors.black.withValues(alpha: 0.18),
                                    Colors.black.withValues(alpha: 0.62),
                                  ],
                                  stops: const [0.0, 0.34, 0.66, 1.0],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 28,
                              ),
                              child: Column(
                                children: [
                                  _StatBlock(
                                    label: 'Distance',
                                    value:
                                        '${StridioFormat.distanceKm(run.distanceMeters)} km',
                                  ),
                                  const SizedBox(height: 14),
                                  _StatBlock(
                                    label: 'Pace',
                                    value:
                                        '${StridioFormat.pace(run.avgPaceSecondsPerKm)} /km',
                                  ),
                                  const SizedBox(height: 14),
                                  _StatBlock(
                                    label: 'Time',
                                    value: _formatVerboseTime(run.movingSeconds),
                                  ),
                                  const SizedBox(height: 18),
                                  if (run.routePoints.length >= 2)
                                    SizedBox(
                                      width: 118,
                                      height: 92,
                                      child: CustomPaint(
                                        painter: _PureRouteTracePainter(
                                          points: run.routePoints,
                                          color: accentColor,
                                        ),
                                      ),
                                    ),
                                  const Spacer(),
                                  SmartAthleticsLockup(
                                    iconSize: 22,
                                    fontSize: 17,
                                    iconColor: accentColor,
                                    textColor: Colors.white,
                                  ),
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _slogans[_sloganIdx],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
              child: GestureDetector(
                onTap: () => setState(
                  () => _sloganIdx = (_sloganIdx + 1) % _slogans.length,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.sparkles, size: 13, color: colors.accent),
                      const SizedBox(width: 6),
                      Text(
                        'Tap to switch vibe: "${_slogans[_sloganIdx]}"',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.primaryText,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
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

    const pad = 6.0;
    final drawW = size.width - pad * 2;
    final drawH = size.height - pad * 2;
    final scale = math.min(drawW / spanLng, drawH / spanLat);
    final offsetX = (size.width - spanLng * scale) / 2.0;
    final offsetY = (size.height - spanLat * scale) / 2.0;

    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final x = offsetX + ((p.lng - minLng) * cosLat) * scale;
      final y = offsetY + (maxLat - p.lat) * scale;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final glow = Paint()
      ..color = color.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, glow);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _PureRouteTracePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.points.length != points.length;
}
