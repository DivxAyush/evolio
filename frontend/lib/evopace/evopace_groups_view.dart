import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/errors/app_exception.dart';
import '../core/theme/evolio_colors.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_buttons.dart';
import '../shared/widgets/app_header.dart';
import '../shared/widgets/app_media.dart';
import '../shared/widgets/app_text_fields.dart';
import '../shared/widgets/evo_brand_marks.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/state_widgets.dart';
import 'evopace_groups_model.dart';
import 'evopace_groups_provider.dart';
import 'evopace_logo.dart';
import 'evopace_model.dart';

class EvoPaceGroupsTab extends ConsumerStatefulWidget {
  const EvoPaceGroupsTab({super.key});

  @override
  ConsumerState<EvoPaceGroupsTab> createState() => _EvoPaceGroupsTabState();
}

class _EvoPaceGroupsTabState extends ConsumerState<EvoPaceGroupsTab> {
  final Set<String> _respondingIds = <String>{};

  Future<void> _respondInvite(
    EvoGroupPendingInvite invite, {
    required bool accept,
  }) async {
    if (_respondingIds.contains(invite.id)) return;
    final user = ref.read(userProvider);
    if (accept && !(user?.isProActive ?? false)) {
      context.push('/premium');
      return;
    }

    setState(() => _respondingIds.add(invite.id));
    try {
      await ref
          .read(pendingGroupInvitesProvider.notifier)
          .respondInvite(invite.id, accept: accept);
      if (!mounted) return;
      EvolioToast.show(
        context,
        accept ? 'Joined ${invite.groupName}!' : 'Invitation declined.',
      );
      if (accept) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EvoPaceGroupDetailScreen(
              groupId: invite.groupId,
              initialName: invite.groupName,
            ),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) EvolioToast.error(context, e.message);
    } catch (_) {
      if (mounted) EvolioToast.error(context, 'Unable to update invitation.');
    } finally {
      if (mounted) setState(() => _respondingIds.remove(invite.id));
    }
  }

  Future<void> _openCreateGroupSheet() async {
    final created = await AppBottomSheet.show<EvoGroupSummary>(
      context: context,
      builder: (_) => const _CreateGroupSheet(),
    );
    if (created != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EvoPaceGroupDetailScreen(
            groupId: created.id,
            initialName: created.name,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final isPro = user?.isProActive ?? false;
    final pendingInvites =
        ref.watch(pendingGroupInvitesProvider).valueOrNull ?? const [];

    if (!isPro) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (pendingInvites.isNotEmpty) ...[
            ...pendingInvites.map(
              (inv) => _PendingInviteBanner(
                invite: inv,
                busy: _respondingIds.contains(inv.id),
                onAccept: () => _respondInvite(inv, accept: true),
                onDecline: () => _respondInvite(inv, accept: false),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.progressCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    EvoPassLogo(size: 18, color: colors.accent),
                    const SizedBox(width: 8),
                    Text(
                      'EVO PASS · GROUPS',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Compete daily with friends.',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: colors.progressCardText,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Create step groups, invite friends by their User ID, and climb the live top-3 podium every day.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.progressCardText.withValues(alpha: 0.78),
                      ),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Unlock Evo Pass · From ₹39/mo',
                  customIcon: EvoPassLogo(size: 18, color: colors.accentText),
                  onPressed: () => context.push('/premium'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final groupsAsync = ref.watch(evoGroupsProvider);
    final userCode = user?.userCode;

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () async {
        await Future.wait([
          ref.read(evoGroupsProvider.notifier).refresh(),
          ref.read(pendingGroupInvitesProvider.notifier).silentRefresh(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (userCode != null && userCode.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.fingerprint,
                    size: 18,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your User ID',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.secondaryText,
                                  ),
                        ),
                        Text(
                          userCode,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: userCode));
                      if (context.mounted) {
                        EvolioToast.show(context, 'Copied ID: $userCode');
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 15),
                    label: const Text('Copy'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (pendingInvites.isNotEmpty) ...[
            ...pendingInvites.map(
              (inv) => _PendingInviteBanner(
                invite: inv,
                busy: _respondingIds.contains(inv.id),
                onAccept: () => _respondInvite(inv, accept: true),
                onDecline: () => _respondInvite(inv, accept: false),
              ),
            ),
            const SizedBox(height: 12),
          ],
          PrimaryButton(
            label: 'Create Group',
            icon: LucideIcons.plus,
            onPressed: _openCreateGroupSheet,
          ),
          const SizedBox(height: 16),
          groupsAsync.when(
            skipLoadingOnReload: true,
            skipLoadingOnRefresh: true,
            loading: () => const LoadingSkeleton(itemCount: 3),
            error: (err, _) => ErrorState(
              message: err is AppException
                  ? err.message
                  : 'Unable to load groups.',
              onRetry: () => ref.read(evoGroupsProvider.notifier).refresh(),
            ),
            data: (groups) {
              if (groups.isEmpty) {
                return const EmptyState(
                  icon: LucideIcons.users,
                  title: 'No groups yet',
                  description:
                      'Create a group and add friends using their alphanumeric User ID to track daily steps together.',
                );
              }

              return Column(
                children: groups.map((g) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => EvoPaceGroupDetailScreen(
                                groupId: g.id,
                                initialName: g.name,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            children: [
                              if (g.myRank != null && g.myRank! <= 3)
                                PodiumMedalBadge(rank: g.myRank!, size: 38)
                              else
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: colors.elevatedSurface,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    LucideIcons.users,
                                    size: 18,
                                    color: colors.secondaryText,
                                  ),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            g.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                    fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        if (g.isOwner) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: colors.accent
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'OWNER',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: colors.isDark
                                                        ? colors.accent
                                                        : colors.primaryText,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${g.membersCount} ${g.membersCount == 1 ? 'member' : 'members'} · Today ${StridioFormat.steps(g.myTodaySteps)} steps',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: colors.secondaryText),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                LucideIcons.chevronRight,
                                size: 18,
                                color: colors.secondaryText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PendingInviteBanner extends StatelessWidget {
  const _PendingInviteBanner({
    required this.invite,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
  });

  final EvoGroupPendingInvite invite;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar(
                contentPath: invite.inviterMediaContentPath,
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invite to ${invite.groupName}',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'From ${invite.inviterName}${invite.inviterCode != null ? ' (${invite.inviterCode})' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Decline',
                  height: 40,
                  onPressed: busy ? null : onDecline,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Accept',
                  height: 40,
                  isLoading: busy,
                  onPressed: busy ? null : onAccept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateGroupSheet extends ConsumerStatefulWidget {
  const _CreateGroupSheet();

  @override
  ConsumerState<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends ConsumerState<_CreateGroupSheet> {
  final _nameCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Enter at least 2 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created =
          await ref.read(evoGroupsProvider.notifier).createGroup(name);
      if (mounted) Navigator.of(context).pop(created);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to create group.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Create Group',
      maxHeightFactor: 0.45,
      stickyFooter: PrimaryButton(
        label: 'Create Group',
        isLoading: _saving,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _nameCtrl,
            label: 'Group Name',
            hint: 'Morning Walkers',
            autofocus: true,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            FieldError(message: _error!),
          ],
        ],
      ),
    );
  }
}

class EvoPaceGroupDetailScreen extends ConsumerWidget {
  const EvoPaceGroupDetailScreen({
    super.key,
    required this.groupId,
    required this.initialName,
  });

  final String groupId;
  final String initialName;

  Future<void> _openInviteSheet(BuildContext context, String groupId) async {
    await AppBottomSheet.show<void>(
      context: context,
      builder: (_) => _InviteMemberSheet(groupId: groupId),
    );
  }

  Future<void> _confirmLeaveOrDelete(
    BuildContext context,
    WidgetRef ref, {
    required bool isOwner,
    required String groupName,
    required String currentUserId,
  }) async {
    if (currentUserId.isEmpty) return;
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: isOwner ? 'Delete group?' : 'Leave group?',
        message: isOwner
            ? 'Deleting "$groupName" removes all members and leaderboard data.'
            : 'Leave "$groupName"? You can rejoin only if invited again.',
        confirmLabel: isOwner ? 'Delete Group' : 'Leave Group',
        onConfirm: () async {
          try {
            await ref.read(evoGroupsControllerProvider).removeOrLeave(
                  groupId: groupId,
                  memberId: currentUserId,
                );
            if (ctx.mounted) Navigator.of(ctx).pop();
            if (context.mounted) Navigator.of(context).pop();
          } on AppException catch (e) {
            if (ctx.mounted) EvolioToast.error(ctx, e.message);
          } catch (_) {
            if (ctx.mounted) {
              EvolioToast.error(
                ctx,
                isOwner ? 'Unable to delete group.' : 'Unable to leave group.',
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _confirmRemoveMember(
    BuildContext context,
    WidgetRef ref,
    EvoGroupMemberRank member,
  ) async {
    await AppBottomSheet.show<void>(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Remove ${member.fullName}?',
        message: 'Remove this member from the group leaderboard?',
        confirmLabel: 'Remove',
        onConfirm: () async {
          try {
            await ref.read(evoGroupsControllerProvider).removeOrLeave(
                  groupId: groupId,
                  memberId: member.userId,
                );
            if (ctx.mounted) Navigator.of(ctx).pop();
          } on AppException catch (e) {
            if (ctx.mounted) EvolioToast.error(ctx, e.message);
          } catch (_) {
            if (ctx.mounted) EvolioToast.error(ctx, 'Unable to remove member.');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final detailAsync = ref.watch(evoGroupDetailProvider(groupId));
    final currentUserId = ref.watch(userProvider)?.id ?? '';
    final detailData = detailAsync.valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: detailData?.name ?? initialName,
              onBack: () => Navigator.of(context).pop(),
              trailing: detailData == null
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (detailData.isOwner) ...[
                          AppIconButton(
                            icon: LucideIcons.userPlus,
                            semanticLabel: 'Add member',
                            backgroundColor: colors.accent,
                            iconColor: colors.accentText,
                            size: 38,
                            iconSize: 18,
                            onPressed: () => _openInviteSheet(context, groupId),
                          ),
                          const SizedBox(width: 8),
                        ],
                        AppIconButton(
                          icon: detailData.isOwner
                              ? LucideIcons.trash2
                              : LucideIcons.logOut,
                          semanticLabel: detailData.isOwner
                              ? 'Delete group'
                              : 'Leave group',
                          iconColor: colors.failure,
                          size: 38,
                          iconSize: 18,
                          onPressed: () => _confirmLeaveOrDelete(
                            context,
                            ref,
                            isOwner: detailData.isOwner,
                            groupName: detailData.name,
                            currentUserId: currentUserId,
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: detailAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: LoadingSkeleton(itemCount: 4),
                ),
                error: (err, _) => ErrorState(
                  message: err is AppException
                      ? err.message
                      : 'Unable to load group leaderboard.',
                  onRetry: () =>
                      ref.invalidate(evoGroupDetailProvider(groupId)),
                ),
                data: (detail) {
                  final topThree = detail.leaderboard
                      .where((m) => m.rank != null && m.rank! <= 3)
                      .toList();
                  final rankedMembers = detail.leaderboard;

                  return RefreshIndicator(
                    color: colors.accent,
                    onRefresh: () async {
                      ref.invalidate(evoGroupDetailProvider(groupId));
                    },
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                      children: [
                        // Olympic-style Top 3 Podium
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
                          decoration: BoxDecoration(
                            color: colors.progressCard,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'TODAY\'S LEADERS',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.progressCardText
                                              .withValues(alpha: 0.65),
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  Text(
                                    '${detail.membersCount} ${detail.membersCount == 1 ? 'member' : 'members'}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.accent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _OlympicPodiumRow(topThree: topThree),
                            ],
                          ),
                        ),
                        if (rankedMembers.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'LEADERBOARD',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: colors.secondaryText,
                                      letterSpacing: 0.9,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              Text(
                                '${rankedMembers.length} ${rankedMembers.length == 1 ? 'runner' : 'runners'}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: colors.mutedText),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...rankedMembers.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final m = entry.value;
                            final pos = m.rank ?? (idx + 1);
                            final isTop3 = pos <= 3;
                            final isMe = m.userId == currentUserId;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isMe
                                      ? colors.accent.withValues(alpha: 0.55)
                                      : colors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 30,
                                    child: Center(
                                      child: isTop3
                                          ? PodiumMedalBadge(
                                              rank: pos,
                                              size: 28,
                                            )
                                          : Text(
                                              '#$pos',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelMedium
                                                  ?.copyWith(
                                                    color: colors.secondaryText,
                                                    fontWeight: FontWeight.w800,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures()
                                                    ],
                                                  ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AppAvatar(
                                    contentPath: m.profileMediaContentPath,
                                    size: 38,
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isMe
                                              ? '${m.fullName} (You)'
                                              : m.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          '${StridioFormat.distanceKm(m.todayDistanceMeters)} km today',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: colors.secondaryText,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${StridioFormat.steps(m.todaySteps)} steps',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                  ),
                                  if (detail.isOwner &&
                                      m.userId != currentUserId) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      tooltip: 'Remove member',
                                      icon: Icon(
                                        LucideIcons.userMinus,
                                        size: 16,
                                        color: colors.failure,
                                      ),
                                      onPressed: () => _confirmRemoveMember(
                                        context,
                                        ref,
                                        m,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ],
                        if (detail.pendingInvites.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            'PENDING INVITES',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: colors.secondaryText,
                                  letterSpacing: 0.9,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 8),
                          ...detail.pendingInvites.map(
                            (inv) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: colors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${inv.fullName}${inv.userCode != null ? ' · ${inv.userCode}' : ''}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Text(
                                    'Invited',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(color: colors.mutedText),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OlympicPodiumRow extends StatelessWidget {
  const _OlympicPodiumRow({required this.topThree});

  final List<EvoGroupMemberRank> topThree;

  @override
  Widget build(BuildContext context) {
    final first = topThree.where((m) => m.rank == 1).firstOrNull;
    final second = topThree.where((m) => m.rank == 2).firstOrNull;
    final third = topThree.where((m) => m.rank == 3).firstOrNull;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: second != null
              ? _PodiumColumn(member: second, rank: 2, blockHeight: 56)
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: first != null
              ? _PodiumColumn(member: first, rank: 1, blockHeight: 78)
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: third != null
              ? _PodiumColumn(member: third, rank: 3, blockHeight: 42)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  const _PodiumColumn({
    required this.member,
    required this.rank,
    required this.blockHeight,
  });

  final EvoGroupMemberRank member;
  final int rank;
  final double blockHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final isFirst = rank == 1;
    final firstName = member.fullName.trim().split(RegExp(r'\s+')).first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topRight,
          children: [
            AppAvatar(
              contentPath: member.profileMediaContentPath,
              size: isFirst ? 54 : 46,
            ),
            Positioned(
              right: -5,
              bottom: -4,
              child: PodiumMedalBadge(rank: rank, size: isFirst ? 30 : 26),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          firstName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.progressCardText,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          '${StridioFormat.steps(member.todaySteps)}',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: isFirst
                    ? colors.accent
                    : colors.progressCardText.withValues(alpha: 0.72),
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: blockHeight,
          decoration: BoxDecoration(
            color: isFirst
                ? colors.accent.withValues(alpha: 0.22)
                : colors.progressCardText.withValues(alpha: 0.08),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border.all(
              color: isFirst
                  ? colors.accent.withValues(alpha: 0.55)
                  : colors.progressCardText.withValues(alpha: 0.14),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '#$rank',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isFirst
                      ? colors.accent
                      : colors.progressCardText.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ],
    );
  }
}

class _InviteMemberSheet extends ConsumerStatefulWidget {
  const _InviteMemberSheet({required this.groupId});

  final String groupId;

  @override
  ConsumerState<_InviteMemberSheet> createState() => _InviteMemberSheetState();
}

class _InviteMemberSheetState extends ConsumerState<_InviteMemberSheet> {
  final _codeCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  final Set<String> _invitingUserIds = <String>{};
  List<UserLookupCandidate> _results = const [];
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim().toUpperCase();
    if (trimmed.length < 3) {
      setState(() {
        _results = const [];
        _error = null;
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      setState(() {
        _searching = true;
        _error = null;
      });
      try {
        final users =
            await ref.read(evoGroupsControllerProvider).lookupUsers(trimmed);
        if (mounted) setState(() => _results = users);
      } on AppException catch (e) {
        if (mounted) setState(() => _error = e.message);
      } catch (_) {
        if (mounted) setState(() => _error = 'Search failed.');
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Future<void> _sendInvite(UserLookupCandidate candidate) async {
    if (_invitingUserIds.contains(candidate.id)) return;
    setState(() {
      _invitingUserIds.add(candidate.id);
      _error = null;
    });
    try {
      await ref.read(evoGroupsControllerProvider).inviteMember(
            groupId: widget.groupId,
            targetUserId: candidate.id,
          );
      if (mounted) {
        EvolioToast.show(context, 'Invite sent to ${candidate.fullName}.');
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to send invite.');
    } finally {
      if (mounted) setState(() => _invitingUserIds.remove(candidate.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: 'Add Member',
      maxHeightFactor: 0.62,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _codeCtrl,
            label: 'Friend User ID',
            hint: 'e.g. EV4K9M2X',
            autofocus: true,
            onChanged: _onQueryChanged,
          ),
          const SizedBox(height: 6),
          Text(
            'Ask your friend for the User ID shown on their Settings profile.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            FieldError(message: _error!),
          ],
          const SizedBox(height: 12),
          if (_searching)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_results.isEmpty && _codeCtrl.text.trim().length >= 3)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No matching user found.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ..._results.map((candidate) {
              final busy = _invitingUserIds.contains(candidate.id);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    AppAvatar(
                      contentPath: candidate.profileMediaContentPath,
                      size: 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            candidate.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            candidate.userCode,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : () => _sendInvite(candidate),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.accentText,
                        shape: const CircleBorder(),
                      ),
                      icon: busy
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.accentText,
                              ),
                            )
                          : const Icon(LucideIcons.plus, size: 18),
                      tooltip: 'Send invite',
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
