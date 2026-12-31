import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/errors/app_exception.dart';
import '../../core/services/native_platform_service.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/models/payment_support_model.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/membership_provider.dart';
import '../../shared/widgets/app_bottom_sheet.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evo_brand_marks.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../evopace/evopace_badges.dart';
import '../../evopace/evopace_logo.dart';

class MembershipScreen extends ConsumerStatefulWidget {
  const MembershipScreen({super.key});

  @override
  ConsumerState<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends ConsumerState<MembershipScreen> {
  String _selectedPlanId = 'YEARLY'; // YEARLY (₹299) | MONTHLY (₹39)
  double _dragOffset = 0;
  int _carouselPage = 0;
  final PageController _carouselCtrl = PageController(viewportFraction: 0.88);

  @override
  void dispose() {
    _carouselCtrl.dispose();
    super.dispose();
  }

  void _closeSheet() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (context.canPop()) {
      context.pop();
    }
  }

  Future<void> _openLegalUrl(String url, String title) async {
    final opened = await NativePlatformService.openExternalUrl(url);
    if (!opened && mounted) {
      EvolioToast.show(context, '$title link: $url');
    }
  }

  Future<void> _refreshStatus() async {
    await ref.read(paymentStatusProvider.notifier).refresh();
    if (!mounted) return;
    final st = ref.read(paymentStatusProvider).valueOrNull;
    if (st?.isPro == true) {
      EvolioToast.show(context, 'Evo Pass is active on your account!');
    } else if (st?.latestRequest?.isPending == true) {
      EvolioToast.show(context, 'Payment is pending admin verification.');
    } else {
      EvolioToast.show(context, 'No active purchase found yet.');
    }
  }

  void _openUpiPaymentSheet(
    PaymentConfigStatus config,
    String userEmail,
  ) {
    AppBottomSheet.show<void>(
      context: context,
      builder: (_) => _UpiPaymentSheet(
        config: config,
        userEmail: userEmail,
        planId: _selectedPlanId,
      ),
    );
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final statusAsync = ref.watch(paymentStatusProvider);
    final config = statusAsync.valueOrNull ??
        PaymentConfigStatus(
          upiVpa: 'trivon@upi',
          payeeName: 'Trivon Evolio',
          amountInr: 39,
          durationDays: 30,
          yearlyAmountInr: 299,
          yearlyDurationDays: 365,
          isPro: user?.isProActive ?? false,
          proExpiresAt: user?.proExpiresAt,
        );

    final isProActive = (user?.isProActive ?? false) || config.isPro;
    final expiry = config.proExpiresAt ?? user?.proExpiresAt;
    final latestReq = config.latestRequest;
    final isPending = !isProActive && (latestReq?.isPending ?? false);

    final isYearly = _selectedPlanId == 'YEARLY';
    final selectedAmount = config.amountForPlan(_selectedPlanId);
    final selectedDays = config.durationForPlan(_selectedPlanId);
    final fullAnnualAtMonthly = config.amountInr * 12;
    final monthlyEquiv = (config.yearlyAmountInr / 12).round();

    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenH = MediaQuery.sizeOf(context).height;
    final topGap = (screenH * 0.075).clamp(topInset + 16.0, 96.0);
    final sheetBg =
        colors.isDark ? const Color(0xFF0A0B0A) : colors.background;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          GestureDetector(
            onTap: _closeSheet,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(height: topGap, width: double.infinity),
          ),
          Expanded(
            child: AnimatedContainer(
              duration: Duration(milliseconds: _dragOffset > 0 ? 0 : 200),
              curve: Curves.easeOutCubic,
              transform: Matrix4.translationValues(0, _dragOffset, 0),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 28,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Expanded(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n is OverscrollNotification &&
                            n.overscroll < 0 &&
                            n.metrics.pixels <= 0) {
                          setState(() {
                            _dragOffset =
                                (_dragOffset - n.overscroll).clamp(0.0, 360.0);
                          });
                          return true;
                        }
                        if (n is ScrollEndNotification && _dragOffset > 0) {
                          if (_dragOffset > 85) {
                            _closeSheet();
                          } else {
                            setState(() => _dragOffset = 0);
                          }
                        }
                        return false;
                      },
                      child: Listener(
                        onPointerUp: (_) {
                          if (_dragOffset > 85) {
                            _closeSheet();
                          } else if (_dragOffset > 0) {
                            setState(() => _dragOffset = 0);
                          }
                        },
                        child: ListView(
                          primary: false,
                          padding: EdgeInsets.zero,
                          physics: const ClampingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          children: [
                            // 1. Curved Hero Banner (Drag down anywhere to close)
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragUpdate: (details) {
                                if (details.delta.dy > 0 || _dragOffset > 0) {
                                  setState(() {
                                    _dragOffset = (_dragOffset + details.delta.dy)
                                        .clamp(0.0, 360.0);
                                  });
                                }
                              },
                              onVerticalDragEnd: (details) {
                                final v = details.primaryVelocity ?? 0;
                                if (_dragOffset > 80 || v > 500) {
                                  _closeSheet();
                                } else if (_dragOffset > 0) {
                                  setState(() => _dragOffset = 0);
                                }
                              },
                              child: _HeroGradientBanner(
                                isProActive: isProActive,
                                validTill: expiry != null
                                    ? _formatDate(expiry)
                                    : null,
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 2. Centered Horizontal 5-Card Showcase Carousel
                            SizedBox(
                              height: 244,
                              child: PageView(
                                controller: _carouselCtrl,
                                padEnds: true,
                                onPageChanged: (idx) =>
                                    setState(() => _carouselPage = idx),
                                children: const [
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 6),
                                    child: _ShowcaseAiCard(),
                                  ),
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 6),
                                    child: _ShowcasePaceCard(),
                                  ),
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 6),
                                    child: _ShowcaseNutritionCard(),
                                  ),
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 6),
                                    child: _ShowcaseBadgesCard(),
                                  ),
                                  Padding(
                                    padding:
                                        EdgeInsets.symmetric(horizontal: 6),
                                    child: _ShowcaseFlexCard(),
                                  ),
                                ],
                              ),
                            ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          5,
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: _carouselPage == i ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _carouselPage == i
                                  ? colors.accent
                                  : colors.border,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                              // 3. Three Key Highlights Card
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Column(
                                    children: [
                                      _FeatureRow(
                                        icon: LucideIcons.infinity,
                                        title: '20 AI scans every day',
                                        subtitle:
                                            'Scan meals anytime, however busy the day. Free stops at 2.',
                                        accentColor: colors.isDark
                                            ? colors.accent
                                            : colors.success,
                                      ),
                                      Divider(
                                        height: 1,
                                        color: colors.border
                                            .withValues(alpha: 0.7),
                                      ),
                                      _FeatureRow(
                                        icon: LucideIcons.lightbulb,
                                        title: 'Every insight, anytime',
                                        subtitle:
                                            'Full Nutrition dashboard, custom macro goals, and live Evo Pace groups.',
                                        accentColor: colors.isDark
                                            ? colors.accent
                                            : colors.success,
                                      ),
                                      Divider(
                                        height: 1,
                                        color: colors.border
                                            .withValues(alpha: 0.7),
                                      ),
                                      _FeatureRow(
                                        icon: LucideIcons.archive,
                                        title: 'Cloud sync & full history',
                                        subtitle:
                                            'Every meal log, GPS run route, and habit streak backed up cleanly.',
                                        accentColor: colors.isDark
                                            ? colors.accent
                                            : colors.success,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 22),

                              // 4. Plan Selection Headline & Dual Plan Boxes
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isYearly
                                          ? 'First year of Evo Pass for ₹${config.yearlyAmountInr}'
                                          : 'Monthly Evo Pass for ₹${config.amountInr}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 20,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isYearly
                                          ? '₹$monthlyEquiv/mo equiv. vs ₹$fullAnnualAtMonthly for 12 monthly passes.'
                                          : 'Full Evo Pass access for ${config.durationDays} days. Switch anytime.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colors.secondaryText,
                                            fontSize: 13,
                                          ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _PlanOptionCard(
                                            title: 'Yearly',
                                            badgeText: config.effectiveSavingsLabel,
                                            priceText:
                                                '₹${config.yearlyAmountInr}',
                                            periodText: '/ Yearly',
                                            subtitle:
                                                '₹$monthlyEquiv/mo eq. · ${config.yearlyDurationDays} days',
                                            selected: isYearly,
                                            onTap: () => setState(
                                              () => _selectedPlanId = 'YEARLY',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _PlanOptionCard(
                                            title: 'Monthly',
                                            priceText: '₹${config.amountInr}',
                                            periodText: '/ Monthly',
                                            subtitle:
                                                '${config.durationDays} days · Manual UPI',
                                            selected: !isYearly,
                                            onTap: () => setState(
                                              () =>
                                                  _selectedPlanId = 'MONTHLY',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    if (isPending) ...[
                                      _PendingPaymentBanner(
                                        request: latestReq!,
                                        onRefresh: _refreshStatus,
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    Center(
                                      child: TextButton(
                                        onPressed: _refreshStatus,
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        child: Text(
                                          'Already paid? Check approval status',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: colors.isDark
                                                    ? colors.accent
                                                    : colors.primaryText,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Evo Pass. Monthly: ₹${config.amountInr} for ${config.durationDays} days. Yearly: ₹${config.yearlyAmountInr} for ${config.yearlyDurationDays} days${config.effectiveSavingsLabel.isNotEmpty ? ' (${config.effectiveSavingsLabel})' : ''}. One-time manual UPI transfer (no auto-debit) via GPay, PhonePe, Paytm or UPI QR.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: colors.mutedText,
                                            height: 1.45,
                                          ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        GestureDetector(
                                          onTap: () => _openLegalUrl(
                                            config.termsUrl,
                                            'Terms of Use',
                                          ),
                                          child: Text(
                                            'Terms of Use',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: colors.secondaryText,
                                                  fontWeight: FontWeight.w700,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8),
                                          child: Text(
                                            '·',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: colors.mutedText,
                                                ),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () => _openLegalUrl(
                                            config.privacyUrl,
                                            'Privacy Policy',
                                          ),
                                          child: Text(
                                            'Privacy Policy',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: colors.secondaryText,
                                                  fontWeight: FontWeight.w700,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 22),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

            // 5. Sticky Bottom CTA Bar
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                (bottomInset > 0 ? bottomInset : 14) + 2,
              ),
              decoration: BoxDecoration(
                color: sheetBg,
                border: Border(
                  top: BorderSide(
                    color: colors.border.withValues(alpha: 0.55),
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: isPending
                          ? null
                          : () => _openUpiPaymentSheet(
                                config,
                                user?.email ?? '',
                              ),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.accentText,
                        disabledBackgroundColor:
                            colors.accent.withValues(alpha: 0.45),
                        disabledForegroundColor: colors.accentText,
                        shape: const StadiumBorder(),
                        textStyle: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      child: Text(
                        isPending
                            ? 'Verification Pending...'
                            : isProActive
                                ? 'Extend Evo Pass for ₹$selectedAmount / ${isYearly ? 'Yearly' : 'Monthly'}'
                                : 'Start Evo Pass for ₹$selectedAmount / ${isYearly ? 'Yearly' : 'Monthly'}',
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '₹$selectedAmount for $selectedDays days · Instant UPI review. Everything you log stays safe either way.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.secondaryText,
                          fontSize: 11,
                          height: 1.35,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
        ],
      ),
    );
  }
}

class _HeroGradientBanner extends StatelessWidget {
  const _HeroGradientBanner({
    required this.isProActive,
    this.validTill,
  });

  final bool isProActive;
  final String? validTill;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final gradStart =
        colors.isDark ? const Color(0xFF4F8712) : const Color(0xFF6AB316);
    final gradMid =
        colors.isDark ? const Color(0xFF2B4D0A) : const Color(0xFF3E700B);
    final gradEnd =
        colors.isDark ? const Color(0xFF152507) : const Color(0xFF224206);

    return Container(
      width: double.infinity,
      height: 174,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gradStart, gradMid, gradEnd],
        ),
      ),
      child: Stack(
        children: [
          // Reference-inspired floating seal + flanking Evolio feature tiles
          Positioned(
            right: -6,
            top: -26,
            child: Transform.rotate(
              angle: 0.42,
              child: Container(
                width: 48,
                height: 170,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ),
          Positioned(
            right: 18,
            top: 26,
            child: SizedBox(
              width: 132,
              height: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const ScallopedSavingsSeal(
                    size: 74,
                    topLabel: 'SAVE',
                    headline: '30%+',
                    bottomLabel: 'EVO',
                    gradientColors: [
                      Color(0xFFFF7A18),
                      Color(0xFFE04810),
                    ],
                  ),
                  Positioned(
                    left: 2,
                    top: 2,
                    child: Transform.rotate(
                      angle: -0.14,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2227),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const EvoBiteLogo(
                          size: 22,
                          color: Color(0xFFFF7A18),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 4,
                    child: Transform.rotate(
                      angle: 0.16,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F2227),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const SmartAthleticsLogo(
                          size: 22,
                          color: EvolioColors.limeGreen,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Subtle top drag pill indicator
          Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          // Bottom-left Title & Eyebrow
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      isProActive ? 'Evo Pass Active' : 'Evo Pass',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (isProActive && validTill != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Till $validTill',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.accentText,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Everything,\nno limits.',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 31,
                        height: 1.06,
                        letterSpacing: -0.6,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseCardFrame extends StatelessWidget {
  const _ShowcaseCardFrame({
    required this.title,
    required this.subtitle,
    required this.preview,
  });

  final String title;
  final String subtitle;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 138,
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors.isDark
                    ? [
                        const Color(0xFF1F2B13),
                        colors.elevatedSurface,
                      ]
                    : [
                        const Color(0xFFF1F9DF),
                        colors.elevatedSurface,
                      ],
              ),
            ),
            child: preview,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.secondaryText,
                          fontSize: 12.2,
                          height: 1.32,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseAiCard extends StatelessWidget {
  const _ShowcaseAiCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return _ShowcaseCardFrame(
      title: 'Whole meals from one snap',
      subtitle:
          'Point your camera at any plate. Calories and protein log in seconds — 20 scans a day.',
      preview: Row(
        children: [
          Container(
            width: 82,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EvoBite AI',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 9.5,
                        color: colors.isDark ? colors.accent : colors.success,
                      ),
                ),
                const SizedBox(height: 5),
                ...List.generate(
                  3,
                  (i) => Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    height: 5,
                    width: i.isEven ? 54 : 38,
                    decoration: BoxDecoration(
                      color: colors.mutedText.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '20/day',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              LucideIcons.arrowRight,
              size: 14,
              color: colors.isDark ? colors.accent : colors.success,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                _MiniPreviewChip(
                  icon: LucideIcons.utensils,
                  label: 'Paneer',
                  value: '320 kcal',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.flame,
                  label: 'Protein',
                  value: '24g P',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.sparkles,
                  label: 'AI Scans',
                  value: '20/day',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcasePaceCard extends StatelessWidget {
  const _ShowcasePaceCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return _ShowcaseCardFrame(
      title: 'Evo Pace & squad leaderboards',
      subtitle:
          'Accurate background GPS run tracking, pace splits, friend podiums & photo flex cards.',
      preview: Row(
        children: [
          Container(
            width: 82,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.route,
                  size: 20,
                  color: colors.isDark ? colors.accent : colors.success,
                ),
                const Spacer(),
                Text(
                  '5.02 km',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                Text(
                  '5:43 /km',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.secondaryText,
                        fontSize: 10,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                _MiniPreviewChip(
                  icon: LucideIcons.trophy,
                  label: 'Squad Rank',
                  value: '#1 Today',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.timer,
                  label: 'Active Run',
                  value: '28m 41s',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.share2,
                  label: 'Flex Card',
                  value: 'Ready',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseNutritionCard extends StatelessWidget {
  const _ShowcaseNutritionCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return _ShowcaseCardFrame(
      title: 'Nutrition built for your body',
      subtitle:
          'Smart calorie & protein targets for gain or loss, plus complete day-by-day calendar logs.',
      preview: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _MiniPreviewChip(
            icon: LucideIcons.flame,
            label: 'Daily Calories',
            value: '2,150 kcal',
          ),
          const SizedBox(height: 6),
          const _MiniPreviewChip(
            icon: LucideIcons.dumbbell,
            label: 'Protein Target',
            value: '135g / day',
          ),
          const SizedBox(height: 6),
          Row(
            children: List.generate(
              7,
              (i) => Expanded(
                child: Container(
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: i < 5
                        ? colors.accent
                        : colors.surface,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: colors.border),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShowcaseBadgesCard extends StatelessWidget {
  const _ShowcaseBadgesCard();

  @override
  Widget build(BuildContext context) {
    final badges = evoBadgeCatalog.take(3).toList();
    return _ShowcaseCardFrame(
      title: '20 athletic shield badges',
      subtitle:
          'Unlock 3K, 5K, 10K, 21K, 42K, Sub-4:30 & Consistency shields automatically.',
      preview: Row(
        children: [
          for (final def in badges)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EvoShieldBadge(
                      definition: def,
                      unlocked: true,
                      size: 46,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      def.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShowcaseFlexCard extends StatelessWidget {
  const _ShowcaseFlexCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return _ShowcaseCardFrame(
      title: 'Photo flex & story recaps',
      subtitle:
          'Turn every finished GPS run into crisp transparent overlays & video recaps.',
      preview: Row(
        children: [
          Container(
            width: 86,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.accent.withValues(alpha: 0.28),
                  colors.surface,
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.camera,
                  size: 18,
                  color: colors.isDark ? colors.accent : colors.success,
                ),
                const Spacer(),
                Text(
                  '6.42 km',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                Text(
                  'Story Ready',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.secondaryText,
                        fontSize: 10,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                _MiniPreviewChip(
                  icon: LucideIcons.sparkles,
                  label: 'Glass Card',
                  value: 'Unlocked',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.film,
                  label: 'Video Loop',
                  value: 'MP4 HD',
                ),
                SizedBox(height: 5),
                _MiniPreviewChip(
                  icon: LucideIcons.share2,
                  label: 'WhatsApp',
                  value: '1-Tap',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPreviewChip extends StatelessWidget {
  const _MiniPreviewChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 12,
            color: colors.isDark ? colors.accent : colors.success,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 10.5,
                ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 19, color: accentColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
                        fontSize: 12.5,
                        height: 1.38,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanOptionCard extends StatelessWidget {
  const _PlanOptionCard({
    required this.title,
    required this.priceText,
    required this.periodText,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badgeText,
  });

  final String title;
  final String? badgeText;
  final String priceText;
  final String periodText;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final selectedBorder = colors.isDark ? colors.accent : colors.primaryText;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? (colors.isDark
                  ? colors.surface
                  : colors.accent.withValues(alpha: 0.14))
              : colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? selectedBorder : colors.border,
            width: selected ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (badgeText != null && badgeText!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.accentText,
                              fontWeight: FontWeight.w800,
                              fontSize: 9.5,
                            ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  priceText,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                        letterSpacing: -0.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    periodText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colors.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.secondaryText,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingPaymentBanner extends StatelessWidget {
  const _PendingPaymentBanner({
    required this.request,
    required this.onRefresh,
  });

  final PaymentRequestModel request;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final submittedStr = request.createdAt != null
        ? DateFormat('dd MMM, hh:mm a').format(request.createdAt!.toLocal())
        : 'Just now';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.clock,
                size: 16,
                color: Color(0xFFF59E0B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Payment Pending Review',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '₹${request.amountInr}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFD97706),
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'UTR: ${request.utr} · Via ${request.paymentApp} ($submittedStr)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Check Approval Status',
            icon: LucideIcons.refreshCw,
            height: 40,
            onPressed: onRefresh,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 240.ms);
  }
}

class _UpiPaymentSheet extends ConsumerStatefulWidget {
  const _UpiPaymentSheet({
    required this.config,
    required this.userEmail,
    required this.planId,
  });

  final PaymentConfigStatus config;
  final String userEmail;
  final String planId;

  @override
  ConsumerState<_UpiPaymentSheet> createState() => _UpiPaymentSheetState();
}

class _UpiPaymentSheetState extends ConsumerState<_UpiPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _utrCtrl = TextEditingController();
  String _selectedApp = 'GPAY';
  bool _showQr = false;
  bool _submitting = false;
  String? _error;

  static const _upiApps = [
    (
      id: 'GPAY',
      label: 'GPay',
      pkg: 'com.google.android.apps.nbu.paisa.user',
      asset: 'assets/payments/gpay.svg',
    ),
    (
      id: 'PHONEPE',
      label: 'PhonePe',
      pkg: 'com.phonepe.app',
      asset: 'assets/payments/phonepe.svg',
    ),
    (
      id: 'PAYTM',
      label: 'Paytm',
      pkg: 'net.one97.paytm',
      asset: 'assets/payments/paytm.svg',
    ),
    (
      id: 'UPI',
      label: 'Other UPI',
      pkg: null,
      asset: 'assets/payments/upi.svg',
    ),
  ];

  @override
  void dispose() {
    _utrCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchPayApp(String appId, String? packageName) async {
    setState(() {
      _selectedApp = appId;
      _error = null;
    });
    final selectedAmount = widget.config.amountForPlan(widget.planId);
    final uri = widget.config.buildUpiUri(
      userEmail: widget.userEmail,
      planId: widget.planId,
    );
    final launched = await NativePlatformService.launchUpiIntent(
      uri: uri,
      packageName: packageName,
    );
    if (!launched && mounted) {
      setState(() {
        _showQr = true;
        _error =
            'No UPI app opened directly. Scan the QR code below or copy the UPI ID to pay ₹$selectedAmount.';
      });
    }
  }

  Future<void> _submitUtr() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(paymentStatusProvider.notifier).submitUpiPayment(
            utr: _utrCtrl.text,
            paymentApp: _showQr ? 'QR' : _selectedApp,
            planId: widget.planId,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      EvolioToast.show(context, 'UTR submitted for verification');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not submit UTR. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final selectedAmount = widget.config.amountForPlan(widget.planId);
    final selectedDays = widget.config.durationForPlan(widget.planId);
    final upiUri = widget.config.buildUpiUri(
      userEmail: widget.userEmail,
      planId: widget.planId,
    );

    return AppBottomSheet(
      title: 'Pay ₹$selectedAmount via UPI ($selectedDays days)',
      maxHeightFactor: 0.88,
      stickyFooter: PrimaryButton(
        label: 'Submit UTR for Verification',
        icon: LucideIcons.circleCheck,
        isLoading: _submitting,
        onPressed: _submitUtr,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Tap an app to pay ₹$selectedAmount',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: _upiApps.map((app) {
                final selected = _selectedApp == app.id && !_showQr;
                return GestureDetector(
                  onTap: () => _launchPayApp(app.id, app.pkg),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.accent.withValues(alpha: 0.14)
                          : colors.elevatedSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? colors.accent : colors.border,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 30,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: SvgPicture.asset(
                            app.asset,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            app.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Toggle QR / Copy UPI ID
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _showQr = !_showQr),
                    icon: const Icon(LucideIcons.qrCode, size: 16),
                    label: Text(_showQr ? 'Hide QR Code' : 'Scan UPI QR'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: BorderSide(color: colors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: widget.config.upiVpa),
                      );
                      if (context.mounted) {
                        EvolioToast.show(
                          context,
                          'UPI ID copied: ${widget.config.upiVpa}',
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 16),
                    label: const Text('Copy UPI ID'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: BorderSide(color: colors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (_showQr) ...[
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: QrImageView(
                    data: upiUri,
                    version: QrVersions.auto,
                    size: 168,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'UPI ID: ${widget.config.upiVpa}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.failure.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colors.failure.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _error!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.failure),
                ),
              ),
            ],

            const SizedBox(height: 16),
            Text(
              '2. Enter 12-digit UTR / Transaction Reference ID',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: _utrCtrl,
              label: 'UTR / Reference Number',
              hint: 'e.g. 435612987412',
              suffixIcon: const Icon(LucideIcons.hash, size: 17),
              validator: (v) {
                final clean = (v ?? '').trim();
                if (clean.length < 8) {
                  return 'Enter a valid UTR / reference number (8+ chars)';
                }
                if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(clean)) {
                  return 'UTR must contain only letters and numbers';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
