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
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/app_text_fields.dart';
import '../../shared/widgets/evo_brand_marks.dart';
import '../../shared/widgets/evolio_toast.dart';
import '../../evopace/evopace_logo.dart';

class MembershipScreen extends ConsumerWidget {
  const MembershipScreen({super.key});

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  void _openUpiPaymentSheet(
    BuildContext context,
    WidgetRef ref,
    PaymentConfigStatus config,
    String userEmail,
  ) {
    AppBottomSheet.show<void>(
      context: context,
      builder: (_) => _UpiPaymentSheet(
        config: config,
        userEmail: userEmail,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;
    final user = ref.watch(userProvider);
    final statusAsync = ref.watch(paymentStatusProvider);
    final config = statusAsync.valueOrNull ??
        PaymentConfigStatus(
          upiVpa: 'trivon@upi',
          payeeName: 'Trivon Evolio',
          amountInr: 30,
          durationDays: 30,
          isPro: user?.isProActive ?? false,
          proExpiresAt: user?.proExpiresAt,
        );

    final isProActive = (user?.isProActive ?? false) || config.isPro;
    final expiry = config.proExpiresAt ?? user?.proExpiresAt;
    final latestReq = config.latestRequest;
    final isPending = !isProActive && (latestReq?.isPending ?? false);
    final isRejected = !isProActive && (latestReq?.isRejected ?? false);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: 'Evo Pass',
              onBack: () => context.pop(),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.accent,
                onRefresh: () =>
                    ref.read(paymentStatusProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                  children: [
                    // Hero Price / Active Status Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: colors.progressCard,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isProActive
                              ? colors.accent.withValues(alpha: 0.65)
                              : (colors.isDark
                                  ? colors.accent.withValues(alpha: 0.25)
                                  : colors.border),
                          width: isProActive ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    EvoPassLogo(
                                      size: 14,
                                      color: colors.accentText,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isProActive ? 'EVO PASS ACTIVE' : 'EVO PASS',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: colors.accentText,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isProActive && expiry != null) ...[
                                const Spacer(),
                                Text(
                                  'Valid till ${_formatDate(expiry)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colors.progressCardText
                                            .withValues(alpha: 0.78),
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '₹${config.amountInr}',
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(
                                      color: colors.progressCardText,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 44,
                                    ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '/ ${config.durationDays} days',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: colors.progressCardText
                                          .withValues(alpha: 0.7),
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isProActive
                                ? 'All Pro features, 20 EvoBite AI scans/day (10×), and your PRO badge are unlocked.'
                                : 'Unlock 10× EvoBite AI Scans (20/day vs 2/day), Nutrition Dashboard & Photo Flex.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: colors.progressCardText
                                      .withValues(alpha: 0.8),
                                ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),

                    if (isPending && latestReq != null) ...[
                      const SizedBox(height: 16),
                      _PendingPaymentCard(
                        request: latestReq,
                        onRefresh: () =>
                            ref.read(paymentStatusProvider.notifier).refresh(),
                      ),
                    ] else if (isRejected && latestReq != null) ...[
                      const SizedBox(height: 16),
                      _RejectedPaymentBanner(request: latestReq),
                    ],

                    const SizedBox(height: 20),
                    Text(
                      'Included in Evo Pass',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),

                    _ProFeatureTile(
                      customIcon: EvoBiteLogo(
                        size: 21,
                        color: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                      ),
                      title: 'EvoBite AI · 10× Limit',
                      subtitle:
                          '20 EvoBite AI meal scans/day (10× more than Free\'s 2/day) for instant calorie & macro estimates.',
                    ),
                    const SizedBox(height: 10),
                    const _ProFeatureTile(
                      icon: LucideIcons.flame,
                      title: 'Nutrition Dashboard',
                      subtitle:
                          'Track daily calories, macro split, manual meal logs, and Monthly Insights calendar.',
                    ),
                    const SizedBox(height: 10),
                    _ProFeatureTile(
                      customIcon: SmartAthleticsLogo(
                        size: 22,
                        color: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                      ),
                      title: 'EvoPace Photo & Video Flex',
                      subtitle:
                          'Print custom routes, stats, shoes or badges over photos & videos in high quality.',
                    ),
                    const SizedBox(height: 10),
                    const _ProFeatureTile(
                      icon: LucideIcons.monitor,
                      title: 'Web Portal Dashboard',
                      subtitle:
                          'Sign in to your personal Evolio web dashboard on desktop browsers with Evo Pass.',
                    ),
                    const SizedBox(height: 10),
                    _ProFeatureTile(
                      customIcon: EvoPassLogo(
                        size: 21,
                        color: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                      ),
                      title: 'Exclusive PRO App Icon',
                      subtitle:
                          'Your home screen launcher icon automatically upgrades with a PRO badge.',
                    ),
                    const SizedBox(height: 22),

                    if (isProActive) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.shieldCheck,
                              size: 20,
                              color: colors.isDark
                                  ? colors.accent
                                  : colors.success,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                expiry != null
                                    ? 'Your Evo Pass is active until ${_formatDate(expiry)}.'
                                    : 'Your Evo Pass is active.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (!isPending) ...[
                      PrimaryButton(
                        label:
                            'Pay ₹${config.amountInr} via UPI · Unlock Evo Pass',
                        customIcon: EvoPassLogo(
                          size: 18,
                          color: colors.accentText,
                        ),
                        onPressed: () => _openUpiPaymentSheet(
                          context,
                          ref,
                          config,
                          user?.email ?? '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.asset(
                            'assets/payments/upi.svg',
                            height: 16,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '0% Gateway Fee · Instant Admin Approval',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.secondaryText),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingPaymentCard extends StatelessWidget {
  const _PendingPaymentCard({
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Color(0xFFF59E0B),
                  shape: BoxShape.circle,
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1.25, 1.25),
                    duration: 850.ms,
                  )
                  .fade(begin: 0.55, end: 1.0),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Payment Verification Pending',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UTR / Reference: ${request.utr}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Via ${request.paymentApp} · Submitted $submittedStr',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Admin is verifying your UPI transaction. Pro activates automatically right after approval.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Check Approval Status',
            icon: LucideIcons.refreshCw,
            height: 44,
            onPressed: onRefresh,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0);
  }
}

class _RejectedPaymentBanner extends StatelessWidget {
  const _RejectedPaymentBanner({required this.request});

  final PaymentRequestModel request;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.failure.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.failure.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.circleAlert, size: 18, color: colors.failure),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Previous payment (${request.utr}) was not approved',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.failure,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (request.rejectionReason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    request.rejectionReason,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpiPaymentSheet extends ConsumerStatefulWidget {
  const _UpiPaymentSheet({
    required this.config,
    required this.userEmail,
  });

  final PaymentConfigStatus config;
  final String userEmail;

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
    final uri = widget.config.buildUpiUri(userEmail: widget.userEmail);
    final launched = await NativePlatformService.launchUpiIntent(
      uri: uri,
      packageName: packageName,
    );
    if (!launched && mounted) {
      setState(() {
        _showQr = true;
        _error =
            'No UPI app opened directly. Scan the QR code below or copy the UPI ID to pay ₹${widget.config.amountInr}.';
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
    final upiUri = widget.config.buildUpiUri(userEmail: widget.userEmail);

    return AppBottomSheet(
      title: 'Pay ₹${widget.config.amountInr} via UPI',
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
            // Step 1: Select UPI App
            Text(
              '1. Tap an app to pay ₹${widget.config.amountInr}',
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
                                .labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.primaryText,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Toggle QR + Copy UPI ID row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _showQr = !_showQr),
                    icon: Icon(
                      _showQr ? LucideIcons.chevronUp : LucideIcons.qrCode,
                      size: 16,
                    ),
                    label: Text(_showQr ? 'Hide QR' : 'Show QR Code'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primaryText,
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
                          'Copied: ${widget.config.upiVpa}',
                        );
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 15),
                    label: const Text('Copy UPI ID'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primaryText,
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
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      QrImageView(
                        data: upiUri,
                        version: QrVersions.auto,
                        size: 164,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${widget.config.upiVpa} · ₹${widget.config.amountInr}',
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 220.ms).scale(
                      begin: const Offset(0.95, 0.95),
                    ),
              ),
            ],

            const SizedBox(height: 16),
            Text(
              '2. Enter 12-digit UTR / UPI Reference ID',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            if (_error != null) ...[
              FieldError(message: _error!),
              const SizedBox(height: 10),
            ],
            AppTextField(
              label: 'UTR / Transaction Reference',
              requiredField: true,
              controller: _utrCtrl,
              hintText: 'e.g. 435612987412',
              maxLength: 30,
              textInputAction: TextInputAction.done,
              validator: (v) {
                final clean = (v ?? '').trim().toUpperCase();
                if (!RegExp(r'^[A-Z0-9]{8,30}$').hasMatch(clean)) {
                  return 'Enter valid 8–30 character alphanumeric UTR.';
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

class _ProFeatureTile extends StatelessWidget {
  const _ProFeatureTile({
    this.icon,
    this.customIcon,
    required this.title,
    required this.subtitle,
  });

  final IconData? icon;
  final Widget? customIcon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: customIcon ??
                Icon(
                  icon,
                  size: 20,
                  color: colors.isDark ? colors.accent : colors.primaryText,
                ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.secondaryText,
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
