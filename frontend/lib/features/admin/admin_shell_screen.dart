import 'dart:async';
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
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/evo_brand_marks.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../shared/widgets/selectors.dart';
import '../../shared/widgets/settings_widgets.dart';
import '../../shared/widgets/state_widgets.dart';
import 'admin_user_detail_screen.dart';

enum _AdminAlertTag { payments, signups, queries }

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({super.key});

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen> {
  int _tabIndex = 0;
  _AdminAlertTag _alertTag = _AdminAlertTag.payments;
  String _paymentSubFilter = 'ALL'; // ALL | PENDING | APPROVED | REJECTED
  String _signupSubFilter = 'ALL'; // ALL | NEW | DELETED
  String _querySubFilter = 'ALL'; // ALL | OPEN | RESOLVED
  bool _refreshing = false;
  DateTime? _lastBackPressAt;

  Future<void> _persistTheme(ThemeMode mode) async {
    await ref.read(themeProvider.notifier).setThemeMode(mode);
    final code = switch (mode) {
      ThemeMode.light => 'LIGHT',
      ThemeMode.system => 'SYSTEM',
      ThemeMode.dark => 'DARK',
    };
    try {
      await ref
          .read(authProvider.notifier)
          .updatePreferences({'themePreference': code});
    } catch (_) {
      // Local preference is already persisted; ignore offline/transient errors.
    }
  }

  Future<bool> _handleAdminBack() async {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    if (_tabIndex != 0) {
      setState(() => _tabIndex = 0);
      return true;
    }
    final now = DateTime.now();
    if (_lastBackPressAt != null &&
        now.difference(_lastBackPressAt!) < const Duration(seconds: 2)) {
      await SystemNavigator.pop();
      return true;
    }
    _lastBackPressAt = now;
    if (mounted) {
      EvolioToast.show(context, 'Press back again to exit');
    }
    return true;
  }

  Future<void> _refreshAll({bool showToast = false}) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(adminActionsProvider).refreshAll(silent: false);
      if (showToast && mounted) {
        EvolioToast.show(context, 'Admin console synced');
      }
    } on AppException catch (e) {
      if (mounted) EvolioToast.show(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _confirmLogout() async {
    await AppBottomSheet.show(
      context: context,
      builder: (ctx) => ConfirmationSheet(
        title: 'Exit Admin Console?',
        message: 'Sign out securely from the Evolio Admin session.',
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

  void _jumpTo({
    required int tabIndex,
    _AdminAlertTag? alertTag,
    String? paymentFilter,
    String? signupFilter,
    String? queryFilter,
  }) {
    setState(() {
      _tabIndex = tabIndex;
      if (alertTag != null) _alertTag = alertTag;
      if (paymentFilter != null) _paymentSubFilter = paymentFilter;
      if (signupFilter != null) _signupSubFilter = signupFilter;
      if (queryFilter != null) _querySubFilter = queryFilter;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final unreadCount =
        ref.watch(adminDashboardProvider).valueOrNull?.stats.unreadAlerts ?? 0;

    final tabTitles = ['Executive Overview', 'Members', 'Notifications', 'Settings'];

    final scaffold = Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Sleek Admin Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 13,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'ADMIN',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: colors.isDark
                                      ? colors.accent
                                      : colors.primaryText,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tabTitles[_tabIndex],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    _HeaderActionChip(
                      tooltip: 'Sync console',
                      onTap: () => _refreshAll(showToast: true),
                      child: _refreshing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.accent,
                              ),
                            )
                          : Icon(
                              LucideIcons.refreshCw,
                              size: 16,
                              color: colors.primaryText,
                            ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _AdminDashboardTab(
                      onJumpOverview: () => _jumpTo(tabIndex: 1),
                      onJumpAlerts: ({
                        required _AdminAlertTag tag,
                        String? paymentFilter,
                        String? signupFilter,
                        String? queryFilter,
                      }) =>
                          _jumpTo(
                        tabIndex: 2,
                        alertTag: tag,
                        paymentFilter: paymentFilter,
                        signupFilter: signupFilter,
                        queryFilter: queryFilter,
                      ),
                    ),
                    const _AdminUsersTab(),
                    _AdminAlertsTab(
                      selectedTag: _alertTag,
                      paymentSubFilter: _paymentSubFilter,
                      signupSubFilter: _signupSubFilter,
                      querySubFilter: _querySubFilter,
                      onTagChanged: (t) => setState(() => _alertTag = t),
                      onPaymentFilterChanged: (f) =>
                          setState(() => _paymentSubFilter = f),
                      onSignupFilterChanged: (f) =>
                          setState(() => _signupSubFilter = f),
                      onQueryFilterChanged: (f) =>
                          setState(() => _querySubFilter = f),
                    ),
                    _AdminSettingsTab(
                      onSelectTheme: _persistTheme,
                      onRefreshAll: () => _refreshAll(showToast: true),
                      onLogout: _confirmLogout,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Container(
                  height: 66,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: colors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: colors.isDark ? 0.45 : 0.10),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _AdminNavIcon(
                        icon: LucideIcons.layoutDashboard,
                        label: 'Overview',
                        selected: _tabIndex == 0,
                        onTap: () => setState(() => _tabIndex = 0),
                      ),
                      _AdminNavIcon(
                        icon: LucideIcons.users,
                        label: 'Members',
                        selected: _tabIndex == 1,
                        onTap: () => setState(() => _tabIndex = 1),
                      ),
                      _AdminNavIcon(
                        icon: LucideIcons.bell,
                        label: 'Alerts',
                        selected: _tabIndex == 2,
                        badgeCount: unreadCount,
                        onTap: () => setState(() => _tabIndex = 2),
                      ),
                      _AdminNavIcon(
                        icon: LucideIcons.settings,
                        label: 'Settings',
                        selected: _tabIndex == 3,
                        onTap: () => setState(() => _tabIndex = 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

    final popProtected = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleAdminBack());
        }
      },
      child: scaffold,
    );

    if (Router.maybeOf(context) != null) {
      return BackButtonListener(
        onBackButtonPressed: _handleAdminBack,
        child: popProtected,
      );
    }
    return popProtected;
  }
}

class _HeaderActionChip extends StatelessWidget {
  const _HeaderActionChip({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            alignment: Alignment.center,
            child: child,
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
    final fg = selected
        ? colors.accentText
        : colors.secondaryText;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 19, color: fg),
                  if (badgeCount > 0)
                    Positioned(
                      right: -10,
                      top: -5,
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
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 10,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 0: Executive Overview (Monthly Income + Chart + KPIs + Action Previews)
// ---------------------------------------------------------------------------

class _AdminDashboardTab extends ConsumerWidget {
  const _AdminDashboardTab({
    required this.onJumpOverview,
    required this.onJumpAlerts,
  });

  final VoidCallback onJumpOverview;
  final void Function({
    required _AdminAlertTag tag,
    String? paymentFilter,
    String? signupFilter,
    String? queryFilter,
  }) onJumpAlerts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final dashAsync = ref.watch(adminDashboardProvider);

    return RefreshIndicator(
      color: colors.accent,
      onRefresh: () => ref.read(adminActionsProvider).refreshAll(),
      child: dashAsync.when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        loading: () => const Padding(
          padding: EdgeInsets.all(18),
          child: LoadingSkeleton(itemCount: 4),
        ),
        error: (err, _) => ErrorState(
          message:
              err is AppException ? err.message : 'Unable to load dashboard.',
          onRetry: () => ref
              .read(adminDashboardProvider.notifier)
              .refresh(silent: false),
        ),
        data: (dash) {
          final stats = dash.stats;
          return ListView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 114),
            children: [
              _MonthlyIncomeHeroCard(
                stats: stats,
                history: dash.monthlyIncomeHistory,
                onTapPending: () => onJumpAlerts(
                  tag: _AdminAlertTag.payments,
                  paymentFilter: 'PENDING',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _AdminKpiTile(
                      label: 'Total Members',
                      value: '${stats.totalUsers}',
                      sublabel:
                          '${stats.proUsers} Evo Pass · ${stats.deletedUsersCount} deleted',
                      icon: LucideIcons.users,
                      accentColor: colors.accent,
                      onTap: onJumpOverview,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminKpiTile(
                      label: 'Pending Payments',
                      value: '${stats.pendingPayments}',
                      sublabel: '${stats.approvedPaymentsCount} approved',
                      icon: LucideIcons.clock,
                      accentColor: const Color(0xFFF59E0B),
                      highlight: stats.pendingPayments > 0,
                      onTap: () => onJumpAlerts(
                        tag: _AdminAlertTag.payments,
                        paymentFilter: 'PENDING',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _AdminKpiTile(
                      label: 'Open Queries',
                      value: '${stats.openMessages}',
                      sublabel: 'Member messages',
                      icon: LucideIcons.messageSquare,
                      accentColor: const Color(0xFF38BDF8),
                      highlight: stats.openMessages > 0,
                      onTap: () => onJumpAlerts(
                        tag: _AdminAlertTag.queries,
                        queryFilter: 'OPEN',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminKpiTile(
                      label: 'Unread Alerts',
                      value: '${stats.unreadAlerts}',
                      sublabel: 'Signups, pay & help',
                      icon: LucideIcons.bellRing,
                      accentColor: colors.failure,
                      highlight: stats.unreadAlerts > 0,
                      onTap: () => onJumpAlerts(
                        tag: _AdminAlertTag.signups,
                        signupFilter: 'ALL',
                      ),
                    ),
                  ),
                ],
              ),
              if (dash.recentPendingPayments.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeaderRow(
                  title: 'Pending Payment Reviews',
                  actionLabel: 'View all',
                  onTap: () => onJumpAlerts(
                    tag: _AdminAlertTag.payments,
                    paymentFilter: 'PENDING',
                  ),
                ),
                const SizedBox(height: 8),
                ...dash.recentPendingPayments
                    .take(3)
                    .map((p) => _PaymentRequestCard(payment: p)),
              ],
              if (dash.recentSupportMessages.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionHeaderRow(
                  title: 'Open Support Queries',
                  actionLabel: 'View all',
                  onTap: () => onJumpAlerts(
                    tag: _AdminAlertTag.queries,
                    queryFilter: 'OPEN',
                  ),
                ),
                const SizedBox(height: 8),
                ...dash.recentSupportMessages
                    .take(3)
                    .map((m) => _SupportMessageAdminCard(message: m)),
              ],
              if (dash.recentPendingPayments.isEmpty &&
                  dash.recentSupportMessages.isEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          LucideIcons.checkCircle2,
                          size: 20,
                          color: colors.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Queue Clear',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'No pending payments or unanswered queries right now.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _MonthlyIncomeHeroCard extends StatefulWidget {
  const _MonthlyIncomeHeroCard({
    required this.stats,
    required this.history,
    required this.onTapPending,
  });

  final AdminStatsModel stats;
  final List<MonthlyIncomePoint> history;
  final VoidCallback onTapPending;

  @override
  State<_MonthlyIncomeHeroCard> createState() => _MonthlyIncomeHeroCardState();
}

class _MonthlyIncomeHeroCardState extends State<_MonthlyIncomeHeroCard> {
  int? _selectedIdx;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final stats = widget.stats;
    final history = widget.history;

    final int idx = (_selectedIdx != null &&
            _selectedIdx! >= 0 &&
            _selectedIdx! < history.length)
        ? _selectedIdx!
        : (history.isNotEmpty ? history.length - 1 : -1);

    final selectedPoint = idx >= 0 ? history[idx] : null;
    final displayedIncome =
        selectedPoint?.incomeInr ?? stats.currentMonthIncomeInr;
    final displayedLabel =
        selectedPoint?.label ?? stats.currentMonthLabel;
    final displayedCount =
        selectedPoint?.count ?? stats.currentMonthApprovedCount;

    final delta = stats.currentMonthIncomeInr - stats.previousMonthIncomeInr;
    final deltaPositive = delta >= 0;
    final deltaText = delta == 0
        ? 'Even vs last month'
        : '${deltaPositive ? '+' : '-'}₹${delta.abs()} vs last month';

    final maxVal = history.fold<int>(
      1,
      (m, p) => p.incomeInr > m ? p.incomeInr : m,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors.isDark
              ? [
                  const Color(0xFF1A2212),
                  colors.surface,
                ]
              : [
                  const Color(0xFFF3FAE4),
                  colors.surface,
                ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.accent.withValues(alpha: colors.isDark ? 0.35 : 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.trendingUp,
                        size: 13,
                        color: colors.isDark
                            ? colors.accent
                            : colors.primaryText,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'MONTHLY INCOME · $displayedLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: colors.isDark
                                    ? colors.accent
                                    : colors.primaryText,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  'Lifetime ₹${stats.totalApprovedRevenueInr}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹$displayedIncome',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 34,
                      letterSpacing: -0.8,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '$displayedCount ${displayedCount == 1 ? 'sale' : 'sales'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (deltaPositive ? colors.success : colors.failure)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  deltaText,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: deltaPositive ? colors.success : colors.failure,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (stats.pendingPayments > 0) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onTapPending,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${stats.pendingPayments} awaiting review →',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFD97706),
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 18),
            SizedBox(
              height: 92,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(history.length, (i) {
                  final point = history[i];
                  final isSelected = i == idx;
                  final ratio = point.incomeInr <= 0
                      ? 0.08
                      : (point.incomeInr / maxVal).clamp(0.14, 1.0);
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedIdx = i),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              point.incomeInr > 0
                                  ? '₹${point.incomeInr}'
                                  : '₹0',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? colors.primaryText
                                        : colors.mutedText,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Flexible(
                              child: FractionallySizedBox(
                                heightFactor: ratio,
                                alignment: Alignment.bottomCenter,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colors.accent
                                        : colors.elevatedSurface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? colors.accent
                                          : colors.border,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              point.label.split(' ').first,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? (colors.isDark
                                            ? colors.accent
                                            : colors.primaryText)
                                        : colors.secondaryText,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminKpiTile extends StatelessWidget {
  const _AdminKpiTile({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.icon,
    required this.accentColor,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String sublabel;
  final IconData icon;
  final Color accentColor;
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
                  ? accentColor.withValues(alpha: 0.55)
                  : colors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 16,
                      color: (accentColor == colors.accent && !colors.isDark)
                          ? colors.primaryText
                          : accentColor,
                    ),
                  ),
                  Icon(
                    LucideIcons.arrowUpRight,
                    size: 14,
                    color: colors.mutedText,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.primaryText,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                sublabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.secondaryText,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeaderRow extends StatelessWidget {
  const _SectionHeaderRow({
    required this.title,
    required this.actionLabel,
    required this.onTap,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            '$actionLabel →',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.isDark ? colors.accent : colors.primaryText,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 1: Members Directory
// ---------------------------------------------------------------------------

class _AdminUsersTab extends ConsumerStatefulWidget {
  const _AdminUsersTab();

  @override
  ConsumerState<_AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<_AdminUsersTab> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  final Set<String> _revealedPasswords = {};

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _togglePro(AdminUserModel user, bool grant) async {
    final ok = await confirmAdminAction(
      context,
      title: grant
          ? (user.isPro ? 'Extend Evo Pass (+30d)?' : 'Activate Evo Pass?')
          : 'Revoke Evo Pass?',
      message: grant
          ? 'Grant or extend 1-month Evo Pass (20 AI scans/day + Evo Pace) for ${user.fullName}?'
          : 'Downgrade ${user.fullName} back to Free plan (2 AI scans/day)?',
      confirmLabel: grant ? 'Evo Pass' : 'Revoke',
      destructive: !grant,
      onConfirm: () => ref.read(adminActionsProvider).toggleUserPro(
            userId: user.id,
            grant: grant,
            durationDays: 30,
          ),
    );
    if (ok && mounted) {
      EvolioToast.show(
        context,
        grant ? 'Evo Pass activated for ${user.fullName}' : 'Evo Pass revoked',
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
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (value) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 280), () {
                    ref.read(adminUserSearchProvider.notifier).state = value;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search members by name or email...',
                  prefixIcon: const Icon(LucideIcons.search, size: 17),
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
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilterChips<String>(
                options: const ['ALL', 'PRO', 'FREE'],
                selected: filter,
                labelBuilder: (v) => switch (v) {
                  'PRO' => 'Evo Pass',
                  'FREE' => 'Free Tier',
                  _ => 'All Members',
                },
                onSelected: (v) =>
                    ref.read(adminUserFilterProvider.notifier).state = v,
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: colors.accent,
            onRefresh: () => ref.read(adminUsersProvider.notifier).refresh(),
            child: usersAsync.when(
              skipLoadingOnReload: true,
              skipLoadingOnRefresh: true,
              loading: () => const Padding(
                padding: EdgeInsets.all(18),
                child: LoadingSkeleton(itemCount: 4),
              ),
              error: (err, _) => ErrorState(
                message: err is AppException
                    ? err.message
                    : 'Unable to load members.',
                onRetry: () => ref
                    .read(adminUsersProvider.notifier)
                    .refresh(silent: false),
              ),
              data: (users) {
                if (users.isEmpty) {
                  return const EmptyState(
                    icon: LucideIcons.users,
                    title: 'No members found',
                    description: 'Try changing the search text or filter.',
                  );
                }
                return ListView.builder(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 114),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final u = users[index];
                    final expiryStr = u.proExpiresAt != null
                        ? DateFormat('dd MMM yyyy')
                            .format(u.proExpiresAt!.toLocal())
                        : null;
                    final revealed = _revealedPasswords.contains(u.id);
                    final initials = u.fullName
                        .trim()
                        .split(RegExp(r'\s+'))
                        .where((p) => p.isNotEmpty)
                        .take(2)
                        .map((p) => p[0].toUpperCase())
                        .join();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: u.isPro
                              ? colors.accent.withValues(alpha: 0.45)
                              : colors.border,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => context.push('/admin/users/${u.id}'),
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: u.isPro
                                            ? colors.accent
                                                .withValues(alpha: 0.2)
                                            : colors.elevatedSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: u.isPro
                                              ? colors.accent
                                              : colors.border,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initials.isEmpty ? 'E' : initials,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: u.isPro && colors.isDark
                                                  ? colors.accent
                                                  : colors.primaryText,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            u.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                    fontWeight: FontWeight.w700),
                                          ),
                                          Text(
                                            u.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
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
                                            : colors.elevatedSurface,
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
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.elevatedSurface,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.keyRound,
                                        size: 13,
                                        color: colors.secondaryText,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          revealed
                                              ? u.password
                                              : '•' * (u.password.isEmpty ? 6 : 8),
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
                                      GestureDetector(
                                        onTap: () => setState(() {
                                          if (revealed) {
                                            _revealedPasswords.remove(u.id);
                                          } else {
                                            _revealedPasswords.add(u.id);
                                          }
                                        }),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          child: Icon(
                                            revealed
                                                ? LucideIcons.eyeOff
                                                : LucideIcons.eye,
                                            size: 14,
                                            color: colors.secondaryText,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () async {
                                          await Clipboard.setData(
                                            ClipboardData(text: u.password),
                                          );
                                          if (context.mounted) {
                                            EvolioToast.show(
                                              context,
                                              'Credential copied',
                                            );
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 2,
                                          ),
                                          child: Icon(
                                            LucideIcons.copy,
                                            size: 14,
                                            color: colors.secondaryText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (u.isPro && expiryStr != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Evo Pass active till $expiryStr',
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
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _togglePro(u, true),
                                        icon: EvoPassLogo(
                                          size: 15,
                                          color: colors.isDark
                                              ? colors.accent
                                              : colors.success,
                                        ),
                                        label: Text(
                                          u.isPro ? 'Extend 30d' : 'Grant Pro',
                                        ),
                                      ),
                                    ),
                                    if (u.isPro) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _togglePro(u, false),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: colors.failure,
                                            side: BorderSide(
                                              color: colors.failure
                                                  .withValues(alpha: 0.4),
                                            ),
                                          ),
                                          child: const Text('Revoke Pro'),
                                        ),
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

// ---------------------------------------------------------------------------
// TAB 2: Unified Notifications Inbox (Tags: Payments | Signups | Queries)
// ---------------------------------------------------------------------------

class _AdminAlertsTab extends ConsumerWidget {
  const _AdminAlertsTab({
    required this.selectedTag,
    required this.paymentSubFilter,
    required this.signupSubFilter,
    required this.querySubFilter,
    required this.onTagChanged,
    required this.onPaymentFilterChanged,
    required this.onSignupFilterChanged,
    required this.onQueryFilterChanged,
  });

  final _AdminAlertTag selectedTag;
  final String paymentSubFilter;
  final String signupSubFilter;
  final String querySubFilter;
  final ValueChanged<_AdminAlertTag> onTagChanged;
  final ValueChanged<String> onPaymentFilterChanged;
  final ValueChanged<String> onSignupFilterChanged;
  final ValueChanged<String> onQueryFilterChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final feedAsync = ref.watch(adminNotificationsProvider);

    final alerts = feedAsync.valueOrNull?.alerts ?? const <AdminAlertItem>[];
    final paymentItems = alerts
        .where((a) => a.type == 'PAYMENT_REQUEST' && a.payment != null)
        .toList();
    final signupItems = alerts
        .where((a) =>
            (a.type == 'NEW_USER' && a.newUser != null) ||
            (a.type == 'DELETED_USER' && a.deletedUser != null))
        .toList();
    final queryItems = alerts
        .where((a) => a.type == 'SUPPORT_MESSAGE' && a.support != null)
        .toList();

    final pendingPayCount =
        paymentItems.where((a) => a.payment!.isPending).length;
    final unreadSignupCount = signupItems.where((a) => a.unread).length;
    final openQueryCount =
        queryItems.where((a) => !a.support!.isResolved).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 3 Tag Bar (Payments | Signups | Queries)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    _TagSegment(
                      label: 'Payments',
                      icon: LucideIcons.indianRupee,
                      badge: pendingPayCount,
                      selected: selectedTag == _AdminAlertTag.payments,
                      onTap: () => onTagChanged(_AdminAlertTag.payments),
                    ),
                    _TagSegment(
                      label: 'Signups',
                      icon: LucideIcons.userPlus,
                      badge: unreadSignupCount,
                      selected: selectedTag == _AdminAlertTag.signups,
                      onTap: () => onTagChanged(_AdminAlertTag.signups),
                    ),
                    _TagSegment(
                      label: 'Queries',
                      icon: LucideIcons.messageSquare,
                      badge: openQueryCount,
                      selected: selectedTag == _AdminAlertTag.queries,
                      onTap: () => onTagChanged(_AdminAlertTag.queries),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Tag-specific sub-filters + Mark Read
              Row(
                children: [
                  Expanded(
                    child: switch (selectedTag) {
                      _AdminAlertTag.payments => FilterChips<String>(
                          options: const [
                            'ALL',
                            'PENDING',
                            'APPROVED',
                            'REJECTED',
                          ],
                          selected: paymentSubFilter,
                          labelBuilder: (v) => switch (v) {
                            'PENDING' => 'Pending',
                            'APPROVED' => 'Success',
                            'REJECTED' => 'Rejected',
                            _ => 'All',
                          },
                          onSelected: onPaymentFilterChanged,
                        ),
                      _AdminAlertTag.signups => FilterChips<String>(
                          options: const ['ALL', 'NEW', 'DELETED'],
                          selected: signupSubFilter,
                          labelBuilder: (v) => switch (v) {
                            'NEW' => 'New Signups',
                            'DELETED' => 'Deleted',
                            _ => 'All Accounts',
                          },
                          onSelected: onSignupFilterChanged,
                        ),
                      _AdminAlertTag.queries => FilterChips<String>(
                          options: const ['ALL', 'OPEN', 'RESOLVED'],
                          selected: querySubFilter,
                          labelBuilder: (v) => switch (v) {
                            'OPEN' => 'Open',
                            'RESOLVED' => 'Resolved',
                            _ => 'All',
                          },
                          onSelected: onQueryFilterChanged,
                        ),
                    },
                  ),
                  TextButton.icon(
                    onPressed: () => ref
                        .read(adminNotificationsProvider.notifier)
                        .markAllRead(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(LucideIcons.checkCheck, size: 14),
                    label: const Text('Read all'),
                  ),
                ],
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
              skipLoadingOnReload: true,
              skipLoadingOnRefresh: true,
              loading: () => const Padding(
                padding: EdgeInsets.all(18),
                child: LoadingSkeleton(itemCount: 4),
              ),
              error: (err, _) => ErrorState(
                message: err is AppException
                    ? err.message
                    : 'Unable to load notifications.',
                onRetry: () => ref
                    .read(adminNotificationsProvider.notifier)
                    .refresh(silent: false),
              ),
              data: (_) {
                final filtered = switch (selectedTag) {
                  _AdminAlertTag.payments => paymentItems.where((item) {
                      final status = item.payment!.status.toUpperCase();
                      if (paymentSubFilter == 'ALL') return true;
                      return status == paymentSubFilter;
                    }).toList(),
                  _AdminAlertTag.signups => signupItems.where((item) {
                      if (signupSubFilter == 'NEW') {
                        return item.type == 'NEW_USER';
                      }
                      if (signupSubFilter == 'DELETED') {
                        return item.type == 'DELETED_USER';
                      }
                      return true;
                    }).toList(),
                  _AdminAlertTag.queries => queryItems.where((item) {
                      final resolved = item.support!.isResolved;
                      if (querySubFilter == 'OPEN') return !resolved;
                      if (querySubFilter == 'RESOLVED') return resolved;
                      return true;
                    }).toList(),
                };

                if (filtered.isEmpty) {
                  return ListView(
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(18, 24, 18, 114),
                    children: [
                      EmptyState(
                        icon: switch (selectedTag) {
                          _AdminAlertTag.payments => LucideIcons.indianRupee,
                          _AdminAlertTag.signups => LucideIcons.userPlus,
                          _AdminAlertTag.queries => LucideIcons.messageSquare,
                        },
                        title: switch (selectedTag) {
                          _AdminAlertTag.payments => 'No matching payments',
                          _AdminAlertTag.signups => 'No matching account events',
                          _AdminAlertTag.queries => 'No matching queries',
                        },
                        description:
                            'Try switching the filter chip above or pull down to sync.',
                      ),
                    ],
                  );
                }

                return ListView.builder(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 114),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    if (item.type == 'PAYMENT_REQUEST' && item.payment != null) {
                      return _PaymentRequestCard(payment: item.payment!);
                    }
                    if (item.type == 'NEW_USER' && item.newUser != null) {
                      return _NewUserAlertCard(
                        user: item.newUser!,
                        unread: item.unread,
                      );
                    }
                    if (item.type == 'DELETED_USER' &&
                        item.deletedUser != null) {
                      return _DeletedUserAlertCard(
                        deletedUser: item.deletedUser!,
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

class _TagSegment extends StatelessWidget {
  const _TagSegment({
    required this.label,
    required this.icon,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final fg = selected ? colors.accentText : colors.secondaryText;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.accentText.withValues(alpha: 0.16)
                        : colors.failure,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badge',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? colors.accentText : Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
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
  Future<void> _approve() async {
    final p = widget.payment;
    final ok = await confirmAdminAction(
      context,
      title: 'Approve Payment & Activate Evo Pass?',
      message:
          'Confirm UTR ${p.utr} (₹${p.amountInr}) and activate 1-month Evo Pass for ${p.user?.fullName ?? 'this user'}?',
      confirmLabel: 'Evo Pass',
      onConfirm: () => ref.read(adminActionsProvider).reviewPayment(
            paymentId: p.id,
            action: 'APPROVE',
            userId: p.userId,
          ),
    );
    if (ok && mounted) {
      EvolioToast.show(
        context,
        'Pro activated (1 month) for ${p.user?.fullName ?? 'user'}!',
      );
    }
  }

  Future<void> _reject() async {
    final p = widget.payment;
    final ok = await showAdminRejectPaymentSheet(
      context,
      onSubmit: (reason) => ref.read(adminActionsProvider).reviewPayment(
            paymentId: p.id,
            action: 'REJECT',
            rejectionReason: reason,
            userId: p.userId,
          ),
    );
    if (ok && mounted) {
      EvolioToast.show(context, 'Payment request rejected.');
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
        border: Border.all(
          color: p.isPending
              ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
              : colors.border,
        ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
                      EvolioToast.show(context, 'UTR copied: ${p.utr}');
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
                    label: 'Evo Pass',
                    customIcon: EvoPassLogo(
                      size: 18,
                      color: colors.accentText,
                    ),
                    height: 44,
                    onPressed: _approve,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SecondaryButton(
                    label: 'Reject',
                    destructive: true,
                    height: 44,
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

class _SupportMessageAdminCard extends ConsumerWidget {
  const _SupportMessageAdminCard({required this.message});

  final SupportMessageModel message;

  Future<void> _openReplySheet(BuildContext context, WidgetRef ref) async {
    final ok = await showAdminReplySupportSheet(
      context,
      message: message,
      onSubmit: (reply, status) =>
          ref.read(adminActionsProvider).replySupportMessage(
                messageId: message.id,
                adminReply: reply,
                status: status,
                userId: message.userId,
              ),
    );
    if (ok && context.mounted) {
      EvolioToast.show(context, 'Reply sent to user.');
    }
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
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.primaryText,
                    ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: SecondaryButton(
              label:
                  message.adminReply.isEmpty ? 'Reply' : 'Update Reply',
              height: 40,
              onPressed: () => _openReplySheet(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewUserAlertCard extends StatelessWidget {
  const _NewUserAlertCard({required this.user, required this.unread});

  final AdminUserModel user;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final dateStr = user.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(user.createdAt!.toLocal())
        : '';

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
                              'NEW SIGNUP',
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

class _DeletedUserAlertCard extends StatelessWidget {
  const _DeletedUserAlertCard({
    required this.deletedUser,
    required this.unread,
  });

  final AdminDeletedUserModel deletedUser;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final dateStr = deletedUser.deletedAt != null
        ? DateFormat('dd MMM, hh:mm a')
            .format(deletedUser.deletedAt!.toLocal())
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unread
              ? colors.failure.withValues(alpha: 0.55)
              : colors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.failure.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              LucideIcons.userMinus,
              size: 18,
              color: colors.failure,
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
                        deletedUser.fullName,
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
                        color: colors.failure.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        deletedUser.isSelfDeleted
                            ? 'SELF DELETED'
                            : 'ADMIN DELETED',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(
                              color: colors.failure,
                              fontWeight: FontWeight.w800,
                              fontSize: 9.5,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${deletedUser.email}${dateStr.isNotEmpty ? ' · Removed $dateStr' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 3: Admin Settings & Security Page
// ---------------------------------------------------------------------------

class _AdminSettingsTab extends ConsumerWidget {
  const _AdminSettingsTab({
    required this.onSelectTheme,
    required this.onRefreshAll,
    required this.onLogout,
  });

  final Future<void> Function(ThemeMode mode) onSelectTheme;
  final Future<void> Function() onRefreshAll;
  final Future<void> Function() onLogout;

  Future<void> _updatePref(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> patch,
  ) async {
    try {
      await ref.read(authProvider.notifier).updatePreferences(patch);
    } on AppException catch (e) {
      if (context.mounted) {
        EvolioToast.show(context, e.message, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final prefs = ref.watch(preferencesProvider);
    final themeMode = ref.watch(themeProvider);

    return ListView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 114),
      children: [
        // Admin Identity & Security Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  LucideIcons.shieldCheck,
                  size: 24,
                  color: colors.isDark ? colors.accent : colors.primaryText,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'Evolio Admin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? 'Admin Operator',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.success.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.lock,
                            size: 11,
                            color: colors.success,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Role: ${user?.role ?? 'ADMIN'} · Protected JWT',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: colors.success,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'APPEARANCE',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.secondaryText,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        ThemeSelector(
          currentMode: themeMode,
          onSelect: (mode) => onSelectTheme(mode),
        ),
        const SizedBox(height: 20),
        Text(
          'NOTIFICATIONS & ALERTS',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.secondaryText,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        SettingsGroupCard(
          children: [
            SettingsRow(
              icon: LucideIcons.bell,
              title: 'Admin Notifications',
              subtitle: 'Show alerts for signups, UPI payments & queries',
              trailingWidget: Switch.adaptive(
                value: prefs.notificationsEnabled,
                activeThumbColor: colors.accent,
                onChanged: (v) =>
                    _updatePref(context, ref, {'notificationsEnabled': v}),
              ),
            ),
            SettingsRow(
              icon: LucideIcons.volume2,
              title: 'Alert Sound',
              subtitle: 'Play tone on incoming console reminders',
              trailingWidget: Switch.adaptive(
                value: prefs.soundEnabled,
                activeThumbColor: colors.accent,
                onChanged: (v) =>
                    _updatePref(context, ref, {'soundEnabled': v}),
              ),
            ),
            SettingsRow(
              icon: LucideIcons.vibrate,
              title: 'Haptic Vibration',
              subtitle: 'Vibrate when alert notifications trigger',
              trailingWidget: Switch.adaptive(
                value: prefs.vibrationEnabled,
                activeThumbColor: colors.accent,
                onChanged: (v) =>
                    _updatePref(context, ref, {'vibrationEnabled': v}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'CONSOLE & SESSION',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.secondaryText,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        SettingsGroupCard(
          children: [
            SettingsRow(
              icon: LucideIcons.refreshCw,
              title: 'Refresh Admin Data',
              subtitle: 'Re-sync income, members, payments and queries',
              onTap: onRefreshAll,
            ),
            SettingsRow(
              icon: LucideIcons.logOut,
              title: 'Exit Admin Console',
              subtitle: 'Sign out cleanly and clear local admin session',
              destructive: true,
              onTap: onLogout,
            ),
          ],
        ),
      ],
    );
  }
}
