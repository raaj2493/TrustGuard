import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// App typography definitions providing calm, intentional readability.
/// Supports both classic system styling ('Inter' fallback) and the enhanced
/// premium pairing ('Outfit' architectural headings + 'PlusJakartaSans' soft UI/body).
class AppTypography {
  static const String fontFamily = 'Inter';
  static const String legacyFontFamily = 'Inter';
  static const String displayFontFamily = 'Outfit';
  static const String bodyFontFamily = 'PlusJakartaSans';
  static const List<String> fontFallbacks = [
    'Roboto',
    '-apple-system',
    'sans-serif',
  ];
  static const List<String> enhancedDisplayFallbacks = [
    'PlusJakartaSans',
    'Roboto',
    '-apple-system',
    'sans-serif',
  ];
  static const List<String> enhancedBodyFallbacks = [
    'Roboto',
    '-apple-system',
    'sans-serif',
  ];

  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    height: 1.25,
  );

  static const TextStyle heading1 = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.3,
  );

  static const TextStyle heading2 = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.35,
  );

  static const TextStyle heading3 = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.4,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.1,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.1,
    height: 1.45,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    height: 1.4,
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
    height: 1.2,
  );

  static const TextStyle timerLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallbacks,
    fontSize: 64,
    fontWeight: FontWeight.w300,
    letterSpacing: -1.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Resolves the radial/hero Focus timer style for either classic or enhanced mode.
  static TextStyle timerStyle({bool enhanced = true}) {
    if (!enhanced) return timerLarge;
    return GoogleFonts.barlowCondensed(
      fontSize: 64,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      height: 1.0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Resolves the AppBar title style while preserving Fifty Shades cinematic serif identity.
  static TextStyle appBarTitleStyle({
    required Color onSurface,
    required bool isMovieEdition,
    required bool enhanced,
  }) {
    if (isMovieEdition) {
      return TextStyle(
        fontFamily: 'serif',
        color: onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.7,
      );
    }
    if (!enhanced) {
      return TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallbacks,
        color: onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      );
    }
    return GoogleFonts.barlowCondensed(
      color: onSurface,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      height: 1.15,
    );
  }

  /// Builds the full Material 3 [TextTheme] for either classic or enhanced mode.
  /// When [enhanced] is true, base text inherits [bodyFontFamily] ('PlusJakartaSans')
  /// so inline [TextStyle] widgets throughout the app inherit calm, balanced letterforms,
  /// while display/headline/titleLarge styles use [displayFontFamily] ('Outfit')
  /// (preserving 'serif' display/headline identity on Fifty Shades Movie Edition).
  static TextTheme buildTextTheme({
    required TextTheme base,
    required Color onSurface,
    required Color textMuted,
    required bool isMovieEdition,
    required bool enhanced,
  }) {
    if (!enhanced) {
      return base.copyWith(
        displayLarge:
            (isMovieEdition
                    ? display.copyWith(
                        fontFamily: 'serif',
                        fontWeight: FontWeight.w400,
                        letterSpacing: 1.0,
                      )
                    : display)
                .copyWith(color: onSurface),
        headlineLarge:
            (isMovieEdition
                    ? heading1.copyWith(
                        fontFamily: 'serif',
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.6,
                      )
                    : heading1)
                .copyWith(color: onSurface),
        headlineMedium:
            (isMovieEdition
                    ? heading2.copyWith(
                        fontFamily: 'serif',
                        fontWeight: FontWeight.w500,
                      )
                    : heading2)
                .copyWith(color: onSurface),
        headlineSmall:
            (isMovieEdition ? heading3.copyWith(fontFamily: 'serif') : heading3)
                .copyWith(color: onSurface),
        bodyLarge: bodyLarge.copyWith(color: onSurface),
        bodyMedium: bodyMedium.copyWith(color: onSurface),
        bodySmall: bodySmall.copyWith(color: textMuted),
        labelLarge: label.copyWith(color: onSurface),
        labelMedium: label.copyWith(color: textMuted),
      );
    }

    final themedBase = base.apply(
      fontFamily: bodyFontFamily,
      fontFamilyFallback: enhancedBodyFallbacks,
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    TextStyle heading({
      required double size,
      required FontWeight weight,
      required double tracking,
      required double lineHeight,
      FontWeight? movieWeight,
      double? movieTracking,
    }) {
      if (isMovieEdition) {
        return TextStyle(
          fontFamily: 'serif',
          color: onSurface,
          fontSize: size,
          fontWeight: movieWeight ?? FontWeight.w500,
          letterSpacing: movieTracking ?? tracking,
          height: lineHeight,
        );
      }
      return GoogleFonts.barlowCondensed(
        color: onSurface,
        fontSize: size + 2,
        fontWeight: weight,
        letterSpacing: tracking + 0.3,
        height: lineHeight,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }

    return themedBase.copyWith(
      displayLarge: heading(
        size: 29,
        weight: FontWeight.w700,
        tracking: -0.65,
        lineHeight: 1.18,
        movieWeight: FontWeight.w400,
        movieTracking: 1.0,
      ),
      displayMedium: heading(
        size: 25,
        weight: FontWeight.w700,
        tracking: -0.50,
        lineHeight: 1.22,
      ),
      displaySmall: heading(
        size: 22,
        weight: FontWeight.w600,
        tracking: -0.40,
        lineHeight: 1.25,
      ),
      headlineLarge: heading(
        size: 22.5,
        weight: FontWeight.w700,
        tracking: -0.40,
        lineHeight: 1.26,
        movieWeight: FontWeight.w500,
        movieTracking: 0.6,
      ),
      headlineMedium: heading(
        size: 18.5,
        weight: FontWeight.w600,
        tracking: -0.25,
        lineHeight: 1.32,
        movieWeight: FontWeight.w500,
        movieTracking: 0.2,
      ),
      headlineSmall: heading(
        size: 16.5,
        weight: FontWeight.w600,
        tracking: -0.18,
        lineHeight: 1.36,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFontFamily,
        fontFamilyFallback: enhancedDisplayFallbacks,
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.22,
        height: 1.32,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: onSurface,
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.08,
        height: 1.38,
      ),
      titleSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: onSurface,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.02,
        height: 1.36,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: onSurface,
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.05,
        height: 1.52,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.06,
        height: 1.48,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.12,
        height: 1.42,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: onSurface,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.16,
        height: 1.24,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.28,
        height: 1.24,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontFamilyFallback: enhancedBodyFallbacks,
        color: textMuted,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.65,
        height: 1.2,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
