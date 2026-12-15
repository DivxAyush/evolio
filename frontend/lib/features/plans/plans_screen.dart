import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/plan_model.dart';
import '../../shared/providers/daily_provider.dart';
import '../../shared/providers/plans_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/plan_card.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';
import 'plan_form_sheet.dart';

class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  Future<void> _openCreatePlan(BuildContext context, WidgetRef ref) async {
    final created = await PlanFormSheet.show(context);
    if (created != null && context.mounted) {
      ref.invalidate(todayTasksProvider);
      context.push('/plans/${created.id}');
    }
  }

  void _openPlanMenu(BuildContext context, WidgetRef ref, PlanModel plan) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: plan.name,
        maxHeightFactor: 0.4,
        child: Column(
          children: [
            ListTile(
              leading: Icon(LucideIcons.pencil, color: colors.primaryText),
              title: const Text('Edit Plan'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final updated = await PlanFormSheet.show(context, existing: plan);
                if (updated != null) {
                  ref.invalidate(todayTasksProvider);
                }
              },
            ),
            if (plan.status != 'ARCHIVED')
              ListTile(
                leading: Icon(LucideIcons.trash2, color: colors.failure),
                title: Text(
                  'Archive Plan',
                  style: TextStyle(color: colors.failure),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  AppBottomSheet.show(
                    context: context,
                    builder: (confirmCtx) => ConfirmationSheet(
                      title: 'Archive plan?',
                      message:
                          'Archiving keeps your historical achievements intact while removing this plan from active tracking.',
                      confirmLabel: 'Archive Plan',
                      onConfirm: () async {
                        await ref
                            .read(plansProvider.notifier)
                            .archivePlan(plan.id);
                        ref.invalidate(todayTasksProvider);
                        if (confirmCtx.mounted) Navigator.of(confirmCtx).pop();
                      },
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final selectedStatus = ref.watch(planFilterStatusProvider);
    final plansAsync = ref.watch(plansProvider);

    const filterOptions = ['ACTIVE', 'UPCOMING', 'COMPLETED', 'ARCHIVED'];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: colors.accent,
          onRefresh: () async => ref.invalidate(plansProvider),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'My Plans',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        AppIconButton(
                          icon: LucideIcons.plus,
                          semanticLabel: 'Create new plan',
                          backgroundColor: colors.accent,
                          iconColor: colors.accentText,
                          size: 38,
                          iconSize: 20,
                          onPressed: () => _openCreatePlan(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilterChips<String>(
                      options: filterOptions,
                      selected: selectedStatus,
                      labelBuilder: (s) => switch (s) {
                        'ACTIVE' => 'Active',
                        'UPCOMING' => 'Upcoming',
                        'COMPLETED' => 'Completed',
                        _ => 'Archived',
                      },
                      onSelected: (s) =>
                          ref.read(planFilterStatusProvider.notifier).state = s,
                    ),
                    const SizedBox(height: 18),
                    plansAsync.when(
                      loading: () => const LoadingSkeleton(itemCount: 3),
                      error: (err, _) => ErrorState(
                        message: err is AppException
                            ? err.message
                            : 'Failed to load plans.',
                        onRetry: () => ref.invalidate(plansProvider),
                      ),
                      data: (plans) {
                        if (plans.isEmpty) {
                          final emptyCopy = switch (selectedStatus) {
                            'UPCOMING' => (
                                title: 'No upcoming plans',
                                desc:
                                    'Plans scheduled for a future start date appear here.'
                              ),
                            'COMPLETED' => (
                                title: 'No completed plans yet',
                                desc:
                                    'Finished duration plans are preserved here for review.'
                              ),
                            'ARCHIVED' => (
                                title: 'No archived plans',
                                desc: 'Archived plans appear here.'
                              ),
                            _ => (
                                title: 'No active plans',
                                desc:
                                    'Create a personal plan to begin following daily tasks.'
                              ),
                          };
                          return EmptyState(
                            icon: LucideIcons.layers,
                            title: emptyCopy.title,
                            description: emptyCopy.desc,
                            actionLabel: selectedStatus == 'ACTIVE'
                                ? 'Create Plan'
                                : null,
                            onAction: selectedStatus == 'ACTIVE'
                                ? () => _openCreatePlan(context, ref)
                                : null,
                          );
                        }

                        return Column(
                          children: List.generate(plans.length, (index) {
                            final plan = plans[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: PlanCard(
                                plan: plan,
                                featured: index == 0,
                                onTap: () => context.push('/plans/${plan.id}'),
                                onMenuTap: () =>
                                    _openPlanMenu(context, ref, plan),
                              ),
                            );
                          }),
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
