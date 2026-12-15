import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/image_utils.dart';
import '../models/food_analysis_model.dart';
import 'core_providers.dart';

enum FoodScanStage { idle, preview, analyzing, result, error }

class FoodScanState {
  const FoodScanState({
    this.stage = FoodScanStage.idle,
    this.capturedFile,
    this.result,
    this.errorMessage,
  });

  final FoodScanStage stage;
  final File? capturedFile;
  final FoodAnalysisResult? result;
  final String? errorMessage;

  FoodScanState copyWith({
    FoodScanStage? stage,
    File? capturedFile,
    bool clearFile = false,
    FoodAnalysisResult? result,
    bool clearResult = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return FoodScanState(
      stage: stage ?? this.stage,
      capturedFile: clearFile ? null : (capturedFile ?? this.capturedFile),
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class FoodScanNotifier extends Notifier<FoodScanState> {
  CancelToken? _cancelToken;

  @override
  FoodScanState build() => const FoodScanState();

  void setCapturedImage(File file) {
    state = FoodScanState(
      stage: FoodScanStage.preview,
      capturedFile: file,
    );
  }

  Future<void> analyzeCapturedImage() async {
    final file = state.capturedFile;
    if (file == null || state.stage == FoodScanStage.analyzing) return;

    _cancelToken?.cancel();
    _cancelToken = CancelToken();

    state = state.copyWith(
      stage: FoodScanStage.analyzing,
      clearError: true,
    );

    try {
      final compressed = await ImageUtils.validateAndCompressImage(file);
      final data = await ref.read(dioClientProvider).uploadImage(
        '/food/analyze',
        file: compressed,
        cancelToken: _cancelToken,
        receiveTimeout: const Duration(seconds: 45),
      );
      final result = FoodAnalysisResult.fromJson(data);
      state = state.copyWith(
        stage: FoodScanStage.result,
        capturedFile: compressed,
        result: result,
        clearError: true,
      );
    } catch (e) {
      if (e is AppException && e.code == 'CANCELLED') {
        state = state.copyWith(stage: FoodScanStage.preview);
        return;
      }
      state = state.copyWith(
        stage: FoodScanStage.error,
        errorMessage: e is AppException
            ? e.message
            : 'Unable to analyze food photograph.',
      );
    }
  }

  void cancelAnalysis() {
    _cancelToken?.cancel();
    state = state.copyWith(stage: FoodScanStage.preview, clearError: true);
  }

  void updateItem(int index, FoodAnalysisItem updatedItem) {
    final currentResult = state.result;
    if (currentResult == null) return;
    final items = [...currentResult.foodItems];
    if (index < 0 || index >= items.length) return;
    items[index] = updatedItem;
    state = state.copyWith(result: currentResult.copyWithItems(items));
  }

  void removeItem(int index) {
    final currentResult = state.result;
    if (currentResult == null) return;
    final items = [...currentResult.foodItems];
    if (index < 0 || index >= items.length || items.length <= 1) return;
    items.removeAt(index);
    state = state.copyWith(result: currentResult.copyWithItems(items));
  }

  void reset() {
    _cancelToken?.cancel();
    state = const FoodScanState();
  }
}

final foodScanProvider =
    NotifierProvider<FoodScanNotifier, FoodScanState>(FoodScanNotifier.new);
