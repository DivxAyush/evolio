import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/validators/form_validators.dart';
import '../../shared/models/food_analysis_model.dart';
import '../../shared/models/task_model.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/providers/food_scan_provider.dart';
import '../../shared/providers/nutrition_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/nutrition_widgets.dart';
import '../tasks/task_form_sheet.dart';

class FoodResultScreen extends ConsumerStatefulWidget {
  const FoodResultScreen({super.key});

  @override
  ConsumerState<FoodResultScreen> createState() => _FoodResultScreenState();
}

class _FoodResultScreenState extends ConsumerState<FoodResultScreen> {
  bool _loggingToNutrition = false;

  Future<void> _editItemQuantity(
    BuildContext context,
    int index,
    FoodAnalysisItem item,
  ) async {
    final updated = await AppBottomSheet.show<FoodAnalysisItem>(
      context: context,
      builder: (_) => _EditQuantitySheet(item: item),
    );
    if (updated != null) {
      ref.read(foodScanProvider.notifier).updateItem(index, updated);
    }
  }

  Future<void> _logToTodayNutrition(
    BuildContext context,
    FoodScanState scanState,
  ) async {
    final result = scanState.result;
    if (result == null || _loggingToNutrition) return;
    setState(() => _loggingToNutrition = true);

    try {
      String? uploadedMediaId;
      if (scanState.capturedFile != null) {
        final uploadRes = await ref.read(dioClientProvider).uploadImage(
          '/media/upload',
          file: scanState.capturedFile!,
          fields: {'purpose': 'FOOD_SCAN'},
        );
        final mediaJson = uploadRes['media'] as Map<String, dynamic>;
        uploadedMediaId = mediaJson['id'] as String?;
      }

      final notes = result.foodItems
          .map((i) =>
              '${i.quantity == i.quantity.roundToDouble() ? i.quantity.toInt() : i.quantity} ${i.unit} ${i.name}')
          .join(', ');

      await ref.read(nutritionControllerProvider).addFoodLog(
            name: result.mealName,
            calories: result.totals.calories,
            proteinGrams: result.totals.proteinGrams,
            carbsGrams: result.totals.carbsGrams,
            fatGrams: result.totals.fatGrams,
            notes: notes,
            mediaId: uploadedMediaId,
            source: 'AI_GROQ',
          );

      if (!mounted) return;
      ref.read(foodScanProvider.notifier).reset();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to today\'s nutrition intake.')),
      );
      context.go('/nutrition');
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to log nutrition intake.')),
      );
    } finally {
      if (mounted) setState(() => _loggingToNutrition = false);
    }
  }

  Future<void> _openCreateTaskSheet(
    BuildContext context,
    FoodScanState scanState,
  ) async {
    final result = scanState.result;
    if (result == null) return;

    final summaryDesc = result.foodItems
        .map((i) =>
            '${i.quantity == i.quantity.roundToDouble() ? i.quantity.toInt() : i.quantity} ${i.unit} ${i.name}')
        .join(', ');

    final prefill = TaskFormPrefill(
      localImageFile: scanState.capturedFile,
      name: result.mealName,
      tag: 'AI Scanned',
      description: summaryDesc,
      category: TaskCategory.food,
      nutrition: TaskNutrition(
        calories: result.totals.calories.toDouble(),
        proteinGrams: result.totals.proteinGrams,
        carbsGrams: result.totals.carbsGrams,
        fatGrams: result.totals.fatGrams,
        isEstimated: true,
        source: 'AI_GROQ',
      ),
    );

    final created = await TaskFormSheet.show(
      context,
      prefill: prefill,
    );

    if (created != null && context.mounted) {
      ref.read(foodScanProvider.notifier).reset();
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final scanState = ref.watch(foodScanProvider);
    final result = scanState.result;
    final file = scanState.capturedFile;

    if (result == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: PrimaryButton(
              label: 'Scan Food',
              onPressed: () => context.go('/scan'),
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
              title: 'Food Analysis',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                children: [
                  if (file != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.file(
                        file,
                        height: 178,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    result.mealName,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Estimated nutrition',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  NutritionCard(
                    calories: result.totals.calories,
                    label: 'Total energy',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NutritionRing(
                          label: 'Protein',
                          valueText: '${result.totals.proteinGrams}g',
                          icon: LucideIcons.circleCheck,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: NutritionRing(
                          label: 'Carbs',
                          valueText: '${result.totals.carbsGrams}g',
                          icon: LucideIcons.utensils,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: NutritionRing(
                          label: 'Fat',
                          valueText: '${result.totals.fatGrams}g',
                          icon: LucideIcons.flame,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Detected items',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ...List.generate(result.foodItems.length, (index) {
                    final item = result.foodItems[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FoodItemCard(
                        item: item,
                        onEditQuantity: () =>
                            _editItemQuantity(context, index, item),
                        onRemove: result.foodItems.length > 1
                            ? () => ref
                                .read(foodScanProvider.notifier)
                                .removeItem(index)
                            : null,
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  Text(
                    'Nutrition values are estimates. Actual values depend on portion size, ingredients and cooking methods.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.secondaryText,
                        ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: "Log to Today's Nutrition",
                    icon: LucideIcons.flame,
                    isLoading: _loggingToNutrition,
                    onPressed: () => _logToTodayNutrition(context, scanState),
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label: 'Create Daily Food Task',
                    icon: LucideIcons.plus,
                    onPressed: _loggingToNutrition
                        ? null
                        : () => _openCreateTaskSheet(context, scanState),
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label: 'Scan Another Food',
                    onPressed: _loggingToNutrition
                        ? null
                        : () {
                            ref.read(foodScanProvider.notifier).reset();
                            context.go('/scan');
                          },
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

class _EditQuantitySheet extends StatefulWidget {
  const _EditQuantitySheet({required this.item});

  final FoodAnalysisItem item;

  @override
  State<_EditQuantitySheet> createState() => _EditQuantitySheetState();
}

class _EditQuantitySheetState extends State<_EditQuantitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyController;
  late final TextEditingController _weightController;
  late String _unit;

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(
      text: widget.item.quantity.toString(),
    );
    _weightController = TextEditingController(
      text: widget.item.weightGrams.round().toString(),
    );
    _unit = AppConstants.supportedFoodUnits.contains(widget.item.unit)
        ? widget.item.unit
        : 'serving';
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _onQuantityChanged(String val) {
    final newQty = double.tryParse(val.trim());
    if (newQty != null && newQty > 0 && widget.item.quantity > 0) {
      final proportionalWeight =
          (widget.item.weightGrams * (newQty / widget.item.quantity)).round();
      _weightController.text =
          proportionalWeight.clamp(1, 5000).toString();
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final newQty = double.parse(_qtyController.text.trim());
    final newWeight = double.parse(_weightController.text.trim());
    final scaled = widget.item.scaleProportionally(
      newQuantity: newQty,
      newUnit: _unit,
      newWeightGrams: newWeight,
    );
    Navigator.of(context).pop(scaled);
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Edit ${widget.item.name}',
      maxHeightFactor: 0.62,
      stickyFooter: PrimaryButton(
        label: 'Update Quantity',
        onPressed: _save,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Quantity',
              requiredField: true,
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: FormValidators.positiveQuantity,
              onChanged: _onQuantityChanged,
            ),
            const SizedBox(height: 12),
            Text(
              'Unit',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _unit,
              items: AppConstants.supportedFoodUnits
                  .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _unit = v);
              },
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Weight (grams)',
              requiredField: true,
              controller: _weightController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: FormValidators.edibleWeight,
            ),
          ],
        ),
      ),
    );
  }
}
