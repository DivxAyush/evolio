import 'package:flutter/material.dart';

@immutable
class EvolioColors extends ThemeExtension<EvolioColors> {
  const EvolioColors({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.primaryText,
    required this.secondaryText,
    required this.mutedText,
    required this.border,
    required this.accent,
    required this.accentText,
    required this.progressCard,
    required this.navigation,
    required this.success,
    required this.failure,
    required this.neutralCalendar,
    required this.isDark,
  });

  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color primaryText;
  final Color secondaryText;
  final Color mutedText;
  final Color border;
  final Color accent;
  final Color accentText;
  final Color progressCard;
  final Color navigation;
  final Color success;
  final Color failure;
  final Color neutralCalendar;
  final bool isDark;

  static const Color matteBlack = Color(0xFF101010);
  static const Color limeGreen = Color(0xFFC5FA78);
  static const Color charcoal = Color(0xFF202020);
  static const Color offWhite = Color(0xFFF5F5F0);

  static const EvolioColors light = EvolioColors(
    background: Color(0xFFF5F5F0),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFFFFFFF),
    primaryText: Color(0xFF101010),
    secondaryText: Color(0xFF707070),
    mutedText: Color(0xFF858585),
    border: Color(0xFFE7E7E2),
    accent: Color(0xFFC5FA78),
    accentText: Color(0xFF101010),
    progressCard: Color(0xFF101010),
    navigation: Color(0xFF101010),
    success: Color(0xFF348A45),
    failure: Color(0xFFDC4545),
    neutralCalendar: Color(0xFFEAEAE5),
    isDark: false,
  );

  static const EvolioColors dark = EvolioColors(
    background: Color(0xFF101010),
    surface: Color(0xFF202020),
    elevatedSurface: Color(0xFF292929),
    primaryText: Color(0xFFF5F5F0),
    secondaryText: Color(0xFFA0A0A0),
    mutedText: Color(0xFF858585),
    border: Color(0xFF333333),
    accent: Color(0xFFC5FA78),
    accentText: Color(0xFF101010),
    progressCard: Color(0xFF202020),
    navigation: Color(0xFF202020),
    success: Color(0xFFC5FA78),
    failure: Color(0xFFF05D5D),
    neutralCalendar: Color(0xFF292929),
    isDark: true,
  );

  @override
  EvolioColors copyWith({
    Color? background,
    Color? surface,
    Color? elevatedSurface,
    Color? primaryText,
    Color? secondaryText,
    Color? mutedText,
    Color? border,
    Color? accent,
    Color? accentText,
    Color? progressCard,
    Color? navigation,
    Color? success,
    Color? failure,
    Color? neutralCalendar,
    bool? isDark,
  }) {
    return EvolioColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      mutedText: mutedText ?? this.mutedText,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentText: accentText ?? this.accentText,
      progressCard: progressCard ?? this.progressCard,
      navigation: navigation ?? this.navigation,
      success: success ?? this.success,
      failure: failure ?? this.failure,
      neutralCalendar: neutralCalendar ?? this.neutralCalendar,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  EvolioColors lerp(ThemeExtension<EvolioColors>? other, double t) {
    if (other is! EvolioColors) return this;
    return EvolioColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      progressCard: Color.lerp(progressCard, other.progressCard, t)!,
      navigation: Color.lerp(navigation, other.navigation, t)!,
      success: Color.lerp(success, other.success, t)!,
      failure: Color.lerp(failure, other.failure, t)!,
      neutralCalendar: Color.lerp(neutralCalendar, other.neutralCalendar, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension EvolioThemeContext on BuildContext {
  EvolioColors get evolioColors =>
      Theme.of(this).extension<EvolioColors>() ?? EvolioColors.light;
}
