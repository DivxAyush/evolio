import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import '../../evopace/evopace_logo.dart';
import 'app_buttons.dart';
import 'evo_brand_marks.dart';

class ProWelcomeModal extends StatelessWidget {
  const ProWelcomeModal({
    super.key,
    required this.firstName,
    this.proExpiresAt,
    required this.onContinue,
  });

  final String firstName;
  final DateTime? proExpiresAt;
  final VoidCallback onContinue;

  static Future<void> show(
    BuildContext context, {
    required String firstName,
    DateTime? proExpiresAt,
    VoidCallback? onClosed,
  }) async {
    await HapticFeedback.mediumImpact();
    if (!context.mounted) return;
    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Evo Pass active',
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, _, __) {
        return SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Material(
                color: Colors.transparent,
                child: ProWelcomeModal(
                  firstName: firstName,
                  proExpiresAt: proExpiresAt,
                  onContinue: () => Navigator.of(dialogCtx).pop(),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
    onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final cleanName = firstName.trim().isEmpty ? 'Member' : firstName.trim();
    final validityText = proExpiresAt != null
        ? DateFormat('dd MMM yyyy').format(proExpiresAt!.toLocal())
        : 'Monthly plan';
    final markColor = colors.isDark ? colors.accent : colors.primaryText;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: colors.isDark ? 0.45 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Physical pass card header with perforated tear-seam
            Container(
              color: colors.progressCard,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      EvoPassLogo(
                        size: 20,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'EVO PASS',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colors.progressCardText,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                      ),
                      const Spacer(),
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
                          'ACTIVE',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.accentText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                    letterSpacing: 0.7,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$cleanName, your pass is live.',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: colors.progressCardText,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          height: 1.15,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Valid until',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.progressCardText
                                  .withValues(alpha: 0.62),
                            ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        validityText,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.progressCardText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Notched ticket perforation seam between pass card and details
            SizedBox(
              height: 16,
              child: CustomPaint(
                painter: _PassPerforationPainter(
                  topColor: colors.progressCard,
                  bottomColor: colors.surface,
                  notchColor: colors.surface,
                  dashColor: colors.progressCardText.withValues(alpha: 0.22),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'INCLUDED ACCESS',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.mutedText,
                          fontSize: 10.5,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _PassAccessCell(
                          iconWidget: EvoBiteLogo(size: 18, color: markColor),
                          title: 'EvoBite AI',
                          detail: '20 scans / day',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PassAccessCell(
                          iconWidget: Icon(
                            LucideIcons.flame,
                            size: 18,
                            color: markColor,
                          ),
                          title: 'Nutrition',
                          detail: 'Macros & trends',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PassAccessCell(
                          iconWidget: SmartAthleticsLogo(
                            size: 18,
                            color: markColor,
                          ),
                          title: 'EvoPace',
                          detail: 'Photo Flex cards',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PassAccessCell(
                          iconWidget: EvoPassLogo(size: 18, color: markColor),
                          title: 'Launcher Badge',
                          detail: 'PRO app icon',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'New tabs are marked with a dot in your nav bar.',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: colors.secondaryText,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Continue',
                    customIcon: EvoPassLogo(size: 18, color: colors.accentText),
                    onPressed: onContinue,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PassAccessCell extends StatelessWidget {
  const _PassAccessCell({
    required this.iconWidget,
    required this.title,
    required this.detail,
  });

  final Widget iconWidget;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          iconWidget,
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 1),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
        ],
      ),
    );
  }
}

class _PassPerforationPainter extends CustomPainter {
  const _PassPerforationPainter({
    required this.topColor,
    required this.bottomColor,
    required this.notchColor,
    required this.dashColor,
  });

  final Color topColor;
  final Color bottomColor;
  final Color notchColor;
  final Color dashColor;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, midY),
      Paint()..color = topColor,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, midY, size.width, size.height - midY),
      Paint()..color = bottomColor,
    );

    final notchPaint = Paint()..color = notchColor;
    final notchR = size.height * 0.48;
    canvas.drawCircle(Offset(0, midY), notchR, notchPaint);
    canvas.drawCircle(Offset(size.width, midY), notchR, notchPaint);

    final dashPaint = Paint()
      ..color = dashColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    const dashWidth = 5.0;
    const dashGap = 5.0;
    var x = notchR + 8;
    final maxX = size.width - notchR - 8;
    while (x < maxX) {
      final endX = (x + dashWidth).clamp(0.0, maxX);
      canvas.drawLine(Offset(x, midY), Offset(endX, midY), dashPaint);
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _PassPerforationPainter oldDelegate) =>
      oldDelegate.topColor != topColor ||
      oldDelegate.bottomColor != bottomColor ||
      oldDelegate.notchColor != notchColor ||
      oldDelegate.dashColor != dashColor;
}
