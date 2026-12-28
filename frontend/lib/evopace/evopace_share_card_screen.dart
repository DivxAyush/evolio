import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/image_crop_screen.dart';
import '../shared/widgets/pro_upgrade_gate.dart';
import 'evopace_logo.dart';
import 'evopace_model.dart';
import 'evopace_provider.dart';

enum FlexGraphicStyle {
  route('Route Line'),
  shoe('Shoe Icon'),
  achievement('Achievement'),
  clean('Stats Only');

  const FlexGraphicStyle(this.label);
  final String label;
}

enum FlexLayoutStyle {
  grid('Row Grid'),
  stacked('Line by Line'),
  split('Hero Split');

  const FlexLayoutStyle(this.label);
  final String label;
}

enum FlexMetricType {
  distance('Distance'),
  pace('Pace'),
  time('Time'),
  elevGain('Elev Gain'),
  maxElev('Max Elev'),
  steps('Steps'),
  calories('Calories');

  const FlexMetricType(this.label);
  final String label;
}

class _MetricItemConfig {
  const _MetricItemConfig({
    required this.type,
    required this.enabled,
  });

  final FlexMetricType type;
  final bool enabled;

  _MetricItemConfig copyWith({bool? enabled}) => _MetricItemConfig(
        type: type,
        enabled: enabled ?? this.enabled,
      );
}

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
        featureTitle: 'EvoPace Photo & Video Flex',
        featureSubtitle:
            'Print your run route, shoe/achievement badge, and stats onto high-res photos or videos for Status & Stories.',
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
    final choice = await AppBottomSheet.show<({bool isVideo, ImageSource source})>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Took Your Result',
        maxHeightFactor: 0.50,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pick a photo or video to overlay your workout stats & route in original quality.',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(LucideIcons.camera, color: colors.accent),
              title: const Text('Take Photo'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: false, source: ImageSource.camera)),
            ),
            ListTile(
              leading: Icon(LucideIcons.image, color: colors.primaryText),
              title: const Text('Choose Photo from Gallery'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: false, source: ImageSource.gallery)),
            ),
            ListTile(
              leading: Icon(LucideIcons.video, color: colors.accent),
              title: const Text('Record Video'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: true, source: ImageSource.camera)),
            ),
            ListTile(
              leading: Icon(LucideIcons.film, color: colors.primaryText),
              title: const Text('Choose Video from Gallery'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: true, source: ImageSource.gallery)),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;

    XFile? picked;
    try {
      picked = choice.isVideo
          ? await _picker.pickVideo(source: choice.source)
          : await _picker.pickImage(source: choice.source, imageQuality: 100);
    } catch (_) {
      if (!context.mounted) return;
      EvolioToast.error(
        context,
        'Unable to open camera or gallery. Check permissions.',
      );
      return;
    }
    if (picked == null || !context.mounted) return;

    File mediaFile = File(picked.path);
    if (!choice.isVideo) {
      final cropped = await ImageCropScreen.cropForFlex(context, mediaFile);
      if (cropped == null || !context.mounted) return;
      mediaFile = cropped;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RunShareCardScreen(
          photoFile: mediaFile,
          run: run,
          isVideo: choice.isVideo,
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
    this.isVideo = false,
  });

  final File photoFile;
  final RunModel run;
  final bool isVideo;

  @override
  ConsumerState<RunShareCardScreen> createState() => _RunShareCardScreenState();
}

class _RunShareCardScreenState extends ConsumerState<RunShareCardScreen> {
  final GlobalKey _overlayKey = GlobalKey();
  late File _mediaFile;
  late bool _isVideo;

  ui.Image? _decodedPhoto;
  double _canvasAspect = 9.0 / 16.0;
  int _videoWidth = 1080;
  int _videoHeight = 1920;
  bool _muted = false;
  int _videoViewKey = 0;
  MethodChannel? _videoPreviewChannel;

  // Interactive drag + double-finger pinch transform for the whole printed overlay.
  Offset _overlayOffset = Offset.zero;
  double _overlayScale = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  double _gestureStartScale = 1.0;
  Offset _gestureStartFocal = Offset.zero;

  // Style & layout options
  static const List<Color> _paletteColors = [
    Color(0xFFCCF954), // Evolio Lime
    Color(0xFF22C55E), // Electric Green
    Color(0xFFEF4444), // Crimson Red
    Color(0xFFFACC15), // Solar Yellow
    Color(0xFFFF5A1F), // Strava Orange
    Color(0xFF38BDF8), // Sky Cyan
    Color(0xFFC084FC), // Violet
    Color(0xFFFFFFFF), // Pure White
  ];

  int _colorIndex = 0;
  FlexGraphicStyle _graphicStyle = FlexGraphicStyle.route;
  FlexLayoutStyle _layoutStyle = FlexLayoutStyle.grid;
  List<_MetricItemConfig> _metricConfigs = const [
    _MetricItemConfig(type: FlexMetricType.distance, enabled: true),
    _MetricItemConfig(type: FlexMetricType.pace, enabled: true),
    _MetricItemConfig(type: FlexMetricType.time, enabled: true),
    _MetricItemConfig(type: FlexMetricType.elevGain, enabled: true),
    _MetricItemConfig(type: FlexMetricType.maxElev, enabled: true),
    _MetricItemConfig(type: FlexMetricType.steps, enabled: false),
    _MetricItemConfig(type: FlexMetricType.calories, enabled: false),
  ];

  bool _busy = false;
  String? _busyLabel;
  String? _cachedExportedVideoPath;
  String? _lastOverlaySignature;

  @override
  void initState() {
    super.initState();
    _mediaFile = widget.photoFile;
    _isVideo = widget.isVideo;
    if (widget.run.routePoints.length < 2) {
      _graphicStyle = FlexGraphicStyle.shoe;
    }
    _loadMediaDimensions();
  }

  @override
  void dispose() {
    _decodedPhoto?.dispose();
    super.dispose();
  }

  Future<void> _loadMediaDimensions() async {
    if (_isVideo) {
      final meta = await ref
          .read(stridioNativeServiceProvider)
          .getVideoMetadata(_mediaFile.path);
      if (!mounted) return;
      final w = math.max(1, meta.width);
      final h = math.max(1, meta.height);
      setState(() {
        _videoWidth = w;
        _videoHeight = h;
        _canvasAspect = (w / h).clamp(0.45, 2.0);
      });
    } else {
      try {
        final bytes = await _mediaFile.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        _decodedPhoto?.dispose();
        setState(() {
          _decodedPhoto = frame.image;
          _canvasAspect =
              (frame.image.width / math.max(1, frame.image.height))
                  .clamp(0.45, 2.0);
        });
      } catch (_) {}
    }
  }

  String _currentSignature() {
    final enabled = _metricConfigs
        .where((c) => c.enabled)
        .map((c) => c.type.name)
        .join(',');
    return '${_mediaFile.path}|$_colorIndex|${_graphicStyle.name}|${_layoutStyle.name}|$enabled|${_overlayOffset.dx.toStringAsFixed(1)},${_overlayOffset.dy.toStringAsFixed(1)}|${_overlayScale.toStringAsFixed(3)}';
  }

  Future<Uint8List?> _captureOverlayBytes({required double targetWidth}) async {
    final boundary = _overlayKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    try {
      final logicalW = math.max(1.0, boundary.size.width);
      final pixelRatio = (targetWidth / logicalW).clamp(2.5, 6.0);
      final overlayImg = await boundary.toImage(pixelRatio: pixelRatio);
      try {
        final bd = await overlayImg.toByteData(format: ui.ImageByteFormat.png);
        return bd?.buffer.asUint8List();
      } finally {
        overlayImg.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _renderHighResPhotoBytes() async {
    final bg = _decodedPhoto;
    final boundary = _overlayKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;

    if (bg == null) {
      return _captureOverlayBytes(targetWidth: 1620);
    }

    try {
      // Export at full original/cropped photo resolution (minimum 1440px wide, up to 3840px)
      // so neither photo nor printed text/graph has any blur.
      final outW = bg.width.clamp(2, 3840);
      final outH = bg.height.clamp(2, 3840);
      final logicalW = math.max(1.0, boundary.size.width);
      final ratio = (outW / logicalW).clamp(2.0, 6.0);
      final overlayImg = await boundary.toImage(pixelRatio: ratio);

      try {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawImageRect(
          bg,
          Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble()),
          Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        canvas.drawImageRect(
          overlayImg,
          Rect.fromLTWH(
            0,
            0,
            overlayImg.width.toDouble(),
            overlayImg.height.toDouble(),
          ),
          Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
          Paint()..filterQuality = FilterQuality.high,
        );
        final pic = recorder.endRecording();
        final composite = await pic.toImage(outW, outH);
        pic.dispose();
        try {
          final bd = await composite.toByteData(format: ui.ImageByteFormat.png);
          return bd?.buffer.asUint8List();
        } finally {
          composite.dispose();
        }
      } finally {
        overlayImg.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  Future<String?> _prepareExportedVideoPath() async {
    final sig = _currentSignature();
    if (_cachedExportedVideoPath != null &&
        _lastOverlaySignature == sig &&
        File(_cachedExportedVideoPath!).existsSync()) {
      return _cachedExportedVideoPath;
    }

    final overlayBytes = await _captureOverlayBytes(
      targetWidth: _videoWidth.toDouble().clamp(720.0, 1920.0),
    );
    if (overlayBytes == null) return null;

    final outPath = await ref.read(stridioNativeServiceProvider).exportFlexVideo(
          videoPath: _mediaFile.path,
          overlayBytes: overlayBytes,
        );
    if (outPath != null) {
      _cachedExportedVideoPath = outPath;
      _lastOverlaySignature = sig;
    }
    return outPath;
  }

  Future<void> _saveToGallery() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = _isVideo ? 'Rendering HD video...' : 'Saving high-res...';
    });
    try {
      final native = ref.read(stridioNativeServiceProvider);
      if (_isVideo) {
        final outPath = await _prepareExportedVideoPath();
        if (outPath == null) {
          if (mounted) {
            EvolioToast.error(context, 'Unable to render video flex.');
          }
          return;
        }
        final ok = await native.saveVideoToGallery(
          outPath,
          fileName: 'evopace_${DateTime.now().millisecondsSinceEpoch}.mp4',
        );
        if (!mounted) return;
        EvolioToast.show(
          context,
          ok
              ? 'Saved HD video to Gallery (Movies/EvoPace).'
              : 'Unable to save video to gallery.',
          isError: !ok,
        );
      } else {
        final bytes = await _renderHighResPhotoBytes();
        if (bytes == null) {
          if (mounted) EvolioToast.error(context, 'Unable to render photo flex.');
          return;
        }
        final ok = await native.saveImageToGallery(
          bytes,
          fileName: 'evopace_${DateTime.now().millisecondsSinceEpoch}.png',
        );
        if (!mounted) return;
        EvolioToast.show(
          context,
          ok
              ? 'Saved original-quality Flex to Gallery.'
              : 'Unable to save image to gallery.',
          isError: !ok,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<void> _share(String target) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = _isVideo ? 'Preparing video...' : 'Preparing photo...';
    });
    try {
      final native = ref.read(stridioNativeServiceProvider);
      if (_isVideo) {
        final outPath = await _prepareExportedVideoPath();
        if (outPath == null) {
          if (mounted) {
            EvolioToast.error(context, 'Unable to render video flex.');
          }
          return;
        }
        await native.shareVideoCard(outPath, target: target);
      } else {
        final bytes = await _renderHighResPhotoBytes();
        if (bytes == null) {
          if (mounted) EvolioToast.error(context, 'Unable to render photo flex.');
          return;
        }
        await native.shareRunCard(
          bytes,
          target: target,
          fileName: 'evopace_result.png',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<void> _cropPhoto() async {
    if (_isVideo || _busy) return;
    final cropped = await ImageCropScreen.cropForFlex(context, _mediaFile);
    if (cropped != null && mounted) {
      setState(() => _mediaFile = cropped);
      await _loadMediaDimensions();
    }
  }

  Future<void> _changeMedia() async {
    if (_busy) return;
    final colors = context.evolioColors;
    final choice = await AppBottomSheet.show<({bool isVideo, ImageSource source})>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Switch Photo or Video',
        maxHeightFactor: 0.42,
        child: Column(
          children: [
            ListTile(
              leading: Icon(LucideIcons.image, color: colors.accent),
              title: const Text('Choose Photo (with Crop)'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: false, source: ImageSource.gallery)),
            ),
            ListTile(
              leading: Icon(LucideIcons.film, color: colors.primaryText),
              title: const Text('Choose Video'),
              onTap: () => Navigator.of(ctx)
                  .pop((isVideo: true, source: ImageSource.gallery)),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    try {
      final picked = choice.isVideo
          ? await ImagePicker().pickVideo(source: choice.source)
          : await ImagePicker()
              .pickImage(source: choice.source, imageQuality: 100);
      if (picked == null || !mounted) return;
      File nextFile = File(picked.path);
      if (!choice.isVideo) {
        final cropped = await ImageCropScreen.cropForFlex(context, nextFile);
        if (cropped == null || !mounted) return;
        nextFile = cropped;
      }
      setState(() {
        _mediaFile = nextFile;
        _isVideo = choice.isVideo;
        _videoViewKey += 1;
        _cachedExportedVideoPath = null;
      });
      await _loadMediaDimensions();
    } catch (_) {
      if (mounted) EvolioToast.error(context, 'Unable to load selected media.');
    }
  }

  Future<void> _openCustomizeSheet() async {
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => _CustomizeFlexSheet(
        graphicStyle: _graphicStyle,
        layoutStyle: _layoutStyle,
        metricConfigs: _metricConfigs,
        isWalk: widget.run.activityType == EvoPaceActivityType.walk,
        onChanged: (graphic, layout, configs) {
          setState(() {
            _graphicStyle = graphic;
            _layoutStyle = layout;
            _metricConfigs = configs;
          });
        },
      ),
    );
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

  String _metricValue(FlexMetricType type) {
    final r = widget.run;
    return switch (type) {
      FlexMetricType.distance => '${StridioFormat.distanceKm(r.distanceMeters)} km',
      FlexMetricType.pace => '${StridioFormat.pace(r.avgPaceSecondsPerKm)} /km',
      FlexMetricType.time => _formatVerboseTime(r.movingSeconds),
      FlexMetricType.elevGain => '${r.elevationGainMeters} m',
      FlexMetricType.maxElev => '${r.maxElevationMeters} m',
      FlexMetricType.steps => StridioFormat.steps(r.steps),
      FlexMetricType.calories => '${r.caloriesBurned} kcal',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final run = widget.run;
    final accentColor = _paletteColors[_colorIndex];
    final activeMetrics =
        _metricConfigs.where((c) => c.enabled).map((c) => c.type).toList();
    if (activeMetrics.isEmpty) {
      activeMetrics.addAll([
        FlexMetricType.distance,
        FlexMetricType.pace,
        FlexMetricType.time,
      ]);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: _isVideo ? 'Video Flex' : 'Photo Flex',
              onBack: () => Navigator.of(context).pop(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_isVideo) ...[
                    AppIconButton(
                      icon: LucideIcons.crop,
                      semanticLabel: 'Crop photo',
                      size: 34,
                      iconSize: 16,
                      onPressed: _cropPhoto,
                    ),
                    const SizedBox(width: 6),
                  ] else ...[
                    AppIconButton(
                      icon: _muted ? LucideIcons.volumeX : LucideIcons.volume2,
                      semanticLabel: _muted ? 'Unmute video' : 'Mute video',
                      size: 34,
                      iconSize: 16,
                      onPressed: () {
                        final nextMuted = !_muted;
                        setState(() => _muted = nextMuted);
                        unawaited(
                          _videoPreviewChannel
                              ?.invokeMethod<void>('setMuted', {
                                'muted': nextMuted,
                              })
                              .catchError((_) {}),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                  AppIconButton(
                    icon: LucideIcons.slidersHorizontal,
                    semanticLabel: 'Layouts & icon style',
                    size: 34,
                    iconSize: 16,
                    onPressed: _openCustomizeSheet,
                  ),
                  const SizedBox(width: 6),
                  AppIconButton(
                    icon: LucideIcons.image,
                    semanticLabel: 'Change photo or video',
                    size: 34,
                    iconSize: 16,
                    onPressed: _changeMedia,
                  ),
                ],
              ),
            ),

            // 8-color swatch bar + pinch/drag reset hint
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(_paletteColors.length, (i) {
                          final c = _paletteColors[i];
                          final selected = i == _colorIndex;
                          return GestureDetector(
                            onTap: () => setState(() => _colorIndex = i),
                            child: Container(
                              width: 24,
                              height: 24,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.25),
                                  width: selected ? 2.4 : 1,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  if (_overlayOffset != Offset.zero || _overlayScale != 1.0)
                    GestureDetector(
                      onTap: () => setState(() {
                        _overlayOffset = Offset.zero;
                        _overlayScale = 1.0;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Reset',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: AspectRatio(
                    aspectRatio: _canvasAspect,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_isVideo)
                            (!kIsWeb && Platform.isAndroid
                                ? AndroidView(
                                    key: ValueKey('vid_$_videoViewKey'),
                                    viewType: 'com.trivon.evolio/video_preview',
                                    creationParams: {
                                      'videoPath': _mediaFile.path,
                                      'muted': _muted,
                                    },
                                    creationParamsCodec:
                                        const StandardMessageCodec(),
                                    onPlatformViewCreated: (id) {
                                      _videoPreviewChannel = MethodChannel(
                                        'com.trivon.evolio/video_preview_$id',
                                      );
                                    },
                                    gestureRecognizers: const <Factory<
                                        OneSequenceGestureRecognizer>>{},
                                  )
                                : Container(
                                    color: const Color(0xFF141413),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      LucideIcons.film,
                                      color: Colors.white54,
                                      size: 42,
                                    ),
                                  ))
                          else
                            Image.file(
                              _mediaFile,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                            ),

                          // Interactive Transparent Flex Overlay (captured independently for zero-blur photo & video export!)
                          RepaintBoundary(
                            key: _overlayKey,
                            child: LayoutBuilder(
                              builder: (context, box) {
                                final w = box.maxWidth;
                                final h = box.maxHeight;
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onScaleStart: (d) {
                                    _gestureStartOffset = _overlayOffset;
                                    _gestureStartScale = _overlayScale;
                                    _gestureStartFocal = d.localFocalPoint;
                                  },
                                  onScaleUpdate: (d) {
                                    final nextScale =
                                        (_gestureStartScale * d.scale)
                                            .clamp(0.45, 2.35);
                                    final delta =
                                        d.localFocalPoint - _gestureStartFocal;
                                    final nextOffset = Offset(
                                      (_gestureStartOffset.dx + delta.dx)
                                          .clamp(-w * 0.42, w * 0.42),
                                      (_gestureStartOffset.dy + delta.dy)
                                          .clamp(-h * 0.42, h * 0.42),
                                    );
                                    setState(() {
                                      _overlayScale = nextScale;
                                      _overlayOffset = nextOffset;
                                    });
                                  },
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      IgnorePointer(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Colors.black
                                                    .withValues(alpha: 0.45),
                                                Colors.transparent,
                                                Colors.transparent,
                                                Colors.black
                                                    .withValues(alpha: 0.50),
                                              ],
                                              stops: const [
                                                0.0,
                                                0.30,
                                                0.70,
                                                1.0
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Center(
                                        child: Transform.translate(
                                          offset: _overlayOffset,
                                          child: Transform.scale(
                                            scale: _overlayScale,
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: w * 0.06,
                                                vertical: h * 0.05,
                                              ),
                                              child: _FlexOverlayContent(
                                                width: w,
                                                height: h,
                                                run: run,
                                                accentColor: accentColor,
                                                graphicStyle: _graphicStyle,
                                                layoutStyle: _layoutStyle,
                                                metrics: activeMetrics,
                                                valueBuilder: _metricValue,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),

                          if (_busy && _busyLabel != null)
                            Container(
                              color: Colors.black.withValues(alpha: 0.58),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(
                                    color: colors.accent,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _busyLabel!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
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

            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Pinch to resize · Drag to move anywhere',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: _ShareActionPill(
                      icon: LucideIcons.download,
                      label: _isVideo ? 'Save Video' : 'Save HD',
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

class _FlexOverlayContent extends StatelessWidget {
  const _FlexOverlayContent({
    required this.width,
    required this.height,
    required this.run,
    required this.accentColor,
    required this.graphicStyle,
    required this.layoutStyle,
    required this.metrics,
    required this.valueBuilder,
  });

  final double width;
  final double height;
  final RunModel run;
  final Color accentColor;
  final FlexGraphicStyle graphicStyle;
  final FlexLayoutStyle layoutStyle;
  final List<FlexMetricType> metrics;
  final String Function(FlexMetricType) valueBuilder;

  Widget _buildGraphic(BuildContext context) {
    final graphicH = (height * 0.22).clamp(64.0, 140.0).toDouble();
    final isWalk = run.activityType == EvoPaceActivityType.walk;

    return switch (graphicStyle) {
      FlexGraphicStyle.route => run.routePoints.length >= 2
          ? SizedBox(
              width: double.infinity,
              height: graphicH,
              child: CustomPaint(
                painter: _PureRouteTracePainter(
                  points: run.routePoints,
                  color: accentColor,
                ),
              ),
            )
          : isWalk
              ? WalkingShoeIcon(size: 46, color: accentColor)
              : RunningShoeIcon(size: 46, color: accentColor),
      FlexGraphicStyle.shoe => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            shape: BoxShape.circle,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: isWalk
              ? WalkingShoeIcon(size: 38, color: accentColor)
              : RunningShoeIcon(size: 38, color: accentColor),
        ),
      FlexGraphicStyle.achievement => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            shape: BoxShape.circle,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: Icon(
            LucideIcons.trophy,
            size: 34,
            color: accentColor,
          ),
        ),
      FlexGraphicStyle.clean => const SizedBox.shrink(),
    };
  }

  Widget _buildMetrics() {
    final heroFont = (width * 0.115).clamp(24.0, 38.0).toDouble();
    final subFont = (width * 0.064).clamp(15.0, 22.0).toDouble();
    final gridFont = (width * 0.062).clamp(14.0, 21.0).toDouble();

    if (layoutStyle == FlexLayoutStyle.stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(metrics.length, (i) {
          final m = metrics[i];
          return Padding(
            padding: EdgeInsets.only(bottom: i == metrics.length - 1 ? 0 : 8),
            child: _HeroStatBlock(
              label: m.label.toUpperCase(),
              value: valueBuilder(m),
              fontSize: i == 0 ? heroFont : subFont,
            ),
          );
        }),
      );
    }

    if (layoutStyle == FlexLayoutStyle.grid) {
      final firstRow = metrics.take(3).toList();
      final secondRow = metrics.skip(3).toList();
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: firstRow
                .map(
                  (m) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _HeroStatBlock(
                        label: m.label.toUpperCase(),
                        value: valueBuilder(m),
                        fontSize: gridFont,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          if (secondRow.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: secondRow
                  .map(
                    (m) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _HeroStatBlock(
                          label: m.label.toUpperCase(),
                          value: valueBuilder(m),
                          fontSize: (gridFont * 0.88).clamp(13.0, 19.0),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      );
    }

    // FlexLayoutStyle.split: Hero first metric + multi-column rest
    final hero = metrics.first;
    final rest = metrics.skip(1).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HeroStatBlock(
          label: hero.label.toUpperCase(),
          value: valueBuilder(hero),
          fontSize: heroFont,
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: rest
                .map(
                  (m) => _HeroStatBlock(
                    label: m.label.toUpperCase(),
                    value: valueBuilder(m),
                    fontSize: subFont * 0.88,
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final graphic = _buildGraphic(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMetrics(),
        if (graphicStyle != FlexGraphicStyle.clean) ...[
          const SizedBox(height: 14),
          graphic,
        ],
        const SizedBox(height: 14),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartAthleticsLockup(
              iconSize: (width * 0.082).clamp(22.0, 30.0).toDouble(),
              fontSize: (width * 0.062).clamp(17.0, 23.0).toDouble(),
              iconColor: accentColor,
              textColor: Colors.white,
            ),
            const SizedBox(height: 2),
            Text(
              AppConstants.brandWordmark,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: (width * 0.036).clamp(11.0, 14.0).toDouble(),
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CustomizeFlexSheet extends StatefulWidget {
  const _CustomizeFlexSheet({
    required this.graphicStyle,
    required this.layoutStyle,
    required this.metricConfigs,
    required this.isWalk,
    required this.onChanged,
  });

  final FlexGraphicStyle graphicStyle;
  final FlexLayoutStyle layoutStyle;
  final List<_MetricItemConfig> metricConfigs;
  final bool isWalk;
  final void Function(
    FlexGraphicStyle graphic,
    FlexLayoutStyle layout,
    List<_MetricItemConfig> configs,
  ) onChanged;

  @override
  State<_CustomizeFlexSheet> createState() => _CustomizeFlexSheetState();
}

class _CustomizeFlexSheetState extends State<_CustomizeFlexSheet> {
  late FlexGraphicStyle _graphic;
  late FlexLayoutStyle _layout;
  late List<_MetricItemConfig> _configs;

  @override
  void initState() {
    super.initState();
    _graphic = widget.graphicStyle;
    _layout = widget.layoutStyle;
    _configs = List.of(widget.metricConfigs);
  }

  void _emit() => widget.onChanged(_graphic, _layout, _configs);

  void _moveMetric(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _configs.length) return;
    setState(() {
      final item = _configs.removeAt(index);
      _configs.insert(target, item);
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'Flex Style & Order',
      maxHeightFactor: 0.80,
      stickyFooter: PrimaryButton(
        label: 'Done',
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ICON / GRAPHIC STYLE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: FlexGraphicStyle.values.map((style) {
              final selected = _graphic == style;
              return GestureDetector(
                onTap: () {
                  setState(() => _graphic = style);
                  _emit();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? colors.accent : colors.elevatedSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? colors.accent : colors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (style == FlexGraphicStyle.shoe)
                        (widget.isWalk
                            ? WalkingShoeIcon(
                                size: 16,
                                color: selected
                                    ? colors.accentText
                                    : colors.primaryText,
                              )
                            : RunningShoeIcon(
                                size: 16,
                                color: selected
                                    ? colors.accentText
                                    : colors.primaryText,
                              ))
                      else
                        Icon(
                          switch (style) {
                            FlexGraphicStyle.route => LucideIcons.route,
                            FlexGraphicStyle.achievement => LucideIcons.trophy,
                            FlexGraphicStyle.clean => LucideIcons.type,
                            FlexGraphicStyle.shoe => LucideIcons.footprints,
                          },
                          size: 15,
                          color: selected
                              ? colors.accentText
                              : colors.primaryText,
                        ),
                      const SizedBox(width: 6),
                      Text(
                        style.label,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: selected
                                  ? colors.accentText
                                  : colors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'ARRANGEMENT',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Row(
            children: FlexLayoutStyle.values.map((l) {
              final selected = _layout == l;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _layout = l);
                      _emit();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color:
                            selected ? colors.accent : colors.elevatedSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? colors.accent : colors.border,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        l.label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? colors.accentText
                                  : colors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'METRICS & SEQUENCE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          ...List.generate(_configs.length, (i) {
            final item = _configs[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: item.enabled,
                    activeColor: colors.accent,
                    checkColor: colors.accentText,
                    onChanged: (v) {
                      final enabledCount =
                          _configs.where((c) => c.enabled).length;
                      if (v == false && enabledCount <= 1) return;
                      setState(() {
                        _configs[i] = item.copyWith(enabled: v ?? true);
                      });
                      _emit();
                    },
                  ),
                  Expanded(
                    child: Text(
                      item.type.label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.chevronUp, size: 17),
                    onPressed: i > 0 ? () => _moveMetric(i, -1) : null,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.chevronDown, size: 17),
                    onPressed:
                        i < _configs.length - 1 ? () => _moveMetric(i, 1) : null,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            );
          }),
        ],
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
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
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
              letterSpacing: -0.5,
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

    const pad = 10.0;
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

    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, shadow);
    canvas.drawPath(path, stroke);

    if (startPt != null) {
      canvas.drawCircle(
          startPt, 5.2, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawCircle(startPt, 3.4, Paint()..color = Colors.white);
    }
    if (endPt != null) {
      canvas.drawCircle(
          endPt, 6.0, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawCircle(endPt, 4.0, Paint()..color = color);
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
