import 'package:flutter/material.dart';

/// Centralized appearance customization tokens carrying both independent toggle
/// preferences ([gradientEffects], [glassmorphismEffects]) and curated
/// theme-specific opaque solid-color surface tokens.
class AreteAppearanceTheme extends ThemeExtension<AreteAppearanceTheme> {
  final bool gradientEffects;
  final bool glassmorphismEffects;
  final bool enhancedTypographyUi;
  final Color solidScaffoldBg;
  final Color solidCardSurface;
  final Color solidElevatedSurface;
  final Color solidNavBarSurface;
  final Color solidBorder;

  const AreteAppearanceTheme({
    this.gradientEffects = true,
    this.glassmorphismEffects = true,
    this.enhancedTypographyUi = true,
    required this.solidScaffoldBg,
    required this.solidCardSurface,
    required this.solidElevatedSurface,
    required this.solidNavBarSurface,
    required this.solidBorder,
  });

  static AreteAppearanceTheme of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AreteAppearanceTheme>();
    if (ext != null) return ext;
    final cs = theme.colorScheme;
    return AreteAppearanceTheme(
      gradientEffects: true,
      glassmorphismEffects: true,
      enhancedTypographyUi: true,
      solidScaffoldBg: theme.scaffoldBackgroundColor,
      solidCardSurface: cs.surface,
      solidElevatedSurface: cs.surfaceContainerHighest,
      solidNavBarSurface: cs.surface,
      solidBorder: cs.outlineVariant,
    );
  }

  @override
  AreteAppearanceTheme copyWith({
    bool? gradientEffects,
    bool? glassmorphismEffects,
    bool? enhancedTypographyUi,
    Color? solidScaffoldBg,
    Color? solidCardSurface,
    Color? solidElevatedSurface,
    Color? solidNavBarSurface,
    Color? solidBorder,
  }) {
    return AreteAppearanceTheme(
      gradientEffects: gradientEffects ?? this.gradientEffects,
      glassmorphismEffects: glassmorphismEffects ?? this.glassmorphismEffects,
      enhancedTypographyUi: enhancedTypographyUi ?? this.enhancedTypographyUi,
      solidScaffoldBg: solidScaffoldBg ?? this.solidScaffoldBg,
      solidCardSurface: solidCardSurface ?? this.solidCardSurface,
      solidElevatedSurface: solidElevatedSurface ?? this.solidElevatedSurface,
      solidNavBarSurface: solidNavBarSurface ?? this.solidNavBarSurface,
      solidBorder: solidBorder ?? this.solidBorder,
    );
  }

  @override
  AreteAppearanceTheme lerp(
    ThemeExtension<AreteAppearanceTheme>? other,
    double t,
  ) {
    if (other is! AreteAppearanceTheme) return this;
    return AreteAppearanceTheme(
      gradientEffects: t < 0.5 ? gradientEffects : other.gradientEffects,
      glassmorphismEffects:
          t < 0.5 ? glassmorphismEffects : other.glassmorphismEffects,
      enhancedTypographyUi:
          t < 0.5 ? enhancedTypographyUi : other.enhancedTypographyUi,
      solidScaffoldBg:
          Color.lerp(solidScaffoldBg, other.solidScaffoldBg, t) ??
              solidScaffoldBg,
      solidCardSurface:
          Color.lerp(solidCardSurface, other.solidCardSurface, t) ??
              solidCardSurface,
      solidElevatedSurface:
          Color.lerp(solidElevatedSurface, other.solidElevatedSurface, t) ??
              solidElevatedSurface,
      solidNavBarSurface:
          Color.lerp(solidNavBarSurface, other.solidNavBarSurface, t) ??
              solidNavBarSurface,
      solidBorder:
          Color.lerp(solidBorder, other.solidBorder, t) ?? solidBorder,
    );
  }
}
