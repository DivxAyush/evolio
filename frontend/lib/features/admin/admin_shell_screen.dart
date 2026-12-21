import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/payment_support_model.dart';
import '../../shared/providers/admin_provider.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/state_widgets.dart';
import 'admin_user_detail_screen.dart';

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({super.key});

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  int _tabIndex = 0;

  Future<void> _confirmLogout() async {
    await AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Log out of Admin?',
        message: 'Sign out of the Evolio Admin console.',
        confirmLabel: 'Logout',
        destructive: false,
        onConfirm: () async {
          await ref.read(authProvider.notifier).logout();
          if (ctx.mounted) Navigator.of(ctx).pop();
          if (mounted) context.go('/login');
        },
      ),
    );
  }

  void _cycleTheme() async {
    final current = ref.read(themeProvider);
    final next = current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await ref.read(themeProvider.notifier).setThemeMode(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final unreadCount =
        ref.watch(adminDashboardProvider).valueOrNull?.stats.unreadAlerts ?? 0;

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Admin Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'ADMIN',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.accentText,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      switch (_tabIndex) {
                        0 => 'Overview',
                        1 => 'Users',
                        2 => 'Payment Approvals',
                        _ => 'Notifications & Inbox',
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  AppIconButton(
                    icon: colors.isDark ? LucideIcons.sun : LucideIcons.moon,
                    semanticLabel: 'Toggle theme',
                    size: 38,
                    iconSize: 18,
                    onPressed: _cycleTheme,
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    icon: LucideIcons.logOut,
                    semanticLabel: 'Logout',
                    size: 38,
                    iconSize: 17,
                    iconColor: colors.failure,
                    onPressed: _confirmLogout,
                  ),
                ],
              ),
            ),

            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _AdminDashboardTab(
                    onJumpTab: (i) => setState(() => _tabIndex = i),
                  ),
                  const _AdminUsersTab(),
                  const _AdminPaymentsTab(),
                  const _AdminAlertsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colors.navigation,
              borderRadius: BorderRadius.circular(AppRadii.capsule),
              border: Border.all(
                color: colors.isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : colors.border,
              ),
              boxShadow: colors.isDark
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: const Color(0xFF4A3728).withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _AdminNavIcon(
                  icon: LucideIcons.layoutDashboard,
                  label: 'Dashboard',
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                _AdminNavIcon(
                  icon: LucideIcons.users,
                  label: 'Users',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
                _AdminNavIcon(
                  icon: LucideIcons.indianRupee,
                  label: 'Payments',
                  selected: _tabIndex == 2,
                  onTap: () => setState(() => _tabIndex = 2),
                ),
                _AdminNavIcon(
                  icon: LucideIcons.bell,
                  label: 'Inbox',
                  badgeCount: unreadCount,
                  selected: _tabIndex == 3,
                  onTap: () => setState(() => _tabIndex = 3),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _AdminNavIcon extends StatelessWidget {
  const _AdminNavIcon({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? colors.accent : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 20,
                color: selected
                    ? colors.accentText
                    : (colors.isDark ? colors.mutedText : colors.secondaryText),
              ),
            ),
            if (badgeCount > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.failure,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdminDashboardTab extends ConsumerWidget {
  const _AdminDashboardTab({required this.onJumpTab});

  final ValueChanged<int> onJumpTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(adminDashboardProvider);

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () => ref.read(adminActionsProvider).refreshAll(),
      child: dashAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(18),
          child: LoadingSkeleton(itemCount: 4),
        ),
        error: (err, _) => ErrorState(
          message:
              err is AppException ? err.message : 'Unable to load dashboard.',
          onRetry: () => ref.read(adminDashboardProvider.notifier).refresh(),
        ),
        data: (dash) {
          final s = dash.stats;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 110),
            children: [
              // Revenue & Pro summary hero
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colors.progressCard,
                  borderRadius: BorderRadius.circular(22),
                  border: colors.isDark ? null : Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EVOLIO CONTROL CENTER',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.progressCardText
                                .withValues(alpha: 0.65),
                            letterSpacing: 0.8,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '₹${s.totalApprovedRevenueInr}',
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(
                                color: colors.accent,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${s.approvedPaymentsCount} approved payments',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.progressCardText
                                        .withValues(alpha: 0.72),
                                  ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2x2 KPI Grid
              Row(
                children: [
                  Expanded(
                    child: _AdminStatTile(
                      label: 'Total Users',
                      value: '${s.totalUsers}',
                      subtitle: '${s.freeUsers} Free · ${s.proUsers} Pro',
                      icon: LucideIcons.users,
                      onTap: () => onJumpTab(1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminStatTile(
                      label: 'Active Pro',
                      value: '${s.proUsers}',
                      subtitle: '₹1/mo members',
                      icon: LucideIcons.crown,
                      highlight: true,
                      onTap: () => onJumpTab(1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _AdminStatTile(
                      label: 'Pending Payments',
                      value: '${s.pendingPayments}',
                      subtitle: 'Tap to Go Pro / Reject',
                      icon: LucideIcons.clock,
                      onTap: () => onJumpTab(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminStatTile(
                      label: 'Alerts & Inbox',
                      value: '${s.unreadAlerts}',
                      subtitle:
                          '${s.newSignupsCount} new users · ${s.openMessages} msgs',
                      icon: LucideIcons.messageSquare,
                      onTap: () => onJumpTab(3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Pending Payment Requests',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (dash.recentPendingPayments.isNotEmpty)
                    TextButton(
                      onPressed: () => onJumpTab(2),
                      child: const Text('See all'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (dash.recentPendingPayments.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'No pending payment verifications right now.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                ...dash.recentPendingPayments.map(
                  (p) => _PaymentRequestCard(payment: p),
                ),

              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Support Messages',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (dash.recentSupportMessages.isNotEmpty)
                    TextButton(
                      onPressed: () => onJumpTab(3),
                      child: const Text('See all'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (dash.recentSupportMessages.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'No open user messages right now.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else
                ...dash.recentSupportMessages.map(
                  (m) => _SupportMessageAdminCard(message: m),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AdminStatTile extends StatelessWidget {
  const _AdminStatTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlight
                  ? colors.accent.withValues(alpha: 0.5)
                  : colors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Icon(
                    icon,
                    size: 16,
                    color: highlight
                        ? (colors.isDark ? colors.accent : colors.success)
                        : colors.secondaryText,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.mutedText,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminUsersTab extends ConsumerStatefulWidget {
  const _AdminUsersTab();

  @override
  ConsumerState<_AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<_AdminUsersTab> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _togglePro(AdminUserModel user, bool grant) async {
    final confirmed = await confirmAdminProAction(
      context,
      title: !grant
          ? 'Revoke Evolio Pro?'
          : user.isPro
              ? 'Extend Evolio Pro (+30 days)?'
              : 'Give Free Pro (30 days)?',
      message: !grant
          ? 'Remove Pro membership from ${user.fullName} (${user.email})?'
          : user.isPro
              ? 'Extend Pro membership for ${user.fullName} by 30 more days?'
              : 'Grant 30 days free Evolio Pro to ${user.fullName} (${user.email})?',
      confirmLabel: !grant
          ? 'Revoke Pro'
          : user.isPro
              ? 'Confirm Extend'
              : 'Give Free Pro',
      destructive: !grant,
    );
    if (!confirmed || !mounted) return;

    try {
      await ref.read(adminActionsProvider).toggleUserPro(
            userId: user.id,
            grant: grant,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !grant
                ? 'Revoked Pro for ${user.fullName}'
                : user.isPro
                    ? 'Extended Pro by 30 days for ${user.fullName}'
                    : 'Granted 30-day free Pro to ${user.fullName}',
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final filter = ref.watch(adminUserFilterProvider);
    final usersAsync = ref.watch(adminUsersProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by name or email...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 16),
                          onPressed: () {
                            _searchCtrl.clear();
                            ref.read(adminUserSearchProvider.notifier).state =
                                '';
                          },
                        )
                      : null,
                ),
                onChanged: (v) {
                  setState(() {});
                  ref.read(adminUserSearchProvider.notifier).state = v;
                },
              ),
              const SizedBox(height: 10),
              FilterChips<String>(
                options: const ['ALL', 'PRO', 'FREE'],
                selected: filter,
                labelBuilder: (f) => switch (f) {
                  'PRO' => 'Pro Users',
                  'FREE' => 'Free Users',
                  _ => 'All Users',
                },
                onSelected: (f) =>
                    ref.read(adminUserFilterProvider.notifier).state = f,
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: colors.accent,
            onRefresh: () => ref.read(adminUsersProvider.notifier).refresh(),
            child: usersAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(18),
                child: LoadingSkeleton(itemCount: 4),
              ),
              error: (err, _) => ErrorState(
                message: err is AppException
                    ? err.message
                    : 'Unable to load users.',
                onRetry: () => ref.read(adminUsersProvider.notifier).refresh(),
              ),
              data: (users) {
                if (users.isEmpty) {
                  return const EmptyState(
                    icon: LucideIcons.users,
                    title: 'No users found',
                    description: 'Registered user accounts will appear here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final u = users[index];
                    final expiryStr = u.proExpiresAt != null
                        ? DateFormat('dd MMM yyyy')
                            .format(u.proExpiresAt!.toLocal())
                        : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          onTap: () => context.push('/admin/users/${u.id}'),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: u.isPro
                                    ? colors.accent.withValues(alpha: 0.55)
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
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: u.isPro
                                            ? colors.accent
                                            : colors.neutralCalendar,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        u.isPro ? 'PRO' : 'FREE',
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
                                    const SizedBox(width: 4),
                                    Icon(
                                      LucideIcons.chevronRight,
                                      size: 16,
                                      color: colors.mutedText,
                                    ),
                                  ],
                                ),
                          const SizedBox(height: 4),
                          Text(
                            'Email: ${u.email}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Password: ${u.password}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: colors.primaryText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(LucideIcons.copy, size: 14),
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Copy password',
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: u.password),
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Password copied'),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                          if (u.isPro && expiryStr != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Pro valid till $expiryStr',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: colors.isDark
                                          ? colors.accent
                                          : colors.success,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _togglePro(u, true),
                                  icon: Icon(
                                    LucideIcons.crown,
                                    size: 15,
                                    color: colors.isDark
                                        ? colors.accent
                                        : colors.success,
                                  ),
                                  label: Text(
                                    u.isPro
                                        ? 'Extend +30d'
                                        : 'Give Free Pro (30d)',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: colors.primaryText,
                                    side: BorderSide(color: colors.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              if (u.isPro) ...[
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => _togglePro(u, false),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: colors.failure,
                                    side: BorderSide(color: colors.failure),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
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
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AdminPaymentsTab extends ConsumerWidget {
  const _AdminPaymentsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final filter = ref.watch(adminPaymentFilterProvider);
    final paymentsAsync = ref.watch(adminPaymentsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: FilterChips<String>(
            options: const ['PENDING', 'APPROVED', 'REJECTED', 'ALL'],
            selected: filter,
            labelBuilder: (f) => switch (f) {
              'PENDING' => 'Pending',
              'APPROVED' => 'Approved',
              'REJECTED' => 'Rejected',
              _ => 'All',
            },
            onSelected: (f) =>
                ref.read(adminPaymentFilterProvider.notifier).state = f,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: colors.accent,
            onRefresh: () =>
                ref.read(adminPaymentsProvider.notifier).refresh(),
            child: paymentsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(18),
                child: LoadingSkeleton(itemCount: 4),
              ),
              error: (err, _) => ErrorState(
                message: err is AppException
                    ? err.message
                    : 'Unable to load payment requests.',
                onRetry: () =>
                    ref.read(adminPaymentsProvider.notifier).refresh(),
              ),
              data: (payments) {
                if (payments.isEmpty) {
                  return EmptyState(
                    icon: LucideIcons.indianRupee,
                    title: 'No $filter payments',
                    description:
                        'UPI payment requests submitted by users appear here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
                  itemCount: payments.length,
                  itemBuilder: (context, index) =>
                      _PaymentRequestCard(payment: payments[index]),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _PaymentRequestCard extends ConsumerStatefulWidget {
  const _PaymentRequestCard({required this.payment});

  final PaymentRequestModel payment;

  @override
  ConsumerState<_PaymentRequestCard> createState() =>
      _PaymentRequestCardState();
}

class _PaymentRequestCardState extends ConsumerState<_PaymentRequestCard> {
  bool _busy = false;

  Future<void> _approve() async {
    final p = widget.payment;
    final confirmed = await confirmAdminProAction(
      context,
      title: 'Approve Payment & Activate Pro?',
      message:
          'Confirm UTR ${p.utr} (₹${p.amountInr}) and activate 1-month Evolio Pro for ${p.user?.fullName ?? 'this user'}?',
      confirmLabel: 'Go Pro',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(adminActionsProvider).reviewPayment(
            paymentId: p.id,
            action: 'APPROVE',
            userId: p.userId,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pro activated (1 month) for ${p.user?.fullName ?? 'user'}!',
          ),
        ),
      );
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reasonCtrl = TextEditingController();
    final confirmed = await AppBottomSheet.show<bool>(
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
          hintText: 'e.g. UTR not found in bank statement',
          maxLength: 200,
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      reasonCtrl.dispose();
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(adminActionsProvider).reviewPayment(
            paymentId: widget.payment.id,
            action: 'REJECT',
            rejectionReason: reasonCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment request rejected.')),
      );
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      reasonCtrl.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final p = widget.payment;
    final dateStr = p.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(p.createdAt!.toLocal())
        : '';

    final statusColor = p.isApproved
        ? colors.success
        : p.isRejected
            ? colors.failure
            : const Color(0xFFD97706);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.user?.fullName ?? 'Evolio User',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (p.user?.email != null)
                      Text(
                        p.user!.email,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '₹${p.amountInr} · ${p.status}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UTR: ${p.utr}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        '${p.paymentApp} · $dateStr',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.copy, size: 15),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: p.utr));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('UTR copied: ${p.utr}')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          if (p.isRejected && p.rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Reason: ${p.rejectionReason}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: colors.failure),
            ),
          ],
          if (p.isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: 'Go Pro',
                    icon: LucideIcons.crown,
                    height: 44,
                    isLoading: _busy,
                    onPressed: _approve,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SecondaryButton(
                    label: 'Reject',
                    destructive: true,
                    height: 44,
                    isLoading: _busy,
                    onPressed: _reject,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminAlertsTab extends ConsumerWidget {
  const _AdminAlertsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final feedAsync = ref.watch(adminNotificationsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Signups, Payments & Messages',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton.icon(
                onPressed: () => ref
                    .read(adminNotificationsProvider.notifier)
                    .markAllRead(),
                icon: const Icon(LucideIcons.checkCheck, size: 15),
                label: const Text('Mark all read'),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: colors.accent,
            onRefresh: () =>
                ref.read(adminNotificationsProvider.notifier).refresh(),
            child: feedAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(18),
                child: LoadingSkeleton(itemCount: 4),
              ),
              error: (err, _) => ErrorState(
                message: err is AppException
                    ? err.message
                    : 'Unable to load notifications.',
                onRetry: () =>
                    ref.read(adminNotificationsProvider.notifier).refresh(),
              ),
              data: (feed) {
                if (feed.alerts.isEmpty) {
                  return const EmptyState(
                    icon: LucideIcons.bell,
                    title: 'All clear',
                    description:
                        'Payment requests and Contact Us messages will appear here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
                  itemCount: feed.alerts.length,
                  itemBuilder: (context, index) {
                    final item = feed.alerts[index];
                    if (item.type == 'PAYMENT_REQUEST' && item.payment != null) {
                      return _PaymentRequestCard(payment: item.payment!);
                    }
                    if (item.type == 'NEW_USER' && item.newUser != null) {
                      return _NewUserAlertCard(
                        user: item.newUser!,
                        unread: item.unread,
                      );
                    }
                    if (item.support != null) {
                      return _SupportMessageAdminCard(message: item.support!);
                    }
                    return const SizedBox.shrink();
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SupportMessageAdminCard extends ConsumerWidget {
  const _SupportMessageAdminCard({required this.message});

  final SupportMessageModel message;

  Future<void> _openReplySheet(BuildContext context, WidgetRef ref) async {
    final replyCtrl = TextEditingController(text: message.adminReply);
    String status = 'RESOLVED';

    final ok = await AppBottomSheet.show<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AppBottomSheet(
          title: 'Reply to ${message.user?.fullName ?? 'User'}',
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
              Text(
                message.subject,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                message.message,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Your Reply',
                requiredField: true,
                controller: replyCtrl,
                hintText: 'Write your reply...',
                maxLines: 3,
                maxLength: 1500,
              ),
              const SizedBox(height: 10),
              FilterChips<String>(
                options: const ['RESOLVED', 'OPEN'],
                selected: status,
                labelBuilder: (s) =>
                    s == 'RESOLVED' ? 'Mark Resolved' : 'Keep Open',
                onSelected: (s) => setModalState(() => status = s),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true && replyCtrl.text.trim().isNotEmpty) {
      await ref.read(adminActionsProvider).replySupportMessage(
            messageId: message.id,
            adminReply: replyCtrl.text,
            status: status,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reply sent to user.')),
        );
      }
    }
    replyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dateStr = message.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(message.createdAt!.toLocal())
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: message.adminRead
              ? colors.border
              : colors.accent.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.messageSquare,
                size: 16,
                color: colors.isDark ? colors.accent : colors.primaryText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message.subject,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: message.isResolved
                      ? colors.success.withValues(alpha: 0.16)
                      : const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  message.isResolved ? 'Resolved' : 'Open',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: message.isResolved
                            ? colors.success
                            : const Color(0xFFD97706),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${message.user?.fullName ?? 'User'} (${message.user?.email ?? ''}) · $dateStr',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            message.message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (message.adminReply.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Your reply: ${message.adminReply}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SecondaryButton(
            label: message.adminReply.isEmpty ? 'Reply & Resolve' : 'Edit Reply',
            icon: LucideIcons.reply,
            height: 40,
            onPressed: () => _openReplySheet(context, ref),
          ),
        ],
      ),
    );
  }
}

class _NewUserAlertCard extends StatelessWidget {
  const _NewUserAlertCard({
    required this.user,
    required this.unread,
  });

  final AdminUserModel user;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final dateStr = user.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(user.createdAt!.toLocal())
        : 'Recently';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => context.push('/admin/users/${user.id}'),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unread
                    ? colors.accent.withValues(alpha: 0.55)
                    : colors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    LucideIcons.userPlus,
                    size: 18,
                    color: colors.isDark ? colors.accent : colors.primaryText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'NEW MEMBER',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.isDark
                                        ? colors.accent
                                        : colors.success,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 9.5,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${user.email} · Joined $dateStr',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: colors.mutedText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
