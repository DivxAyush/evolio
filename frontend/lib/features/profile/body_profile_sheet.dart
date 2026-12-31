import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/nutrition_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';

/// Computes daily nutrition targets matching backend `calculateDailyNutritionTargets`
/// identically across GAIN, LOSS, MAINTAIN and edge-case anthropometric inputs.
({int calories, int protein}) computeAutoNutritionTargets({
  required double heightCm,
  required double weightKg,
  required String fitnessGoal,
  int? age,
  String? gender,
}) {
  final effectiveAge = age ?? 25;
  final offset = gender == 'MALE' ? 5 : (gender == 'FEMALE' ? -161 : -78);
  final bmr = 10 * weightKg + 6.25 * heightCm - 5 * effectiveAge + offset;
  final maint = math.max(1200, (bmr * 1.35).round());

  final hMeters = heightCm / 100.0;
  final healthyMaxKg = 24.0 * hMeters * hMeters;
  final proteinRefKg = math.min(weightKg, math.max(45.0, healthyMaxKg));

  int targetCal = maint;
  double perKg = 1.4;
  if (fitnessGoal == 'GAIN') {
    targetCal = maint + 300;
    perKg = 1.6;
  } else if (fitnessGoal == 'LOSS') {
    targetCal = math.max(1200, maint - 450);
    perKg = 1.7;
  }
  return (
    calories: targetCal,
    protein: math.max(45, (proteinRefKg * perKg).round()),
  );
}

class BodyProfileSheet extends ConsumerStatefulWidget {
  const BodyProfileSheet({super.key});

  static Future<bool?> show(BuildContext context) {
    return AppBottomSheet.show<bool>(
      context: context,
      builder: (_) => const BodyProfileSheet(),
    );
  }

  @override
  ConsumerState<BodyProfileSheet> createState() => _BodyProfileSheetState();
}

class _BodyProfileSheetState extends ConsumerState<BodyProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _caloriesCtrl;
  late final TextEditingController _proteinCtrl;
  String _goal = 'GAIN';
  String? _gender;
  bool _customTargetsEdited = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _heightCtrl = TextEditingController(
      text: user?.heightCm != null ? user!.heightCm!.round().toString() : '',
    );
    _weightCtrl = TextEditingController(
      text: user?.weightKg != null
          ? (user!.weightKg! == user.weightKg!.roundToDouble()
              ? user.weightKg!.round().toString()
              : user.weightKg!.toStringAsFixed(1))
          : '',
    );
    _ageCtrl = TextEditingController(
      text: user?.age != null ? user!.age!.toString() : '',
    );
    _goal = user?.fitnessGoal ?? 'GAIN';
    _gender = user?.gender;
    _customTargetsEdited = user?.nutritionTargets.isCustomTargets ?? false;
    final initialTargets = user?.nutritionTargets;
    final auto = _computeAutoTargets();
    _caloriesCtrl = TextEditingController(
      text: _customTargetsEdited
          ? initialTargets!.targetCalories.toString()
          : (auto?.calories ?? initialTargets?.targetCalories ?? '').toString(),
    );
    _proteinCtrl = TextEditingController(
      text: _customTargetsEdited
          ? initialTargets!.targetProteinGrams.toString()
          : (auto?.protein ?? initialTargets?.targetProteinGrams ?? '')
              .toString(),
    );
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _ageCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    super.dispose();
  }

  ({int calories, int protein})? _computeAutoTargets() {
    final h = double.tryParse(_heightCtrl.text.trim());
    final w = double.tryParse(_weightCtrl.text.trim());
    if (h == null || w == null || h < 80 || w < 25) return null;
    final age = int.tryParse(_ageCtrl.text.trim());
    return computeAutoNutritionTargets(
      heightCm: h,
      weightKg: w,
      fitnessGoal: _goal,
      age: age,
      gender: _gender,
    );
  }

  void _syncAutoControllersIfUnlocked() {
    if (_customTargetsEdited) return;
    final auto = _computeAutoTargets();
    if (auto != null) {
      _caloriesCtrl.text = auto.calories.toString();
      _proteinCtrl.text = auto.protein.toString();
    }
  }

  void _resetToAuto() {
    setState(() {
      _customTargetsEdited = false;
      final auto = _computeAutoTargets();
      if (auto != null) {
        _caloriesCtrl.text = auto.calories.toString();
        _proteinCtrl.text = auto.protein.toString();
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final h = double.parse(_heightCtrl.text.trim());
      final w = double.parse(_weightCtrl.text.trim());
      final ageText = _ageCtrl.text.trim();
      final age = ageText.isNotEmpty ? int.tryParse(ageText) : null;
      final auto = _computeAutoTargets();
      final enteredCal = int.tryParse(_caloriesCtrl.text.trim());
      final enteredPro = int.tryParse(_proteinCtrl.text.trim());

      final bool isCustom = _customTargetsEdited &&
          enteredCal != null &&
          enteredPro != null &&
          (auto == null ||
              enteredCal != auto.calories ||
              enteredPro != auto.protein);

      await ref.read(authProvider.notifier).updateProfile(
            heightCm: h,
            weightKg: w,
            age: age,
            gender: _gender,
            fitnessGoal: _goal,
            customCalorieTarget: isCustom ? enteredCal : null,
            customProteinTarget: isCustom ? enteredPro : null,
            clearCustomTargets: !isCustom,
          );
      await Future.wait([
        ref.read(nutritionTodayProvider.notifier).silentRefresh(),
        ref.read(nutritionCalendarProvider.notifier).silentRefresh(),
        ref.read(todayTasksProvider.notifier).silentRefresh(),
      ]);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to save body metrics.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final auto = _computeAutoTargets();

    return AppBottomSheet(
      title: 'Body & Fitness Goal',
      stickyFooter: PrimaryButton(
        label: 'Save Targets',
        isLoading: _saving,
        onPressed: _save,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors.isDark
                      ? const [
                          Color(0xFF433814),
                          Color(0xFF27240D),
                          Color(0xFF141509),
                        ]
                      : const [
                          Color(0xFF705818),
                          Color(0xFF47390F),
                          Color(0xFF261F09),
                        ],
                ),
                border: Border.all(
                  color: EvolioColors.limeGreen.withValues(alpha: 0.28),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned(
                    right: -28,
                    top: -28,
                    child: Transform.rotate(
                      angle: 0.45,
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          color: EvolioColors.limeGreen.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color:
                                EvolioColors.limeGreen.withValues(alpha: 0.36),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: -24,
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              const Color(0xFFFBBF24).withValues(alpha: 0.36),
                          width: 10,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 18,
                    top: 16,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: EvolioColors.limeGreen,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.flame,
                        size: 20,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 78, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fuel & Physique',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: EvolioColors.limeGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Daily Macro Engine',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Auto-calculates calories & protein or lets you customize.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Height (cm)',
                    requiredField: true,
                    controller: _heightCtrl,
                    hintText: '175',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(_syncAutoControllersIfUnlocked),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < 80 || n > 260) {
                        return 'Enter 80–260 cm';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'Weight (kg)',
                    requiredField: true,
                    controller: _weightCtrl,
                    hintText: '70',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(_syncAutoControllersIfUnlocked),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < 25 || n > 350) {
                        return 'Enter 25–350 kg';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Your Goal *',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _GoalOptionChip(
                  label: 'Weight Gain',
                  icon: LucideIcons.trendingUp,
                  selected: _goal == 'GAIN',
                  onTap: () => setState(() {
                    _goal = 'GAIN';
                    _syncAutoControllersIfUnlocked();
                  }),
                ),
                const SizedBox(width: 8),
                _GoalOptionChip(
                  label: 'Weight Loss',
                  icon: LucideIcons.trendingDown,
                  selected: _goal == 'LOSS',
                  onTap: () => setState(() {
                    _goal = 'LOSS';
                    _syncAutoControllersIfUnlocked();
                  }),
                ),
                const SizedBox(width: 8),
                _GoalOptionChip(
                  label: 'Maintain',
                  icon: LucideIcons.minus,
                  selected: _goal == 'MAINTAIN',
                  onTap: () => setState(() {
                    _goal = 'MAINTAIN';
                    _syncAutoControllersIfUnlocked();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Age (optional)',
                    controller: _ageCtrl,
                    hintText: '25',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(_syncAutoControllersIfUnlocked),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      final n = int.tryParse(t);
                      if (n == null || n < 12 || n > 110) {
                        return '12–110 yrs';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppSelectField<String>(
                    label: 'Gender (optional)',
                    sheetTitle: 'Select Gender',
                    hintText: 'Select',
                    value: _gender,
                    options: const [
                      AppSelectOption(value: 'MALE', label: 'Male'),
                      AppSelectOption(value: 'FEMALE', label: 'Female'),
                      AppSelectOption(value: 'OTHER', label: 'Other'),
                    ],
                    onChanged: (v) => setState(() {
                      _gender = v;
                      _syncAutoControllersIfUnlocked();
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Daily Targets (Editable)',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (_customTargetsEdited && auto != null)
                  GestureDetector(
                    onTap: _resetToAuto,
                    child: Text(
                      'Reset to auto (${auto.calories} kcal)',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Calories (kcal)',
                    controller: _caloriesCtrl,
                    hintText: '${auto?.calories ?? 2200}',
                    keyboardType: TextInputType.number,
                    onChanged: (_) =>
                        setState(() => _customTargetsEdited = true),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 800 || n > 10000) {
                        return '800–10000 kcal';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'Protein (g)',
                    controller: _proteinCtrl,
                    hintText: '${auto?.protein ?? 120}',
                    keyboardType: TextInputType.number,
                    onChanged: (_) =>
                        setState(() => _customTargetsEdited = true),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 20 || n > 500) {
                        return '20–500 g';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalOptionChip extends StatelessWidget {
  const _GoalOptionChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? colors.accent : colors.elevatedSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? colors.accent : colors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? colors.accentText : colors.secondaryText,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected ? colors.accentText : colors.primaryText,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
