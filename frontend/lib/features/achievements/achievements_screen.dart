import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/plan_model.dart';
import '../../shared/providers/achievements_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/achievement_widgets.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/state_widgets.dart';
import 'achievement_day_sheet.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  void _shiftMonth(WidgetRef ref, DateTime current, int deltaMonths) {
    ref.read(achievementSelectedMonthProvider.notifier).state =
        DateTime(current.year, current.month + deltaMonths, 1);
  }

  void _openPlanSelector(
    BuildContext context,
    WidgetRef ref,
    List<PlanModel> plans,
    String? currentPlanId,
  ) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Select plan',
        maxHeightFactor: 0.5,
        child: Column(
          children: plans.map((plan) {
            final selected = plan.id == currentPlanId;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(
                LucideIcons.layers,
                size: 19,
                color: selected ? colors.success : colors.secondaryText,
              ),
              title: Text(plan.name),
              subtitle: Text('${plan.durationDays} days · ${plan.status}'),
              trailing: selected
                  ? Icon(LucideIcons.check, size: 18, color: colors.success)
                  : null,
              onTap: () {
                ref.read(achievementPlanIdProvider.notifier).state = plan.id;
                Navigator.of(ctx).pop();
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final selectedMonth = ref.watch(achievementSelectedMonthProvider);
    final calendarAsync = ref.watch(calendarProvider);
    final plans = ref.watch(plansProvider).valueOrNull ?? const <PlanModel>[];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: () async {
            ref.invalidate(calendarProvider);
            ref.invalidate(achievementSummaryProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Achievements',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Every day is a step forward.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (plans.length > 1)
                    GestureDetector(
                      onTap: () => _openPlanSelector(
                        context,
                        ref,
                        plans,
                        calendarAsync.valueOrNull?.planId,
                      ),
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
                            Text(
                              'Plan',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.primaryText,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              LucideIcons.chevronDown,
                              size: 14,
                              color: colors.secondaryText,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              calendarAsync.when(
                loading: () => const LoadingSkeleton(itemCount: 4),
                error: (err, _) => ErrorState(
                  message: err is AppException
                      ? err.message
                      : 'Unable to load achievements.',
                  onRetry: () => ref.invalidate(calendarProvider),
                ),
                data: (calendar) {
                  if (calendar.planId == null) {
                    return const EmptyState(
                      icon: LucideIcons.trophy,
                      title: 'No plans to evaluate yet',
                      description:
                          'Create a personal plan and complete daily tasks to track your consistency.',
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AchievementSummaryCard(
                        planName: calendar.planName ?? 'Active Plan',
                        summary: calendar.summary,
                      ),
                      const SizedBox(height: 18),
                      AchievementCalendar(
                        calendar: calendar,
                        onPreviousMonth: () =>
                            _shiftMonth(ref, selectedMonth, -1),
                        onNextMonth: () => _shiftMonth(ref, selectedMonth, 1),
                        onSelectDay: (day) {
                          AchievementDaySheet.show(
                            context,
                            date: day.localDate,
                            planId: calendar.planId,
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // Legend
                      Row(
                        children: [
                          _LegendItem(
                            color: colors.isDark ? colors.accent : colors.success,
                            icon: LucideIcons.circleCheck,
                            label: 'Achieved',
                          ),
                          const SizedBox(width: 16),
                          _LegendItem(
                            color: colors.failure,
                            icon: LucideIcons.circleAlert,
                            label: 'Missed',
                          ),
                          const SizedBox(width: 16),
                          _LegendItem(
                            color: colors.mutedText,
                            icon: LucideIcons.circle,
                            label: 'Unmarked',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Non-judgmental footer card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: colors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Keep showing up.',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Consistency is built one day at a time.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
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
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
