import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/app_text_fields.dart';
import '../shared/widgets/evo_brand_marks.dart';
import 'evobite_provider.dart';

class FoodPreviewScreen extends ConsumerStatefulWidget {
  const FoodPreviewScreen({super.key});

  @override
  ConsumerState<FoodPreviewScreen> createState() => _FoodPreviewScreenState();
}

class _FoodPreviewScreenState extends ConsumerState<FoodPreviewScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scanController;
  Timer? _statusTimer;
  int _statusIdx = 0;

  static const _aiSteps = [
    (
      title: 'EvoBite AI detecting food items',
      subtitle: 'Scanning plate & ingredients',
    ),
    (
      title: 'Estimating weights & portions',
      subtitle: 'Mapping serving sizes in grams',
    ),
    (
      title: 'Computing calories & macros',
      subtitle: 'Protein, carbs & fat breakdown',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    setState(() => _statusIdx = 0);
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      setState(() {
        if (_statusIdx < _aiSteps.length - 1) {
          _statusIdx++;
        }
      });
    });

    await ref.read(foodScanProvider.notifier).analyzeCapturedImage();
    _statusTimer?.cancel();

    if (!mounted) return;
    final scanState = ref.read(foodScanProvider);
    if (scanState.stage == FoodScanStage.result) {
      context.pushReplacement('/scan/result');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final scanState = ref.watch(foodScanProvider);
    final file = scanState.capturedFile;
    final isAnalyzing = scanState.stage == FoodScanStage.analyzing;

    if (file == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: PrimaryButton(
              label: 'Return to EvoBite AI',
              expand: false,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              onPressed: () => context.pop(),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: isAnalyzing ? 'EvoBite AI Analysis' : 'Preview Photo',
              onBack: () {
                if (isAnalyzing) {
                  ref.read(foodScanProvider.notifier).cancelAnalysis();
                } else {
                  context.pop();
                }
              },
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(file, fit: BoxFit.cover),
                            if (isAnalyzing)
                              AnimatedBuilder(
                                animation: _scanController,
                                builder: (context, _) {
                                  final t = _scanController.value;
                                  return Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Container(
                                        color: Colors.black.withValues(alpha: 0.42),
                                      ),
                                      // AI grid overlay
                                      const IgnorePointer(
                                        child: CustomPaint(
                                          painter: _AiGridOverlayPainter(),
                                        ),
                                      ),
                                      // Glowing AI scan beam
                                      Align(
                                        alignment: Alignment(0, -0.88 + (t * 1.76)),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              height: 36,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: [
                                                    EvolioColors.limeGreen
                                                        .withValues(alpha: 0.0),
                                                    EvolioColors.limeGreen
                                                        .withValues(alpha: 0.28),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            Container(
                                              height: 3,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              decoration: BoxDecoration(
                                                color: EvolioColors.limeGreen,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: EvolioColors.limeGreen
                                                        .withValues(alpha: 0.8),
                                                    blurRadius: 14,
                                                    spreadRadius: 2,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Floating AI Vision badge
                                      Positioned(
                                        top: 14,
                                        left: 14,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: EvolioColors.matteBlack
                                                .withValues(alpha: 0.85),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: EvolioColors.limeGreen
                                                  .withValues(alpha: 0.7),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const EvoBiteLogo(
                                                size: 15,
                                                color: EvolioColors.limeGreen,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'EVOBITE AI SCANNING',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color:
                                                          EvolioColors.offWhite,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.6,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isAnalyzing) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: colors.border),
                        ),
                        child: Column(
                          children: List.generate(_aiSteps.length, (i) {
                            final step = _aiSteps[i];
                            final isDone = i < _statusIdx;
                            final isCurrent = i == _statusIdx;
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: i == _aiSteps.length - 1 ? 0 : 10,
                              ),
                              child: Row(
                                children: [
                                  if (isDone)
                                    Icon(
                                      LucideIcons.circleCheck,
                                      size: 18,
                                      color: colors.success,
                                    )
                                  else if (isCurrent)
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: colors.isDark
                                            ? colors.accent
                                            : colors.primaryText,
                                      ),
                                    )
                                  else
                                    Icon(
                                      LucideIcons.circle,
                                      size: 18,
                                      color: colors.mutedText,
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          step.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: isCurrent
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                color: isCurrent || isDone
                                                    ? colors.primaryText
                                                    : colors.mutedText,
                                              ),
                                        ),
                                        if (isCurrent)
                                          Text(
                                            step.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SecondaryButton(
                        label: 'Cancel',
                        onPressed: () {
                          _statusTimer?.cancel();
                          ref.read(foodScanProvider.notifier).cancelAnalysis();
                        },
                      ),
                    ] else ...[
                      if (scanState.stage == FoodScanStage.error &&
                          scanState.errorMessage != null) ...[
                        FieldError(message: scanState.errorMessage!),
                        if (scanState.errorMessage!.contains('10x') ||
                            scanState.errorMessage!
                                .toLowerCase()
                                .contains('limit')) ...[
                          const SizedBox(height: 8),
                          SecondaryButton(
                            label: 'Get Evo Pass · 20 Scans/Day (10×)',
                            customIcon: EvoPassLogo(
                              size: 18,
                              color: colors.primaryText,
                            ),
                            onPressed: () => context.push('/premium'),
                          ),
                        ] else ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                                color: colors.success,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Daily scan count was not used — capture a clear food photo to try again.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: colors.secondaryText),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          EvoBiteLogo(
                            size: 16,
                            color: colors.secondaryText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Analyzed by EvoBite AI for calorie & macro estimation.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: 'Analyze with EvoBite AI',
                        customIcon: EvoBiteLogo(
                          size: 18,
                          color: colors.accentText,
                        ),
                        onPressed: _analyze,
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: 'Retake',
                        onPressed: () => context.pop(),
                      ),
                    ],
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

class _AiGridOverlayPainter extends CustomPainter {
  const _AiGridOverlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = EvolioColors.limeGreen.withValues(alpha: 0.12)
      ..strokeWidth = 1;

    const cols = 4;
    const rows = 5;
    for (var i = 1; i < cols; i++) {
      final x = size.width * (i / cols);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var i = 1; i < rows; i++) {
      final y = size.height * (i / rows);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final cornerPaint = Paint()
      ..color = EvolioColors.limeGreen.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    const inset = 18.0;
    const len = 22.0;
    final right = size.width - inset;
    final bottom = size.height - inset;

    canvas.drawPath(
      Path()
        ..moveTo(inset, inset + len)
        ..lineTo(inset, inset)
        ..lineTo(inset + len, inset),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(right - len, inset)
        ..lineTo(right, inset)
        ..lineTo(right, inset + len),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(inset, bottom - len)
        ..lineTo(inset, bottom)
        ..lineTo(inset + len, bottom),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(right - len, bottom)
        ..lineTo(right, bottom)
        ..lineTo(right, bottom - len),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
