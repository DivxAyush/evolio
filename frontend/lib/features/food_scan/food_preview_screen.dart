import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/food_scan_provider.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';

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

  static const _statusMessages = [
    'Identifying food items.',
    'Estimating portion sizes.',
    'Preparing nutritional information.',
  ];

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    _statusIdx = 0;
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      setState(() => _statusIdx = (_statusIdx + 1) % _statusMessages.length);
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
              label: 'Return to Food Scan',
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
              title: isAnalyzing ? 'Analyzing Food' : 'Preview Photo',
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
                                  return Stack(
                                    children: [
                                      Container(
                                        color:
                                            Colors.black.withValues(alpha: 0.32),
                                      ),
                                      Align(
                                        alignment: Alignment(
                                          0,
                                          -0.85 + (_scanController.value * 1.7),
                                        ),
                                        child: Container(
                                          height: 3,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.accent,
                                            borderRadius:
                                                BorderRadius.circular(999),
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
                    const SizedBox(height: 16),
                    if (isAnalyzing) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primaryText,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _statusMessages[_statusIdx],
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Icon(
                            LucideIcons.info,
                            size: 15,
                            color: colors.secondaryText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Food photographs are sent to Groq AI for nutritional estimation.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Analyze Food',
                        icon: LucideIcons.scanLine,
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
