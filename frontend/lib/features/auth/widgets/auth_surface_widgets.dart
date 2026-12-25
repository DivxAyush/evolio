import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import 'login_hero_carousel.dart';

/// Full-width dark gradient bottom panel with top rounded corners and a subtle
/// 1dp luminous top hairline shared across Evolio authentication screens.
class AuthBottomPanel extends StatelessWidget {
  const AuthBottomPanel({
    super.key,
    required this.minHeight,
    required this.topRadius,
    required this.padding,
    required this.child,
  });

  final double minHeight;
  final double topRadius;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(topRadius)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x36FFFFFF),
            Color(0x10FFFFFF),
            Colors.transparent,
          ],
          stops: [0.0, 0.25, 0.55],
        ),
      ),
      padding: const EdgeInsets.only(top: 1.0, left: 0.6, right: 0.6),
      child: Container(
        decoration: BoxDecoration(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(topRadius - 1.0)),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF191B1A),
              Color(0xFF0B0C0C),
            ],
            stops: [0.0, 0.55],
          ),
        ),
        padding: padding,
        child: child,
      ),
    );
  }
}

class AuthPanelHeading extends StatelessWidget {
  const AuthPanelHeading({
    super.key,
    required this.title,
    required this.subtitle,
    required this.titleSize,
    required this.subtitleSize,
  });

  final String title;
  final String subtitle;
  final double titleSize;
  final double subtitleSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: title,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: Colors.white,
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.9,
                  height: 1.12,
                ),
              ),
              TextSpan(
                text: '.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: kLoginLime,
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.9,
                  height: 1.12,
                ),
              ),
            ],
          ),
          textScaler: MediaQuery.textScalerOf(context).clamp(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.25,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: const Color(0xFFB8BBB9),
            fontSize: subtitleSize,
            fontWeight: FontWeight.w400,
            height: 1.38,
          ),
        ),
      ],
    );
  }
}

class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.label, {super.key, required this.compact});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontFamily: AppTheme.fontFamily,
        color: const Color(0xFFFAFAFA),
        fontSize: compact ? 12.5 : 13.5,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
    );
  }
}

class AuthTextFormField extends StatelessWidget {
  const AuthTextFormField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.prefixIcon,
    required this.compact,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.errorText,
    this.enabled = true,
    this.suffixIcon,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final IconData prefixIcon;
  final bool compact;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final String? errorText;
  final bool enabled;
  final Widget? suffixIcon;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    const borderRadius = BorderRadius.all(Radius.circular(15));
    final verticalPad = compact ? 12.0 : 14.5;

    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      validator: validator,
      enabled: enabled,
      onFieldSubmitted: onFieldSubmitted,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      cursorColor: kLoginLime,
      style: const TextStyle(
        fontFamily: AppTheme.fontFamily,
        color: Color(0xFFF5F5F0),
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF202121),
        hintText: hintText,
        hintStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: Color(0xFF9C9F9D),
          fontSize: 15,
        ),
        errorText: errorText,
        errorStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          color: Color(0xFFF05D5D),
          fontSize: 11.5,
        ),
        constraints: BoxConstraints(minHeight: compact ? 46 : 51),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: verticalPad,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: Icon(
            prefixIcon,
            size: 18.5,
            color: const Color(0xFFD8DBD8),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 24),
        suffixIcon: suffixIcon,
        enabledBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Color(0xFF393A39), width: 1),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: kLoginLime, width: 1.5),
        ),
        disabledBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Color(0xFF2D2E2D), width: 1),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Color(0xFFF05D5D), width: 1.2),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: Color(0xFFF05D5D), width: 1.5),
        ),
      ),
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
    required this.compact,
  });

  final String label;
  final bool isLoading;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final btnHeight = compact ? 48.0 : 54.0;
    const radius = BorderRadius.all(Radius.circular(16));

    return SizedBox(
      width: double.infinity,
      height: btnHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isLoading
                ? [
                    kLoginLime.withValues(alpha: 0.48),
                    kLoginLime.withValues(alpha: 0.42),
                  ]
                : const [
                    Color(0xFFCCFB65),
                    kLoginLime,
                  ],
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: isLoading ? null : onPressed,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.3,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF090A09)),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: const Color(0xFF090A09),
                            fontSize: compact ? 15.5 : 16.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          LucideIcons.arrowRight,
                          size: 19,
                          color: Color(0xFF090A09),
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

class AuthFooterPrompt extends StatelessWidget {
  const AuthFooterPrompt({
    super.key,
    required this.prompt,
    required this.actionLabel,
    required this.compact,
    required this.onTap,
  });

  final String prompt;
  final String actionLabel;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$prompt ',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: const Color(0xFFB9BBB9),
            fontSize: compact ? 13.0 : 14.0,
            fontWeight: FontWeight.w400,
          ),
        ),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: onTap == null
                    ? kLoginLime.withValues(alpha: 0.45)
                    : kLoginLime,
                fontSize: compact ? 13.0 : 14.0,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
