import 'dart:ui';

import 'package:flutter/material.dart';
import 'arete_appearance_theme.dart';
import 'movie_edition_theme.dart';
import 'scenic_theme_extension.dart';

/// Shared Apple-grade Liquid Glass & Solid surface tokens tailored cleanly across
/// all minimal/pastel themes, signature scenic themes, and Fifty Shades Trilogy without altering palette identities.
class AreteSurface {
  const AreteSurface._();

  static bool isMovieGlass(BuildContext context) =>
      Theme.of(context).extension<MovieEditionTheme>()?.glassSurfaces ?? false;

  static bool isScenicGlass(BuildContext context) =>
      Theme.of(context).extension<ScenicThemeExtension>() != null;

  static bool isSignatureScenic(BuildContext context) =>
      Theme.of(context).extension<ScenicThemeExtension>()?.isSignature ?? false;

  static bool isGradientEnabled(BuildContext context) {
    if (isMovieGlass(context)) return true;
    return AreteAppearanceTheme.of(context).gradientEffects;
  }

  static bool isGlassEnabled(BuildContext context) {
    if (isMovieGlass(context)) return true;
    return AreteAppearanceTheme.of(context).glassmorphismEffects;
  }

  /// Builds luminous crystal-clear frosted glass or crisp opaque native decoration
  /// respecting both independent [gradientEffects] and [glassmorphismEffects].
  static BoxDecoration cardDecoration(
    BuildContext context, {
    double radius = 22,
    Color? backgroundColor,
    Color? borderColor,
    bool elevated = true,
    bool subtleAccentTint = false,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final movieGlass = isMovieGlass(context);

    // Preserve Fifty Shades Trilogy aesthetic completely untouched.
    if (movieGlass) {
      final topColor =
          backgroundColor?.withValues(alpha: isDark ? 0.52 : 0.62) ??
          (isDark
              ? Color.alphaBlend(
                  cs.surfaceContainer.withValues(alpha: 0.50),
                  const Color(0xFF100E18),
                ).withValues(alpha: 0.50)
              : const Color(0x9EFFFFFF));
      final midColor =
          backgroundColor?.withValues(alpha: isDark ? 0.34 : 0.42) ??
          (isDark
              ? Color.alphaBlend(
                  cs.surface.withValues(alpha: 0.34),
                  const Color(0xFF0A0810),
                ).withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.40));
      final bottomColor =
          backgroundColor?.withValues(alpha: isDark ? 0.46 : 0.54) ??
          (isDark
              ? Color.alphaBlend(
                  cs.primaryContainer.withValues(alpha: 0.34),
                  const Color(0xFF0D0A14),
                ).withValues(alpha: 0.48)
              : Color.lerp(
                  const Color(0x88FFFFFF),
                  cs.primaryContainer,
                  0.26,
                )!);

      final resolvedBorder =
          borderColor ??
          Color.lerp(
            isDark
                ? Colors.white.withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.94),
            cs.primary,
            isDark ? 0.22 : 0.14,
          )!;

      return BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.46, 1.0],
          colors: [topColor, midColor, bottomColor],
        ),
        border: Border.all(color: resolvedBorder, width: 1.15),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.08),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: cs.primary.withValues(alpha: isDark ? 0.15 : 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      );
    }

    final appearance = AreteAppearanceTheme.of(context);
    final useGradient = appearance.gradientEffects;
    final useGlass = appearance.glassmorphismEffects;

    // 1. Glassmorphism OFF -> Clean, flat crisp cards (#FFFFFF / #1A1C1E) with 1px hairline border
    if (!useGlass) {
      final Color baseOpaque = backgroundColor != null
          ? Color.alphaBlend(backgroundColor, appearance.solidCardSurface)
          : (subtleAccentTint
              ? Color.lerp(
                  appearance.solidCardSurface,
                  appearance.solidElevatedSurface,
                  0.35,
                )!
              : appearance.solidCardSurface);
      final Color resolvedOpaque = baseOpaque.withValues(alpha: 1.0);
      final Color resolvedBorder = borderColor ?? appearance.solidBorder;

      return BoxDecoration(
        color: resolvedOpaque,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: resolvedBorder,
          width: 1.0,
        ),
      );
    }

    // 2. Glassmorphism ON + Gradient OFF -> Uniform translucent frosted glass (no gradient spread)
    if (!useGradient) {
      final Color tintBase = backgroundColor ??
          (subtleAccentTint
              ? Color.lerp(
                  appearance.solidCardSurface,
                  cs.primaryContainer,
                  isDark ? 0.26 : 0.24,
                )!
              : appearance.solidCardSurface);
      final Color frostedUniform =
          tintBase.withValues(alpha: isDark ? 0.62 : 0.72);
      final Color frostedBorder = borderColor ??
          (isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.68));

      return BoxDecoration(
        color: frostedUniform,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: frostedBorder,
          width: 0.65,
        ),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      );
    }

    // 3. Glassmorphism ON + Gradient ON -> Flowing crystal liquid-glass gradient
    final isSigScenic = isSignatureScenic(context);
    final baseSurface =
        backgroundColor ?? (isDark ? cs.surfaceContainer : cs.surface);
    final topGlass = isDark
        ? Color.lerp(baseSurface, cs.primaryContainer, isSigScenic ? 0.14 : 0.10)!
            .withValues(alpha: isSigScenic ? 0.56 : 0.58)
        : Color.lerp(Colors.white, baseSurface, isSigScenic ? 0.18 : 0.24)!
            .withValues(alpha: isSigScenic ? 0.64 : 0.76);
    final midGlass = isDark
        ? baseSurface.withValues(alpha: isSigScenic ? 0.38 : 0.36)
        : Color.lerp(baseSurface, Colors.white, isSigScenic ? 0.44 : 0.42)!
            .withValues(alpha: isSigScenic ? 0.42 : 0.48);
    final bottomGlass = isDark
        ? Color.lerp(
            baseSurface,
            subtleAccentTint ? cs.primaryContainer : cs.secondaryContainer,
            subtleAccentTint ? 0.32 : (isSigScenic ? 0.22 : 0.20),
          )!
            .withValues(alpha: isSigScenic ? 0.50 : 0.52)
        : Color.lerp(
            baseSurface,
            subtleAccentTint ? cs.primaryContainer : cs.secondaryContainer,
            subtleAccentTint ? 0.42 : (isSigScenic ? 0.28 : 0.30),
          )!
            .withValues(alpha: isSigScenic ? 0.54 : 0.62);

    final specularRim = isDark
        ? Colors.white.withValues(alpha: subtleAccentTint ? 0.18 : 0.12)
        : Colors.white.withValues(alpha: subtleAccentTint ? 0.72 : 0.62);

    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.46, 1.0],
        colors: [topGlass, midGlass, bottomGlass],
      ),
      border: Border.all(
        color: borderColor ?? specularRim,
        width: 0.65,
      ),
      boxShadow: elevated
          ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.26 : 0.05),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: cs.primary.withValues(alpha: isDark ? 0.08 : 0.045),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ]
          : null,
    );
  }

  /// Subtle translucent inner frosted glass or solid elevated decoration for nested rows & strips.
  static BoxDecoration innerTileDecoration(
    BuildContext context, {
    double radius = 15,
    Color? accentColor,
    bool highlighted = false,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final tone = accentColor ?? cs.primary;
    final movieGlass = isMovieGlass(context);

    if (!movieGlass) {
      final appearance = AreteAppearanceTheme.of(context);
      final useGradient = appearance.gradientEffects;
      final useGlass = appearance.glassmorphismEffects;

      if (!useGlass) {
        final Color fill = highlighted
            ? Color.lerp(
                appearance.solidElevatedSurface,
                tone,
                isDark ? 0.24 : 0.14,
              )!
            : appearance.solidElevatedSurface;
        return BoxDecoration(
          color: fill.withValues(alpha: 1.0),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: highlighted
                ? tone.withValues(alpha: isDark ? 0.55 : 0.38)
                : appearance.solidBorder,
            width: 0.9,
          ),
        );
      }

      if (!useGradient) {
        final Color fill = highlighted
            ? tone.withValues(alpha: isDark ? 0.22 : 0.14)
            : appearance.solidElevatedSurface
                .withValues(alpha: isDark ? 0.48 : 0.62);
        return BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: highlighted
                ? tone.withValues(alpha: isDark ? 0.48 : 0.36)
                : Colors.white.withValues(alpha: isDark ? 0.16 : 0.72),
            width: 0.9,
          ),
        );
      }
    }

    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: highlighted
            ? [
                tone.withValues(alpha: isDark ? 0.22 : 0.14),
                tone.withValues(alpha: isDark ? 0.10 : 0.06),
              ]
            : [
                Colors.white.withValues(alpha: isDark ? 0.07 : 0.48),
                cs.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.26 : 0.32,
                ),
              ],
      ),
      border: Border.all(
        color: highlighted
            ? tone.withValues(alpha: isDark ? 0.45 : 0.36)
            : Colors.white.withValues(alpha: isDark ? 0.14 : 0.72),
        width: 0.9,
      ),
    );
  }

  /// Applies true BackdropFilter frosted glass blur + subtle top specular crystal rim
  /// when Glassmorphism is enabled, or returns a clean unblurred container when OFF.
  static Widget frostedGlass({
    required BuildContext context,
    required Widget child,
    double radius = 22,
    double blurSigma = 22,
    bool includeSpecularSheen = true,
  }) {
    if (!isGlassEnabled(context)) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveSigma = blurSigma < 14 ? 16.0 : blurSigma;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: effectiveSigma, sigmaY: effectiveSigma),
        child: includeSpecularSheen
            ? Stack(
                fit: StackFit.passthrough,
                children: [
                  child,
                  Positioned(
                    top: 0,
                    left: radius * 0.45,
                    right: radius * 0.45,
                    height: 1.15,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(
                                alpha: isDark ? 0.26 : 0.85,
                              ),
                              Colors.white.withValues(
                                alpha: isDark ? 0.12 : 0.50,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : child,
      ),
    );
  }

  /// Shared modal sheet container wrapper obeying glassmorphism and gradient toggles.
  static Widget sheetSurface({
    required BuildContext context,
    required Widget child,
    BorderRadius borderRadius =
        const BorderRadius.vertical(top: Radius.circular(28)),
    double radius = 28,
    double blurSigma = 24,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final glassOn = isGlassEnabled(context);
    final appearance = AreteAppearanceTheme.of(context);

    final decoration = cardDecoration(
      context,
      radius: radius,
      backgroundColor: glassOn
          ? (isDark
              ? theme.colorScheme.surfaceContainer.withValues(alpha: 0.82)
              : theme.colorScheme.surface.withValues(alpha: 0.88))
          : appearance.solidCardSurface,
    ).copyWith(borderRadius: borderRadius);

    final inner = Material(
      color: Colors.transparent,
      child: Container(
        decoration: decoration,
        child: child,
      ),
    );

    return ClipRRect(
      borderRadius: borderRadius,
      child: glassOn
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: inner,
            )
          : inner,
    );
  }

  /// Glossy frosted or solid theme-tinted squircle backing for section & list icons.
  static BoxDecoration iconSquircle(
    BuildContext context, {
    Color? accent,
    double radius = 12,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final tone = accent ?? cs.primary;
    final movieGlass = isMovieGlass(context);

    if (!movieGlass) {
      final appearance = AreteAppearanceTheme.of(context);
      final useGradient = appearance.gradientEffects;
      final useGlass = appearance.glassmorphismEffects;

      if (!useGlass) {
        return BoxDecoration(
          color: Color.lerp(
            appearance.solidElevatedSurface,
            tone,
            isDark ? 0.24 : 0.14,
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: tone.withValues(alpha: isDark ? 0.34 : 0.24),
            width: 0.9,
          ),
        );
      }

      if (!useGradient) {
        return BoxDecoration(
          color: tone.withValues(alpha: isDark ? 0.22 : 0.14),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: tone.withValues(alpha: isDark ? 0.36 : 0.26),
            width: 0.9,
          ),
        );
      }
    }

    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          tone.withValues(alpha: isDark ? 0.30 : 0.19),
          tone.withValues(alpha: isDark ? 0.13 : 0.08),
        ],
      ),
      border: Border.all(
        color: Color.lerp(
          tone.withValues(alpha: 0.32),
          Colors.white.withValues(alpha: isDark ? 0.24 : 0.80),
          0.42,
        )!,
        width: 0.95,
      ),
    );
  }
}
