import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_buttons.dart';

class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    super.key,
    required this.title,
    required this.child,
    this.stickyFooter,
    this.maxHeightFactor = 0.9,
    this.onClose,
  });

  final String title;
  final Widget child;
  final Widget? stickyFooter;
  final double maxHeightFactor;
  final VoidCallback? onClose;

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isDismissible = true,
    bool enableDrag = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: Colors.transparent,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: media.size.height * maxHeightFactor,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.bottomSheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: onClose ?? () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: 20,
                      color: colors.secondaryText,
                    ),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  stickyFooter == null ? 20 + bottomInset : 12,
                ),
                child: child,
              ),
            ),
            if (stickyFooter != null)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottomInset),
                child: stickyFooter!,
              ),
          ],
        ),
      ),
    );
  }
}

class ConfirmationSheet extends StatelessWidget {
  const ConfirmationSheet({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.destructive = true,
    this.isLoading = false,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;
  final bool isLoading;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return AppBottomSheet(
      title: title,
      maxHeightFactor: 0.48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: confirmLabel,
            isLoading: isLoading,
            backgroundColor: destructive ? colors.failure : colors.accent,
            foregroundColor: destructive ? Colors.white : colors.accentText,
            onPressed: onConfirm,
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Cancel',
            onPressed: isLoading ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
