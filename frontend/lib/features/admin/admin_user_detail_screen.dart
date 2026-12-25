import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/payment_support_model.dart';
import '../../shared/providers/admin_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';

/// Shared helper to confirm any Pro grant / extend / revoke / approval action.
Future<bool> confirmAdminProAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await AppBottomSheet.show<bool>(
    context: context,
    builder: (ctx) => ConfirmationSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
      onConfirm: () => Navigator.of(ctx).pop(true),
    ),
  );
  return result == true;
}

class AdminUserDetailScreen extends ConsumerWidget {
  const AdminUserDetailScreen({
    super.key,
    required this.userId,
  });

  final String userId;

  Future<void> _handleTogglePro(
    BuildContext context,
    WidgetRef ref,
    AdminUserDetailProfile user,
    bool grant,
  ) async {
    final title = !grant
        ? 'Revoke Evo Pass?'
        : user.isPro
            ? 'Extend Evo Pass (+30 days)?'
            : 'Activate Free Evo Pass (30 days)?';
    final message = !grant
        ? 'Remove Evo Pass from ${user.fullName} (${user.email}) immediately?'
        : user.isPro
            ? 'Extend Evo Pass for ${user.fullName} by 30 more days?'
            : 'Grant 30 days of free Evo Pass to ${user.fullName} (${user.email})?';

    final confirmed = await confirmAdminProAction(
      context,
      title: title,
      message: message,
      confirmLabel: !grant
          ? 'Revoke Pass'
          : user.isPro
              ? 'Confirm Extend'
              : 'Activate Pass',
      destructive: !grant,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(adminActionsProvider).toggleUserPro(
            userId: user.id,
            grant: grant,
          );
      if (!context.mounted) return;
      EvolioToast.show(
        context,
        !grant
            ? 'Pro revoked for ${user.fullName}'
            : user.isPro
                ? 'Extended Pro by 30 days for ${user.fullName}'
                : 'Activated 30-day Pro for ${user.fullName}',
      );
    } on AppException catch (e) {
      if (context.mounted) {
        EvolioToast.error(context, e.message);
      }
    }
  }

  Future<void> _reviewPayment(
    BuildContext context,
    WidgetRef ref,
    PaymentRequestModel payment,
    String action,
  ) async {
    if (action == 'APPROVE') {
      final confirmed = await confirmAdminProAction(
        context,
        title: 'Approve Payment & Activate Evo Pass?',
        message:
            'Confirm UTR ${payment.utr} (₹${payment.amountInr}) and activate 1-month Evo Pass for ${payment.user?.fullName ?? 'this user'}?',
        confirmLabel: 'Evo Pass',
      );
      if (!confirmed || !context.mounted) return;

      await ref.read(adminActionsProvider).reviewPayment(
            paymentId: payment.id,
            action: 'APPROVE',
            userId: userId,
          );
      if (context.mounted) {
        EvolioToast.show(context, 'Payment approved & Pro activated!');
      }
      return;
    }

    final reasonCtrl = TextEditingController();
    final ok = await AppBottomSheet.show<bool>(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: 'Reject Payment',
        maxHeightFactor: 0.46,
        stickyFooter: PrimaryButton(
          label: 'Confirm Reject',
          backgroundColor: context.evolioColors.failure,
          foregroundColor: Colors.white,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
        child: AppTextField(
          label: 'Rejection Reason (optional)',
          controller: reasonCtrl,
          hintText: 'e.g. UTR not matched in BharatPe',
          maxLength: 200,
        ),
      ),
    );
    try {
      if (ok == true && context.mounted) {
        await ref.read(adminActionsProvider).reviewPayment(
              paymentId: payment.id,
              action: 'REJECT',
              rejectionReason: reasonCtrl.text,
              userId: userId,
            );
        if (context.mounted) {
          EvolioToast.show(context, 'Payment rejected.');
        }
      }
    } on AppException catch (e) {
      if (context.mounted) {
        EvolioToast.error(context, e.message);
      }
    } finally {
      reasonCtrl.dispose();
    }
  }

  Future<void> _replySupport(
    BuildContext context,
    WidgetRef ref,
    SupportMessageModel msg,
  ) async {
    final replyCtrl = TextEditingController(text: msg.adminReply);
    var status = 'RESOLVED';
    final ok = await AppBottomSheet.show<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AppBottomSheet(
          title: 'Reply to ${msg.user?.fullName ?? 'User'}',
          maxHeightFactor: 0.62,
          stickyFooter: PrimaryButton(
            label: 'Send Reply',
            icon: LucideIcons.send,
            onPressed: () {
              if (replyCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(true);
            },
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(msg.subject, style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(msg.message, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Reply',
                requiredField: true,
                controller: replyCtrl,
                maxLines: 3,
                maxLength: 1500,
              ),
              const SizedBox(height: 10),
              FilterChips<String>(
                options: const ['RESOLVED', 'OPEN'],
                selected: status,
                labelBuilder: (s) =>
                    s == 'RESOLVED' ? 'Mark Resolved' : 'Keep Open',
                onSelected: (s) => setModal(() => status = s),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      if (ok == true && replyCtrl.text.trim().isNotEmpty && context.mounted) {
        await ref.read(adminActionsProvider).replySupportMessage(
              messageId: msg.id,
              adminReply: replyCtrl.text,
              status: status,
              userId: userId,
            );
        if (context.mounted) {
          EvolioToast.show(context, 'Reply sent to user.');
        }
      }
    } on AppException catch (e) {
      if (context.mounted) {
        EvolioToast.error(context, e.message);
      }
    } finally {
      replyCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(adminUserDashboardProvider(userId));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'User Dashboard',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () async =>
                    ref.invalidate(adminUserDashboardProvider(userId)),
                child: dashAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(18),
                    child: LoadingSkeleton(itemCount: 5),
                  ),
                  error: (err, _) => ErrorState(
                    message: err is AppException
                        ? err.message
                        : 'Unable to load user dashboard.',
                    onRetry: () =>
                        ref.invalidate(adminUserDashboardProvider(userId)),
                  ),
                  data: (dash) {
                    final u = dash.user;
                    final t = dash.tracking;
                    final joinedStr = u.createdAt != null
                        ? DateFormat('dd MMM yyyy, hh:mm a')
                            .format(u.createdAt!.toLocal())
                        : '-';
                    final expiryStr = u.proExpiresAt != null
                        ? DateFormat('dd MMM yyyy')
                            .format(u.proExpiresAt!.toLocal())
                        : null;
                    final totalKm =
                        (t.totalRunDistanceMeters / 1000).toStringAsFixed(2);

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
                      children: [
                        // Identity & Pro Status Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colors.progressCard,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: u.isPro
                                  ? colors.accent.withValues(alpha: 0.6)
                                  : colors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      u.fullName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color: colors.progressCardText,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: u.isPro
                                          ? colors.accent
                                          : colors.neutralCalendar,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      u.isPro
                                          ? 'PRO · ${u.proDaysLeft}d left'
                                          : 'FREE',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: u.isPro
                                                ? colors.accentText
                                                : colors.secondaryText,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                u.email,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: colors.progressCardText
                                          .withValues(alpha: 0.85),
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Password: ${u.password}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colors.progressCardText
                                                .withValues(alpha: 0.85),
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      LucideIcons.copy,
                                      size: 15,
                                      color: colors.accent,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: u.password),
                                      );
                                      if (context.mounted) {
                                        EvolioToast.show(
                                          context,
                                          'Password copied',
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Joined: $joinedStr · ${u.timezone}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: colors.progressCardText
                                          .withValues(alpha: 0.65),
                                    ),
                              ),
                              if (u.isPro && expiryStr != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Valid till $expiryStr',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: PrimaryButton(
                                      label: u.isPro
                                          ? 'Extend +30d'
                                          : 'Give Free Pro (30d)',
                                      icon: LucideIcons.crown,
                                      height: 42,
                                      onPressed: () =>
                                          _handleTogglePro(context, ref, u, true),
                                    ),
                                  ),
                                  if (u.isPro) ...[
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => _handleTogglePro(
                                        context,
                                        ref,
                                        u,
                                        false,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: colors.failure,
                                        side: BorderSide(color: colors.failure),
                                        minimumSize: const Size(86, 42),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: const Text('Revoke'),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text(
                          'Activity & Tracking',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.85,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            _UserMetricTile(
                              label: 'Tasks Completed',
                              value: '${t.completedTasksCount}',
                              sub:
                                  '${t.tasksCount} active · ${t.totalDailyLogsCount} logs',
                              icon: LucideIcons.circleCheck,
                            ),
                            _UserMetricTile(
                              label: 'EvoBite AI Today',
                              value: '${t.aiScansToday}/${t.aiDailyLimit}',
                              sub: '${t.aiTotalScans} total lifetime scans',
                              icon: LucideIcons.scanLine,
                            ),
                            _UserMetricTile(
                              label: 'EvoPace',
                              value: '${t.runsCount} runs',
                              sub: '$totalKm km · ${t.totalRunCalories} kcal',
                              icon: LucideIcons.footprints,
                            ),
                            _UserMetricTile(
                              label: 'Plans & Meals',
                              value: '${t.activePlansCount}/${t.plansCount} plans',
                              sub: '${t.foodLogsCount} nutrition meal logs',
                              icon: LucideIcons.flame,
                            ),
                          ],
                        ),

                        if (u.targetCalories > 0 || u.weightKg != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: colors.border),
                            ),
                            child: Text(
                              'Body & Targets: ${u.weightKg ?? '-'} kg · ${u.heightCm ?? '-'} cm · Goal: ${u.fitnessGoal ?? 'Not set'} · ${u.targetCalories} kcal / ${u.targetProteinGrams}g P',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],

                        if (dash.paymentRequests.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            'Payment History (${dash.paymentRequests.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...dash.paymentRequests.map((p) {
                            final statusColor = p.isApproved
                                ? colors.success
                                : p.isRejected
                                    ? colors.failure
                                    : const Color(0xFFD97706);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'UTR: ${p.utr} · ${p.paymentApp}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '₹${p.amountInr} · ${p.status}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: statusColor,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (p.isPending) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: PrimaryButton(
                                            label: 'Evo Pass',
                                            icon: LucideIcons.crown,
                                            height: 40,
                                            onPressed: () => _reviewPayment(
                                              context,
                                              ref,
                                              p,
                                              'APPROVE',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: SecondaryButton(
                                            label: 'Reject',
                                            destructive: true,
                                            height: 40,
                                            onPressed: () => _reviewPayment(
                                              context,
                                              ref,
                                              p,
                                              'REJECT',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ],

                        if (dash.recentPlans.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            'Plans (${dash.recentPlans.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...dash.recentPlans.map(
                            (plan) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: colors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      plan.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    '${plan.startDate} → ${plan.endDate}',
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        if (dash.recentRuns.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            'Recent Runs (${dash.recentRuns.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...dash.recentRuns.map(
                            (run) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: colors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          run.title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          run.localDate,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${(run.distanceMeters / 1000).toStringAsFixed(2)} km · ${run.caloriesBurned} kcal',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        if (dash.supportMessages.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            'Support Messages (${dash.supportMessages.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          ...dash.supportMessages.map(
                            (m) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          m.subject,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        m.status,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    m.message,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  SecondaryButton(
                                    label: m.adminReply.isEmpty
                                        ? 'Reply'
                                        : 'Edit Reply',
                                    height: 36,
                                    onPressed: () =>
                                        _replySupport(context, ref, m),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserMetricTile extends StatelessWidget {
  const _UserMetricTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
  });

  final String label;
  final String value;
  final String sub;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Icon(icon, size: 14, color: colors.secondaryText),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.mutedText,
                  fontSize: 10.5,
                ),
          ),
        ],
      ),
    );
  }
}
