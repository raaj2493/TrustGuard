import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'arete_appearance_theme.dart';
import 'movie_edition_theme.dart';
import 'scenic_theme_extension.dart';

/// Shared canvas wrapper that paints the serene aurora mesh behind any screen
/// unless a parent [MovieEditionBackdropScope] or [ScenicThemeBackdropScope] already provides one.
class AreteScreenCanvas extends StatelessWidget {
  final Widget child;
  final int seedOffset;

  const AreteScreenCanvas({
    super.key,
    required this.child,
    this.seedOffset = 0,
  });

  static bool hasParentBackdropOf(BuildContext context) =>
      MovieEditionBackdropScope.hasBackdropOf(context) ||
      ScenicThemeBackdropScope.hasBackdropOf(context);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (hasParentBackdropOf(context)) {
      return child;
    }
    return Stack(
      children: [
        Positioned.fill(
          child: AreteCalmBackdrop(isDark: isDark, seedOffset: seedOffset),
        ),
        child,
      ],
    );
  }
}

/// Serene, multi-layered aurora mist canvas painted softly behind screens
/// using ONLY the active theme's own palette colors so frosted glass cards
/// visibly refract soft ambient light across every theme.
class AreteCalmBackdrop extends StatelessWidget {
  final bool isDark;
  final int seedOffset;

  const AreteCalmBackdrop({
    super.key,
    required this.isDark,
    this.seedOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final appearance = AreteAppearanceTheme.of(context);
    if (!appearance.gradientEffects) {
      return ColoredBox(color: appearance.solidScaffoldBg);
    }

    final cs = Theme.of(context).colorScheme;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final isPureOled = isDark && scaffoldBg == const Color(0xFF000000);

    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AreteCalmBackdropPainter(
            primary: cs.primary,
            secondary: cs.secondary,
            tertiary: cs.tertiary,
            primaryContainer: cs.primaryContainer,
            secondaryContainer: cs.secondaryContainer,
            isDark: isDark,
            isPureOled: isPureOled,
            seedOffset: seedOffset,
          ),
        ),
      ),
    );
  }
}

class _AreteCalmBackdropPainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color primaryContainer;
  final Color secondaryContainer;
  final bool isDark;
  final bool isPureOled;
  final int seedOffset;

  const _AreteCalmBackdropPainter({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.primaryContainer,
    required this.secondaryContainer,
    required this.isDark,
    required this.isPureOled,
    required this.seedOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Continuous atmospheric ambient wash covering status bar, AppBar & canvas
    if (!isPureOled) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            Offset(size.width, size.height),
            [
              primaryContainer.withValues(alpha: isDark ? 0.24 : 0.44),
              Colors.transparent,
              secondaryContainer.withValues(alpha: isDark ? 0.20 : 0.34),
            ],
            const [0.0, 0.50, 1.0],
          ),
      );
      // Soft top header atmosphere behind AppBar so Date/Day bar blends smoothly
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.34),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            Offset(0, size.height * 0.34),
            [
              Color.lerp(primaryContainer, secondaryContainer, 0.32)!
                  .withValues(alpha: isDark ? 0.22 : 0.46),
              Colors.transparent,
            ],
          ),
      );
    } else {
      // Sleek architectural obsidian top whisper preserving OLED black depth
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.26),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            Offset(0, size.height * 0.26),
            [
              primary.withValues(alpha: 0.10),
              Colors.transparent,
            ],
          ),
      );
    }

    final topX = seedOffset.isEven ? 0.84 : 0.16;
    final midX = seedOffset.isEven ? 0.18 : 0.84;
    final bottomX = seedOffset.isEven ? 0.76 : 0.24;

    final primaryAlpha = isPureOled ? 0.18 : (isDark ? 0.32 : 0.28);
    final secondaryAlpha = isPureOled ? 0.14 : (isDark ? 0.26 : 0.26);
    final containerAlpha = isPureOled ? 0.15 : (isDark ? 0.28 : 0.44);

    final orbs = [
      (
        Offset(size.width * topX, size.height * 0.06),
        size.width * 0.98,
        primary.withValues(alpha: primaryAlpha),
      ),
      (
        Offset(size.width * midX, size.height * 0.36),
        size.width * 0.90,
        primaryContainer.withValues(alpha: containerAlpha),
      ),
      (
        Offset(size.width * 0.56, size.height * 0.54),
        size.width * 0.80,
        secondary.withValues(alpha: secondaryAlpha * 0.90),
      ),
      (
        Offset(size.width * bottomX, size.height * 0.82),
        size.width * 0.94,
        tertiary.withValues(alpha: secondaryAlpha),
      ),
      (
        Offset(size.width * (1.0 - topX), size.height * 0.14),
        size.width * 0.68,
        secondaryContainer.withValues(alpha: containerAlpha * 0.88),
      ),
    ];

    for (final (center, radius, color) in orbs) {
      if (radius <= 0) continue;
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            radius,
            [
              color,
              color.withValues(alpha: color.a * 0.42),
              Colors.transparent,
            ],
            const [0.0, 0.55, 1.0],
          ),
      );
    }

    // 2. Two-pass silky aurora waves (ambient halo + delicate specular light core)
    final ribbon1 = Path()
      ..moveTo(-size.width * 0.15, size.height * 0.21)
      ..quadraticBezierTo(
        size.width * 0.44,
        size.height * 0.05,
        size.width * 1.15,
        size.height * 0.33,
      );
    final ribbon2 = Path()
      ..moveTo(-size.width * 0.10, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.52,
        size.height * 0.54,
        size.width * 1.12,
        size.height * 0.83,
      );

    final glowRibbonPaint = Paint()
      ..color = (isDark ? primary : primaryContainer).withValues(
        alpha: isPureOled ? 0.09 : (isDark ? 0.15 : 0.24),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 48
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 36);

    final silkFilamentPaint = Paint()
      ..color = Colors.white.withValues(
        alpha: isPureOled ? 0.06 : (isDark ? 0.10 : 0.28),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    canvas.drawPath(ribbon1, glowRibbonPaint);
    canvas.drawPath(ribbon2, glowRibbonPaint);
    canvas.drawPath(ribbon1, silkFilamentPaint);
    canvas.drawPath(ribbon2, silkFilamentPaint);
  }

  @override
  bool shouldRepaint(covariant _AreteCalmBackdropPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.tertiary != tertiary ||
      oldDelegate.primaryContainer != primaryContainer ||
      oldDelegate.secondaryContainer != secondaryContainer ||
      oldDelegate.isDark != isDark ||
      oldDelegate.isPureOled != isPureOled ||
      oldDelegate.seedOffset != seedOffset;
}
