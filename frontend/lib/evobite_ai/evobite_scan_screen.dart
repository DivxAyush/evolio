import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/services/native_platform_service.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/evo_brand_marks.dart';
import '../shared/widgets/evolio_toast.dart';
import 'evobite_limit_paywall.dart';
import 'evobite_provider.dart';

class FoodScanScreen extends ConsumerStatefulWidget {
  const FoodScanScreen({super.key});

  @override
  ConsumerState<FoodScanScreen> createState() => _FoodScanScreenState();
}

class _FoodScanScreenState extends ConsumerState<FoodScanScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _cameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;
  bool _initializing = false;
  bool _cameraBootRequested = false;
  bool _permissionDenied = false;
  bool _capturing = false;
  String? _error;

  final ImagePicker _picker = ImagePicker();

  bool _canUseScanner() {
    final isPro = ref.read(userProvider)?.isProActive ?? false;
    final q = ref.read(aiQuotaProvider).valueOrNull;
    return isPro || (q != null && q.remainingToday > 0);
  }

  void _ensureCameraStarted() {
    if (!mounted ||
        _initializing ||
        _cameraBootRequested ||
        (_controller != null && _controller!.value.isInitialized)) {
      return;
    }
    if (!_canUseScanner()) return;
    _cameraBootRequested = true;
    unawaited(_initCamera().whenComplete(() {
      _cameraBootRequested = false;
    }));
  }

  void _releaseCamera() {
    final controller = _controller;
    if (controller == null) return;
    _controller = null;
    unawaited(controller.dispose());
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() => ref.read(aiQuotaProvider.notifier).silentRefresh());
    if (_canUseScanner()) {
      _ensureCameraStarted();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (controller != null && controller.value.isInitialized) {
        if (mounted) {
          setState(() => _controller = null);
        } else {
          _controller = null;
        }
        controller.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!mounted) return;
      final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
      if (isCurrentRoute && _controller == null && !_initializing && _canUseScanner()) {
        _ensureCameraStarted();
      }
    }
  }

  Future<void> _initCamera() async {
    final wasDenied = _permissionDenied;
    setState(() {
      _initializing = true;
      _permissionDenied = false;
      _error = null;
    });

    final cameraGranted = await NativePlatformService.checkCameraPermission();
    if (!cameraGranted && wasDenied) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _permissionDenied = true;
        _error =
            'Camera permission is required to scan meals directly. You can still upload a photograph from your gallery.';
      });
      await NativePlatformService.openAppSettings();
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _initializing = false;
          _error = 'No camera available on this device.';
        });
        return;
      }

      if (_cameraIndex >= _cameras.length) _cameraIndex = 0;
      await _controller?.dispose();

      final nextController = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      await nextController.initialize();
      await nextController.setFlashMode(_flashMode);

      if (!mounted) {
        await nextController.dispose();
        return;
      }
      setState(() {
        _controller = nextController;
        _initializing = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('access') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _initializing = false;
        _permissionDenied = denied;
        _error = denied
            ? 'Camera permission is required to scan meals directly. You can still upload a photograph from your gallery.'
            : (e.description ?? 'Unable to open camera.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Unable to initialize camera.';
      });
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final nextMode =
        _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await controller.setFlashMode(nextMode);
      if (mounted) setState(() => _flashMode = nextMode);
    } catch (_) {}
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _initCamera();
  }

  Future<void> _capturePhoto() async {
    if (!_canUseScanner()) return;
    final controller = _controller;
    if (_capturing || controller == null || !controller.value.isInitialized) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final xFile = await controller.takePicture();
      if (!mounted) return;
      ref.read(foodScanProvider.notifier).setCapturedImage(File(xFile.path));
      context.push('/scan/preview');
    } catch (_) {
      if (!mounted) return;
      EvolioToast.error(context, 'Failed to capture photo. Try again.');
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (!_canUseScanner()) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      ref.read(foodScanProvider.notifier).setCapturedImage(File(picked.path));
      context.push('/scan/preview');
    } catch (_) {
      if (!mounted) return;
      EvolioToast.error(context, 'Unable to select photo from gallery.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isProActive = ref.watch(userProvider)?.isProActive ?? false;
    final quotaAsync = ref.watch(aiQuotaProvider);

    if (quotaAsync.isLoading && !quotaAsync.hasValue) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppHeader(
                title: 'EvoBite AI',
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: EvolioColors.limeGreen,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Checking today\'s scan quota...',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.secondaryText,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final quota =
        quotaAsync.valueOrNull ?? AiQuotaStatus.fallback(isProActive);

    if (!isProActive && quota.remainingToday <= 0) {
      if (_controller != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _releaseCamera());
      }
      return EvoBiteLimitPaywall(
        usedScans: quota.usedToday,
        freeDailyLimit: quota.freeDailyLimit,
        proDailyLimit: quota.proDailyLimit,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        },
        onUnlock: () => context.push('/premium'),
      );
    }

    if (_controller == null &&
        !_initializing &&
        !_cameraBootRequested &&
        _error == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _ensureCameraStarted());
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'EvoBite AI',
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              },
              trailing: AppIconButton(
                icon: _flashMode == FlashMode.off
                    ? LucideIcons.zapOff
                    : LucideIcons.zap,
                semanticLabel: 'Toggle flash',
                size: 38,
                iconSize: 18,
                onPressed: _toggleFlash,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(color: EvolioColors.matteBlack),
                            if (_controller != null &&
                                _controller!.value.isInitialized)
                              CameraPreview(_controller!)
                            else if (_initializing)
                              const Center(
                                child: CircularProgressIndicator(
                                  color: EvolioColors.limeGreen,
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _permissionDenied
                                          ? LucideIcons.cameraOff
                                          : LucideIcons.circleAlert,
                                      size: 36,
                                      color: EvolioColors.offWhite,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _error ?? 'Camera unavailable.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: EvolioColors.offWhite,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    PrimaryButton(
                                      label: 'Choose from Gallery',
                                      onPressed: _pickFromGallery,
                                    ),
                                    const SizedBox(height: 10),
                                    SecondaryButton(
                                      label: _permissionDenied
                                          ? 'Allow Camera'
                                          : 'Retry Camera',
                                      onPressed: _initCamera,
                                    ),
                                  ],
                                ),
                              ),
                            // Four white scanning corner brackets
                            const IgnorePointer(
                              child: CustomPaint(
                                painter: _CornerBracketsPainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        children: [
                          EvoBiteLogo(
                            size: 16,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              isProActive
                                  ? 'PRO · ${quota.remainingToday}/${quota.dailyLimit} scans left today (10×)'
                                  : 'Free · ${quota.remainingToday}/${quota.dailyLimit} scans left today',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (!isProActive)
                            GestureDetector(
                              onTap: () => context.push('/premium'),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Get 10× (20/day)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.accentText,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        AppIconButton(
                          icon: LucideIcons.image,
                          semanticLabel: 'Upload from gallery',
                          size: 48,
                          iconSize: 20,
                          onPressed: _pickFromGallery,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PrimaryButton(
                            label: 'Capture Food',
                            icon: LucideIcons.camera,
                            backgroundColor: colors.isDark
                                ? colors.accent
                                : EvolioColors.matteBlack,
                            foregroundColor: colors.isDark
                                ? EvolioColors.matteBlack
                                : EvolioColors.offWhite,
                            isLoading: _capturing,
                            onPressed: (_controller != null &&
                                    _controller!.value.isInitialized)
                                ? _capturePhoto
                                : _pickFromGallery,
                          ),
                        ),
                        const SizedBox(width: 12),
                        AppIconButton(
                          icon: LucideIcons.refreshCw,
                          semanticLabel: 'Switch camera',
                          size: 48,
                          iconSize: 20,
                          onPressed: _cameras.length > 1 ? _switchCamera : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    const inset = 28.0;
    const len = 28.0;

    final left = inset;
    final right = size.width - inset;
    final top = inset;
    final bottom = size.height - inset;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + len)
        ..lineTo(left, top)
        ..lineTo(left + len, top),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(right - len, top)
        ..lineTo(right, top)
        ..lineTo(right, top + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(left, bottom - len)
        ..lineTo(left, bottom)
        ..lineTo(left + len, bottom),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(right - len, bottom)
        ..lineTo(right, bottom)
        ..lineTo(right, bottom - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
