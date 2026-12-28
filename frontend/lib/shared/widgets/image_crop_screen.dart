import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_buttons.dart';

enum CropAspectPreset {
  original('Original'),
  story916('9:16'),
  portrait45('4:5'),
  square11('1:1'),
  wide169('16:9');

  const CropAspectPreset(this.label);
  final String label;
}

class ImageCropScreen extends StatefulWidget {
  const ImageCropScreen({
    super.key,
    required this.sourceFile,
    this.isCircleProfile = false,
    this.initialPreset = CropAspectPreset.original,
  });

  final File sourceFile;
  final bool isCircleProfile;
  final CropAspectPreset initialPreset;

  static Future<File?> cropForProfile(BuildContext context, File file) {
    return Navigator.of(context).push<File>(
      MaterialPageRoute<File>(
        builder: (_) => ImageCropScreen(
          sourceFile: file,
          isCircleProfile: true,
          initialPreset: CropAspectPreset.square11,
        ),
      ),
    );
  }

  static Future<File?> cropForFlex(
    BuildContext context,
    File file, {
    CropAspectPreset initialPreset = CropAspectPreset.original,
  }) {
    return Navigator.of(context).push<File>(
      MaterialPageRoute<File>(
        builder: (_) => ImageCropScreen(
          sourceFile: file,
          isCircleProfile: false,
          initialPreset: initialPreset,
        ),
      ),
    );
  }

  @override
  State<ImageCropScreen> createState() => _ImageCropScreenState();
}

class _ImageCropScreenState extends State<ImageCropScreen> {
  ui.Image? _image;
  late CropAspectPreset _preset;
  double _zoom = 1.0;
  double _scaleStartZoom = 1.0;
  Offset _pan = Offset.zero;
  Offset _scaleStartPan = Offset.zero;
  Offset _scaleStartFocal = Offset.zero;
  bool _exporting = false;
  Rect? _lastCropRect;

  @override
  void initState() {
    super.initState();
    _preset = widget.isCircleProfile
        ? CropAspectPreset.square11
        : widget.initialPreset;
    _decodeSource();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decodeSource() async {
    try {
      final bytes = await widget.sourceFile.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (mounted) {
        setState(() => _image = frame.image);
      } else {
        frame.image.dispose();
      }
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  double _targetRatio(ui.Image img) {
    return switch (_preset) {
      CropAspectPreset.original => img.width / math.max(1, img.height),
      CropAspectPreset.story916 => 9.0 / 16.0,
      CropAspectPreset.portrait45 => 4.0 / 5.0,
      CropAspectPreset.square11 => 1.0,
      CropAspectPreset.wide169 => 16.0 / 9.0,
    };
  }

  Rect _computeCropRect(Size viewSize, ui.Image img) {
    final ratio = _targetRatio(img);
    final maxW = math.max(40.0, viewSize.width - 36.0);
    final maxH = math.max(40.0, viewSize.height - 36.0);
    var cropW = maxW;
    var cropH = cropW / ratio;
    if (cropH > maxH) {
      cropH = maxH;
      cropW = cropH * ratio;
    }
    return Rect.fromCenter(
      center: Offset(viewSize.width / 2, viewSize.height / 2),
      width: cropW,
      height: cropH,
    );
  }

  Offset _clampPan(Offset rawPan, Rect cropRect, ui.Image img, double zoom) {
    final baseScale = math.max(
      cropRect.width / img.width,
      cropRect.height / img.height,
    );
    final dispW = img.width * baseScale * zoom;
    final dispH = img.height * baseScale * zoom;
    final maxDx = math.max(0.0, (dispW - cropRect.width) / 2.0);
    final maxDy = math.max(0.0, (dispH - cropRect.height) / 2.0);
    return Offset(
      rawPan.dx.clamp(-maxDx, maxDx),
      rawPan.dy.clamp(-maxDy, maxDy),
    );
  }

  Future<void> _applyCrop() async {
    final img = _image;
    final cropRect = _lastCropRect;
    if (img == null || cropRect == null || _exporting) return;

    setState(() => _exporting = true);
    try {
      final baseScale = math.max(
        cropRect.width / img.width,
        cropRect.height / img.height,
      );
      final effectiveScale = baseScale * _zoom;
      final dispW = img.width * effectiveScale;
      final dispH = img.height * effectiveScale;

      final imgLeft = cropRect.center.dx + _pan.dx - dispW / 2.0;
      final imgTop = cropRect.center.dy + _pan.dy - dispH / 2.0;

      final srcLeft =
          ((cropRect.left - imgLeft) / effectiveScale).clamp(0.0, img.width - 1.0);
      final srcTop =
          ((cropRect.top - imgTop) / effectiveScale).clamp(0.0, img.height - 1.0);
      final srcW =
          (cropRect.width / effectiveScale).clamp(1.0, img.width - srcLeft);
      final srcH =
          (cropRect.height / effectiveScale).clamp(1.0, img.height - srcTop);

      // Export at full cropped native pixel resolution (capped at 4096px for safety).
      const maxOutSide = 4096.0;
      final outScale = math.min(1.0, maxOutSide / math.max(srcW, srcH));
      final outW = math.max(2, (srcW * outScale).round());
      final outH = math.max(2, (srcH * outScale).round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(srcLeft, srcTop, srcW, srcH),
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final croppedImage = await picture.toImage(outW, outH);
      picture.dispose();

      final byteData =
          await croppedImage.toByteData(format: ui.ImageByteFormat.png);
      croppedImage.dispose();
      if (byteData == null) {
        if (mounted) Navigator.of(context).pop();
        return;
      }

      _pruneOldCropTempFiles();
      final outFile = File(
        '${Directory.systemTemp.path}/evolio_crop_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (mounted) Navigator.of(context).pop(outFile);
    } catch (_) {
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _pruneOldCropTempFiles() {
    try {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 10));
      for (final entity in Directory.systemTemp.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : '';
        if (!name.startsWith('evolio_crop_') || !name.endsWith('.png')) continue;
        if (entity.lastModifiedSync().isBefore(cutoff)) {
          entity.deleteSync();
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final img = _image;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    onPressed:
                        _exporting ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, color: Colors.white),
                  ),
                  const Expanded(
                    child: Text(
                      'Crop Photo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _zoom = 1.0;
                        _pan = Offset.zero;
                      });
                    },
                    child: Text(
                      'Reset',
                      style: TextStyle(
                        color: colors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: img == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final viewSize = constraints.biggest;
                        final cropRect = _computeCropRect(viewSize, img);
                        _lastCropRect = cropRect;

                        final baseScale = math.max(
                          cropRect.width / img.width,
                          cropRect.height / img.height,
                        );
                        final dispW = img.width * baseScale * _zoom;
                        final dispH = img.height * baseScale * _zoom;
                        final clampedPan =
                            _clampPan(_pan, cropRect, img, _zoom);
                        final left =
                            cropRect.center.dx + clampedPan.dx - dispW / 2.0;
                        final top =
                            cropRect.center.dy + clampedPan.dy - dispH / 2.0;

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: (details) {
                            _scaleStartZoom = _zoom;
                            _scaleStartPan = _pan;
                            _scaleStartFocal = details.localFocalPoint;
                          },
                          onScaleUpdate: (details) {
                            final nextZoom =
                                (_scaleStartZoom * details.scale).clamp(1.0, 5.0);
                            final delta =
                                details.localFocalPoint - _scaleStartFocal;
                            final nextPan = _clampPan(
                              _scaleStartPan + delta,
                              cropRect,
                              img,
                              nextZoom,
                            );
                            setState(() {
                              _zoom = nextZoom;
                              _pan = nextPan;
                            });
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Positioned(
                                left: left,
                                top: top,
                                width: dispW,
                                height: dispH,
                                child: RawImage(
                                  image: img,
                                  fit: BoxFit.fill,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _CropMaskPainter(
                                    cropRect: cropRect,
                                    isCircle: widget.isCircleProfile,
                                    accentColor: colors.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            if (!widget.isCircleProfile && img != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: CropAspectPreset.values.map((p) {
                      final selected = _preset == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _preset = p;
                              _pan = Offset.zero;
                              _zoom = 1.0;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? colors.accent
                                  : Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              p.label,
                              style: TextStyle(
                                color: selected
                                    ? colors.accentText
                                    : Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: PrimaryButton(
                label: 'Apply Crop',
                icon: LucideIcons.check,
                isLoading: _exporting,
                onPressed: _applyCrop,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  const _CropMaskPainter({
    required this.cropRect,
    required this.isCircle,
    required this.accentColor,
  });

  final Rect cropRect;
  final bool isCircle;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final overlayPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final holePath = Path();
    if (isCircle) {
      holePath.addOval(cropRect);
    } else {
      holePath.addRect(cropRect);
    }
    final mask = Path.combine(PathOperation.difference, overlayPath, holePath);
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.68),
    );

    if (!isCircle) {
      final gridPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = 0.8;
      for (var i = 1; i <= 2; i++) {
        final gx = cropRect.left + cropRect.width * (i / 3.0);
        final gy = cropRect.top + cropRect.height * (i / 3.0);
        canvas.drawLine(
          Offset(gx, cropRect.top),
          Offset(gx, cropRect.bottom),
          gridPaint,
        );
        canvas.drawLine(
          Offset(cropRect.left, gy),
          Offset(cropRect.right, gy),
          gridPaint,
        );
      }
      canvas.drawRect(
        cropRect,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    } else {
      canvas.drawOval(
        cropRect,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect ||
      oldDelegate.isCircle != isCircle ||
      oldDelegate.accentColor != accentColor;
}
