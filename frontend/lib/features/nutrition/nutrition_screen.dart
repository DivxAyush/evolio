import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/nutrition_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/nutrition_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_media.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/progress_indicators.dart';
import '../../shared/widgets/state_widgets.dart';
import '../profile/body_profile_sheet.dart';

class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  Future<void> _openManualLogSheet(BuildContext context) async {
    await AppBottomSheet.show(
      context: context,
      builder: (_) => const _ManualFoodLogSheet(),
    );
  }

  void _openDayDetails(BuildContext context, NutritionCalendarDay day) {
    AppBottomSheet.show(
      context: context,
      builder: (_) => _NutritionDaySheet(date: day.localDate),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final nutritionAsync = ref.watch(nutritionTodayProvider);
    final calendarAsync = ref.watch(nutritionCalendarProvider);
    final selectedMonth = ref.watch(nutritionCalendarMonthProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: () async {
            await Future.wait([
              ref.read(nutritionTodayProvider.notifier).refresh(),
              ref.read(nutritionCalendarProvider.notifier).refresh(),
            ]);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nutrition',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    Theme.of(context).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Daily calories & protein vs your goal.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => BodyProfileSheet.show(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.slidersHorizontal,
                                  size: 13,
                                  color: colors.primaryText,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  user?.hasBodyProfile == true
                                      ? user!.nutritionTargets.goalLabel
                                      : 'Set Goal',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.primaryText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    nutritionAsync.when(
                      skipLoadingOnReload: true,
                      skipLoadingOnRefresh: true,
                      loading: () => const LoadingSkeleton(itemCount: 4),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Could not load nutrition data.',
                        onRetry: () => ref.invalidate(nutritionTodayProvider),
                      ),
                      data: (view) {
                        final targets = view.targets;
                        final totals = view.totals;
                        final calRatio = targets.targetCalories > 0
                            ? (totals.calories / targets.targetCalories)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        final proRatio = targets.targetProteinGrams > 0
                            ? (totals.proteinGrams /
                                    targets.targetProteinGrams)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        final calRemaining =
                            (targets.targetCalories - totals.calories)
                                .clamp(0, 99999);
                        final proRemaining =
                            (targets.targetProteinGrams - totals.proteinGrams)
                                .clamp(0.0, 9999.0);

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!targets.configured) ...[
                              GestureDetector(
                                onTap: () => BodyProfileSheet.show(context),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: colors.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color:
                                          colors.accent.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.scale,
                                        size: 20,
                                        color: colors.primaryText,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Set height, weight & goal',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(fontSize: 14.5),
                                            ),
                                            Text(
                                              'Tap to calculate your personalized calorie & protein targets.',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        LucideIcons.chevronRight,
                                        size: 18,
                                        color: colors.primaryText,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            // Daily Target & Intake Hero Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: colors.progressCard,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "TODAY'S INTAKE",
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: EvolioColors.offWhite
                                                  .withValues(alpha: 0.68),
                                              letterSpacing: 0.7,
                                            ),
                                      ),
                                      if (targets.configured)
                                        Text(
                                          targets.goalLabel,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colors.accent,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Calories',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: EvolioColors.offWhite,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      Text(
                                        '${totals.calories} / ${targets.targetCalories} kcal',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color: colors.accent,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ProgressBar(
                                    progress: calRatio,
                                    height: 7,
                                    trackColor: Colors.white
                                        .withValues(alpha: 0.14),
                                    activeColor: colors.accent,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    calRemaining > 0
                                        ? '$calRemaining kcal remaining today'
                                        : 'Daily calorie target reached',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: EvolioColors.offWhite
                                              .withValues(alpha: 0.7),
                                        ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Protein',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: EvolioColors.offWhite,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      Text(
                                        '${totals.proteinGrams.toStringAsFixed(1)} / ${targets.targetProteinGrams}g',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color: EvolioColors.offWhite,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ProgressBar(
                                    progress: proRatio,
                                    height: 7,
                                    trackColor: Colors.white
                                        .withValues(alpha: 0.14),
                                    activeColor: const Color(0xFF4ADE80),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    proRemaining > 0
                                        ? '${proRemaining.toStringAsFixed(0)}g protein remaining · Carbs ${totals.carbsGrams.toStringAsFixed(0)}g · Fat ${totals.fatGrams.toStringAsFixed(0)}g'
                                        : 'Protein target reached · Carbs ${totals.carbsGrams.toStringAsFixed(0)}g · Fat ${totals.fatGrams.toStringAsFixed(0)}g',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: EvolioColors.offWhite
                                              .withValues(alpha: 0.7),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Extra / Outside Meal Add-On Section
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.card),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Log extra food intake',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Ate outside your daily food tasks? Scan with AI or add manually for today.',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: PrimaryButton(
                                          label: 'AI Scan Meal',
                                          icon: LucideIcons.sparkles,
                                          height: 44,
                                          onPressed: () =>
                                              context.push('/scan'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: SecondaryButton(
                                          label: 'Add Manually',
                                          icon: LucideIcons.plus,
                                          height: 44,
                                          onPressed: () =>
                                              _openManualLogSheet(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Completed Food Tasks Today
                            Text(
                              'Completed food tasks (${view.taskItems.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            if (view.taskItems.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  'Mark Food tasks complete on Home to auto-add their calories and protein here.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              )
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: view.taskItems.length,
                                itemBuilder: (ctx, i) {
                                  final item = view.taskItems[i];
                                  return _IntakeRowTile(
                                    title: item.name,
                                    subtitle:
                                        '${item.calories} kcal · ${item.proteinGrams.toStringAsFixed(1)}g protein',
                                    badge: 'Task',
                                    mediaPath: item.mediaContentPath,
                                  );
                                },
                              ),
                            const SizedBox(height: 14),

                            // Extra Logged Meals Today
                            Text(
                              'Extra meals logged (${view.extraItems.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            if (view.extraItems.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  'No extra meals logged today yet.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              )
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: view.extraItems.length,
                                itemBuilder: (ctx, i) {
                                  final log = view.extraItems[i];
                                  return _IntakeRowTile(
                                    title: log.name,
                                    subtitle:
                                        '${log.calories} kcal · ${log.proteinGrams.toStringAsFixed(1)}g protein',
                                    badge: log.source == 'AI_GROQ'
                                        ? 'AI Scan'
                                        : 'Manual',
                                    mediaPath: log.mediaContentPath,
                                    onDelete: () {
                                      AppBottomSheet.show(
                                        context: context,
                                        builder: (cCtx) => ConfirmationSheet(
                                          title: 'Remove food log?',
                                          message:
                                              'Remove "${log.name}" from today\'s nutrition intake?',
                                          confirmLabel: 'Remove',
                                          onConfirm: () async {
                                            await ref
                                                .read(
                                                    nutritionControllerProvider)
                                                .deleteFoodLog(log.id,
                                                    localDate: log.localDate);
                                            if (cCtx.mounted) {
                                              Navigator.of(cCtx).pop();
                                            }
                                          },
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            const SizedBox(height: 18),

                            // Nutrition History Calendar
                            Text(
                              'Intake history calendar',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            calendarAsync.when(
                              skipLoadingOnReload: true,
                              skipLoadingOnRefresh: true,
                              loading: () => const LoadingSkeleton(itemCount: 2),
                              error: (_, __) => ErrorState(
                                message: 'Could not load nutrition calendar.',
                                onRetry: () =>
                                    ref.invalidate(nutritionCalendarProvider),
                              ),
                              data: (cal) => _NutritionCalendarGrid(
                                calendar: cal,
                                onPreviousMonth: () {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = DateTime(
                                    selectedMonth.year,
                                    selectedMonth.month - 1,
                                    1,
                                  );
                                },
                                onNextMonth: () {
                                  ref
                                      .read(nutritionCalendarMonthProvider
                                          .notifier)
                                      .state = DateTime(
                                    selectedMonth.year,
                                    selectedMonth.month + 1,
                                    1,
                                  );
                                },
                                onTapDay: (day) =>
                                    _openDayDetails(context, day),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntakeRowTile extends StatelessWidget {
  const _IntakeRowTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    this.mediaPath,
    this.onDelete,
  });

  final String title;
  final String subtitle;
  final String badge;
  final String? mediaPath;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          ProtectedMediaImage(
            contentPath: mediaPath,
            fallbackIcon: LucideIcons.utensils,
            width: 44,
            height: 44,
            borderRadius: 10,
            iconSize: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colors.neutralCalendar,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              icon: Icon(LucideIcons.trash2, size: 16, color: colors.failure),
              tooltip: 'Delete entry',
            ),
        ],
      ),
    );
  }
}

class _NutritionCalendarGrid extends StatelessWidget {
  const _NutritionCalendarGrid({
    required this.calendar,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onTapDay,
  });

  final NutritionCalendarModel calendar;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<NutritionCalendarDay> onTapDay;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final offset = DateTime(calendar.year, calendar.month, 1).weekday - 1;
    final rowCount = ((offset + calendar.days.length) / 7).ceil();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: onPreviousMonth,
                icon: Icon(LucideIcons.chevronLeft,
                    size: 20, color: colors.primaryText),
              ),
              Text(
                EvolioDateUtils.formatMonthYear(calendar.year, calendar.month),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              IconButton(
                onPressed: onNextMonth,
                icon: Icon(LucideIcons.chevronRight,
                    size: 20, color: colors.primaryText),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: _weekdays
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: colors.secondaryText),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rowCount * 7,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              final idx = index - offset;
              if (idx < 0 || idx >= calendar.days.length) {
                return const SizedBox.shrink();
              }
              final day = calendar.days[idx];
              final hasIntake = day.hasIntake;
              final bg = hasIntake
                  ? (colors.isDark
                      ? colors.accent.withValues(alpha: 0.22)
                      : colors.success.withValues(alpha: 0.16))
                  : colors.neutralCalendar;
              final border = day.isToday
                  ? Border.all(
                      color: colors.isDark ? colors.accent : colors.primaryText,
                      width: 1.5,
                    )
                  : null;

              return GestureDetector(
                onTap: day.isFuture ? null : () => onTapDay(day),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                    border: border,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${day.dayNumber}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: day.isFuture
                                  ? colors.mutedText
                                  : colors.primaryText,
                            ),
                      ),
                      if (hasIntake)
                        Text(
                          '${day.calories}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: colors.isDark
                                ? colors.accent
                                : colors.success,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ManualFoodLogSheet extends ConsumerStatefulWidget {
  const _ManualFoodLogSheet();

  @override
  ConsumerState<_ManualFoodLogSheet> createState() =>
      _ManualFoodLogSheetState();
}

class _ManualFoodLogSheetState extends ConsumerState<_ManualFoodLogSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _proCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(nutritionControllerProvider).addFoodLog(
            name: _nameCtrl.text,
            calories: int.parse(_calCtrl.text.trim()),
            proteinGrams: double.tryParse(_proCtrl.text.trim()) ?? 0,
            carbsGrams: double.tryParse(_carbsCtrl.text.trim()) ?? 0,
            fatGrams: double.tryParse(_fatCtrl.text.trim()) ?? 0,
            notes: _notesCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to log food.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Log Extra Meal',
      stickyFooter: PrimaryButton(
        label: 'Add to Today Intake',
        isLoading: _saving,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 12),
            ],
            AppTextField(
              label: 'Meal name',
              requiredField: true,
              controller: _nameCtrl,
              hintText: 'Paneer Sandwich / Whey Shake',
              maxLength: 80,
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Enter meal name' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Calories (kcal)',
                    requiredField: true,
                    controller: _calCtrl,
                    hintText: '350',
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0 || n > 10000) {
                        return '0–10000 kcal';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Protein (g)',
                    controller: _proCtrl,
                    hintText: '24',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Carbs (g)',
                    controller: _carbsCtrl,
                    hintText: '30',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppTextField(
                    label: 'Fat (g)',
                    controller: _fatCtrl,
                    hintText: '12',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Notes (optional)',
              controller: _notesCtrl,
              hintText: 'Lunch outside with friends',
              maxLength: 500,
            ),
          ],
        ),
      ),
    );
  }
}

class _NutritionDaySheet extends ConsumerWidget {
  const _NutritionDaySheet({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dayAsync = ref.watch(nutritionDayDetailsProvider(date));

    return AppBottomSheet(
      title: EvolioDateUtils.formatShortDate(date),
      maxHeightFactor: 0.72,
      child: dayAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 3),
        error: (err, _) => ErrorState(
          message: err is AppException
              ? err.message
              : 'Could not load day nutrition.',
          onRetry: () => ref.invalidate(nutritionDayDetailsProvider(date)),
        ),
        data: (day) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.progressCard,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${day.totals.calories} kcal · ${day.totals.proteinGrams.toStringAsFixed(1)}g protein',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Target: ${day.targets.targetCalories} kcal · ${day.targets.targetProteinGrams}g protein · C ${day.totals.carbsGrams.toStringAsFixed(0)}g · F ${day.totals.fatGrams.toStringAsFixed(0)}g',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: EvolioColors.offWhite.withValues(alpha: 0.78),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (day.taskItems.isEmpty && day.extraItems.isEmpty)
                Text(
                  'No nutrition intake recorded on this date.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (day.taskItems.isNotEmpty) ...[
                Text(
                  'Completed Food Tasks',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                ...day.taskItems.map(
                  (t) => _IntakeRowTile(
                    title: t.name,
                    subtitle:
                        '${t.calories} kcal · ${t.proteinGrams.toStringAsFixed(1)}g protein',
                    badge: 'Task',
                    mediaPath: t.mediaContentPath,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (day.extraItems.isNotEmpty) ...[
                Text(
                  'Extra Meals',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                ...day.extraItems.map(
                  (l) => _IntakeRowTile(
                    title: l.name,
                    subtitle:
                        '${l.calories} kcal · ${l.proteinGrams.toStringAsFixed(1)}g protein',
                    badge: l.source == 'AI_GROQ' ? 'AI Scan' : 'Manual',
                    mediaPath: l.mediaContentPath,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
