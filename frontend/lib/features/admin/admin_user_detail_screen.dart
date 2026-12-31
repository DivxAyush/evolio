import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../evopace/evopace_logo.dart';
import '../../shared/models/payment_support_model.dart';
import '../../shared/providers/admin_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evo_brand_marks.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';

/// Shared helper to confirm any Pro grant / extend / revoke / approval action.
/// Keeps the confirmation sheet open with a loading spinner on the confirm button
/// until [onConfirm] finishes, closing only on success.
Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  required Future<void> Function() onConfirm,
}) async {
  final result = await AppBottomSheet.show<bool>(
    context: context,
    builder: (sheetCtx) => ConfirmationSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
      onConfirm: () async {
        try {
          await onConfirm();
          if (sheetCtx.mounted) {
            Navigator.of(sheetCtx).pop(true);
          }
        } on AppException catch (e) {
          if (sheetCtx.mounted) {
            EvolioToast.error(sheetCtx, e.message);
          }
        } catch (_) {
          if (sheetCtx.mounted) {
            EvolioToast.error(
              sheetCtx,
              'Request failed. Please try again.',
            );
          }
        }
      },
    ),
  );
  return result == true;
}

Future<bool> showAdminRejectPaymentSheet(
  BuildContext context, {
  required Future<void> Function(String reason) onSubmit,
}) async {
  final reasonCtrl = TextEditingController();
  var submitting = false;

  try {
    final result = await AppBottomSheet.show<bool>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => AppBottomSheet(
          title: 'Reject Payment',
          maxHeightFactor: 0.46,
          onClose: submitting ? () {} : null,
          stickyFooter: PrimaryButton(
            label: 'Confirm Reject',
            isLoading: submitting,
            backgroundColor: modalCtx.evolioColors.failure,
            foregroundColor: Colors.white,
            onPressed: submitting
                ? null
                : () async {
                    setModalState(() => submitting = true);
                    try {
                      await onSubmit(reasonCtrl.text);
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop(true);
                      }
                    } on AppException catch (e) {
                      if (sheetCtx.mounted) {
                        EvolioToast.error(sheetCtx, e.message);
                      }
                    } catch (_) {
                      if (sheetCtx.mounted) {
                        EvolioToast.error(
                          sheetCtx,
                          'Unable to reject payment right now.',
                        );
                      }
                    } finally {
                      if (modalCtx.mounted) {
                        setModalState(() => submitting = false);
                      }
                    }
                  },
          ),
          child: AppTextField(
            label: 'Rejection Reason (optional)',
            controller: reasonCtrl,
            hintText: 'e.g. UTR not found in bank statement',
            enabled: !submitting,
            maxLength: 200,
          ),
        ),
      ),
    );
    return result == true;
  } finally {
    reasonCtrl.dispose();
  }
}

Future<bool> showAdminReplySupportSheet(
  BuildContext context, {
  required SupportMessageModel message,
  required Future<void> Function(String reply, String status) onSubmit,
}) async {
  final replyCtrl = TextEditingController(text: message.adminReply);
  var status = 'RESOLVED';
  var submitting = false;

  try {
    final result = await AppBottomSheet.show<bool>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => AppBottomSheet(
          title: 'Reply to ${message.user?.fullName ?? 'User'}',
          maxHeightFactor: 0.62,
          onClose: submitting ? () {} : null,
          stickyFooter: PrimaryButton(
            label: 'Send Reply',
            icon: LucideIcons.send,
            isLoading: submitting,
            onPressed: submitting
                ? null
                : () async {
                    if (replyCtrl.text.trim().isEmpty) return;
                    setModalState(() => submitting = true);
                    try {
                      await onSubmit(replyCtrl.text, status);
                      if (sheetCtx.mounted) {
                        Navigator.of(sheetCtx).pop(true);
                      }
                    } on AppException catch (e) {
                      if (sheetCtx.mounted) {
                        EvolioToast.error(sheetCtx, e.message);
                      }
                    } catch (_) {
                      if (sheetCtx.mounted) {
                        EvolioToast.error(
                          sheetCtx,
                          'Unable to send reply right now.',
                        );
                      }
                    } finally {
                      if (modalCtx.mounted) {
                        setModalState(() => submitting = false);
                      }
                    }
                  },
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.subject,
                style: Theme.of(modalCtx).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                message.message,
                style: Theme.of(modalCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Reply',
                requiredField: true,
                controller: replyCtrl,
                hintText: 'Write your reply...',
                enabled: !submitting,
                maxLines: 3,
                maxLength: 1500,
              ),
              const SizedBox(height: 10),
              FilterChips<String>(
                options: const ['RESOLVED', 'OPEN'],
                selected: status,
                labelBuilder: (s) =>
                    s == 'RESOLVED' ? 'Mark Resolved' : 'Keep Open',
                onSelected: submitting
                    ? (_) {}
                    : (s) => setModalState(() => status = s),
              ),
            ],
          ),
        ),
      ),
    );
    return result == true;
  } finally {
    replyCtrl.dispose();
  }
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
    final wasPro = user.isPro;
    final title = !grant
        ? 'Revoke Evo Pass?'
        : wasPro
            ? 'Extend Evo Pass (+30 days)?'
            : 'Activate Free Evo Pass (30 days)?';
    final message = !grant
        ? 'Remove Evo Pass from ${user.fullName} (${user.email}) immediately?'
        : wasPro
            ? 'Extend Evo Pass for ${user.fullName} by 30 more days?'
            : 'Grant 30 days of free Evo Pass to ${user.fullName} (${user.email})?';

    final ok = await confirmAdminAction(
      context,
      title: title,
      message: message,
      confirmLabel: !grant
          ? 'Revoke Pass'
          : wasPro
              ? 'Confirm Extend'
              : 'Activate Pass',
      destructive: !grant,
      onConfirm: () => ref.read(adminActionsProvider).toggleUserPro(
            userId: user.id,
            grant: grant,
          ),
    );
    if (ok && context.mounted) {
      EvolioToast.show(
        context,
        !grant
            ? 'Pro revoked for ${user.fullName}'
            : wasPro
                ? 'Extended Pro by 30 days for ${user.fullName}'
                : 'Activated 30-day Pro for ${user.fullName}',
      );
    }
  }

  Future<void> _reviewPayment(
    BuildContext context,
    WidgetRef ref,
    PaymentRequestModel payment,
    String action,
  ) async {
    if (action == 'APPROVE') {
      final ok = await confirmAdminAction(
        context,
        title: 'Approve Payment & Activate Evo Pass?',
        message:
            'Confirm UTR ${payment.utr} (₹${payment.amountInr}) and activate 1-month Evo Pass for ${payment.user?.fullName ?? 'this user'}?',
        confirmLabel: 'Evo Pass',
        onConfirm: () => ref.read(adminActionsProvider).reviewPayment(
              paymentId: payment.id,
              action: 'APPROVE',
              userId: userId,
            ),
      );
      if (ok && context.mounted) {
        EvolioToast.show(context, 'Payment approved & Pro activated!');
      }
      return;
    }

    final ok = await showAdminRejectPaymentSheet(
      context,
      onSubmit: (reason) => ref.read(adminActionsProvider).reviewPayment(
            paymentId: payment.id,
            action: 'REJECT',
            rejectionReason: reason,
            userId: userId,
          ),
    );
    if (ok && context.mounted) {
      EvolioToast.show(context, 'Payment rejected.');
    }
  }

  Future<void> _replySupport(
    BuildContext context,
    WidgetRef ref,
    SupportMessageModel msg,
  ) async {
    final ok = await showAdminReplySupportSheet(
      context,
      message: msg,
      onSubmit: (reply, status) =>
          ref.read(adminActionsProvider).replySupportMessage(
                messageId: msg.id,
                adminReply: reply,
                status: status,
                userId: userId,
              ),
    );
    if (ok && context.mounted) {
      EvolioToast.show(context, 'Reply sent to user.');
    }
  }

  Future<void> _handleDeleteUser(
    BuildContext context,
    WidgetRef ref,
    AdminUserDetailProfile user,
  ) async {
    final deleted = await AppBottomSheet.show<bool>(
      context: context,
      builder: (sheetCtx) => ConfirmationSheet(
        title: 'Are you sure?',
        message:
            'Permanently delete ${user.fullName} (${user.email})? This will erase their account, profile photo, media files, plans, tasks, runs, nutrition logs, payments, and support history from the database.',
        confirmLabel: 'Yes, Delete Account',
        destructive: true,
        onConfirm: () async {
          try {
            await ref.read(adminActionsProvider).deleteUser(user.id);
            if (sheetCtx.mounted) {
              Navigator.of(sheetCtx).pop(true);
            }
          } on AppException catch (e) {
            if (sheetCtx.mounted) {
              EvolioToast.error(sheetCtx, e.message);
            }
          } catch (_) {
            if (sheetCtx.mounted) {
              EvolioToast.error(
                sheetCtx,
                'Unable to delete user account right now.',
              );
            }
          }
        },
      ),
    );

    if (deleted == true && context.mounted) {
      EvolioToast.show(context, '${user.fullName} deleted permanently.');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/admin');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(adminUserDashboardProvider(userId));
    final loadedUser = dashAsync.valueOrNull?.user;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'User Dashboard',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/admin'),
              trailing: loadedUser == null
                  ? null
                  : AppIconButton(
                      icon: LucideIcons.trash2,
                      semanticLabel: 'Delete user account',
                      backgroundColor: colors.failure.withValues(alpha: 0.12),
                      iconColor: colors.failure,
                      size: 38,
                      iconSize: 18,
                      onPressed: () =>
                          _handleDeleteUser(context, ref, loadedUser),
                    ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () =>
                    ref.read(adminUserDashboardProvider(userId).notifier).refresh(),
                child: dashAsync.when(
                  skipLoadingOnReload: true,
                  skipLoadingOnRefresh: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(18),
                    child: LoadingSkeleton(itemCount: 5),
                  ),
                  error: (err, _) => ErrorState(
                    message: err is AppException
                        ? err.message
                        : 'Unable to load user dashboard.',
                    onRetry: () => ref
                        .read(adminUserDashboardProvider(userId).notifier)
                        .refresh(silent: false),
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
                      primary: false,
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
                                      customIcon: EvoPassLogo(
                                        size: 18,
                                        color: colors.accentText,
                                      ),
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
                              customIcon: EvoBiteLogo(
                                size: 15,
                                color: colors.secondaryText,
                              ),
                            ),
                            _UserMetricTile(
                              label: 'EvoPace',
                              value: '${t.runsCount} runs',
                              sub: '$totalKm km · ${t.totalRunCalories} kcal',
                              icon: LucideIcons.footprints,
                              customIcon: SmartAthleticsLogo(
                                size: 15,
                                color: colors.secondaryText,
                              ),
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
                                            customIcon: EvoPassLogo(
                                              size: 18,
                                              color: colors.accentText,
                                            ),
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

                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.failure.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: colors.failure.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.triangleAlert,
                                    size: 16,
                                    color: colors.failure,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Danger Zone',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: colors.failure,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Delete ${u.fullName}\'s account permanently along with their profile photo and all database records.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: colors.secondaryText),
                              ),
                              const SizedBox(height: 12),
                              SecondaryButton(
                                label: 'Delete User Account',
                                icon: LucideIcons.trash2,
                                destructive: true,
                                height: 44,
                                onPressed: () =>
                                    _handleDeleteUser(context, ref, u),
                              ),
                            ],
                          ),
                        ),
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
    this.customIcon,
  });

  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Widget? customIcon;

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
              customIcon ?? Icon(icon, size: 14, color: colors.secondaryText),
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
