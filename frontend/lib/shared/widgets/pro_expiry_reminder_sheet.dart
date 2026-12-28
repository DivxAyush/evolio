import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_bottom_sheet.dart';
import 'app_buttons.dart';
import 'evo_brand_marks.dart';

class ProExpiryReminderSheet extends StatelessWidget {
  const ProExpiryReminderSheet({
    super.key,
    required this.daysLeft,
    required this.expiresAt,
    required this.amountInr,
    required this.durationDays,
  });

  final int daysLeft;
  final DateTime expiresAt;
  final int amountInr;
  final int durationDays;

  static Future<bool> show(
    BuildContext context, {
    required int daysLeft,
    required DateTime expiresAt,
    int amountInr = 30,
    int durationDays = 30,
  }) async {
    final result = await AppBottomSheet.show<bool>(
      context: context,
      builder: (_) => ProExpiryReminderSheet(
        daysLeft: daysLeft,
        expiresAt: expiresAt,
        amountInr: amountInr,
        durationDays: durationDays,
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final formattedDate =
        DateFormat('dd MMM yyyy').format(expiresAt.toLocal());
    final title = daysLeft == 1
        ? 'Evo Pass ends tomorrow'
        : 'Evo Pass ends in $daysLeft days';

    return AppBottomSheet(
      title: title,
      maxHeightFactor: 0.52,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Your current pass expires on $formattedDate. Renew before it ends to keep your Nutrition, EvoBite AI, and EvoPace features active.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.secondaryText,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Valid until',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                      Text(
                        formattedDate,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: colors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: colors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Plan',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                            ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          EvoPassLogo(
                            size: 16,
                            color: colors.isDark
                                ? colors.accent
                                : colors.primaryText,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Evo Pass · ₹$amountInr / $durationDays days',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  color: colors.primaryText,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Renew Evo Pass',
            customIcon: EvoPassLogo(size: 18, color: colors.accentText),
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Cancel',
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
