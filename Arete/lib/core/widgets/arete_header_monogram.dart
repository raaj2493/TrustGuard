import 'package:flutter/material.dart';
import '../theme/arete_surface.dart';

/// Theme-adaptive Areté monogram badge for top bars.
/// Preserves the classic [logo.png] asset untouched for Fifty Shades chapters,
/// while rendering a frosted palette-matched monogram for every other theme.
class AreteHeaderMonogram extends StatelessWidget {
  const AreteHeaderMonogram({
    super.key,
    this.size = 40.0,
    this.radius = 13.0,
  });

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isMovie = AreteSurface.isMovieGlass(context);

    if (isMovie) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: isDark ? 0.45 : 0.6),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: isDark ? 0.14 : 0.08),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular((radius - 1).clamp(4.0, radius)),
          child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
        ),
      );
    }

    final useGradient = AreteSurface.isGradientEnabled(context);

    final Color gradStart = isDark
        ? Color.lerp(cs.primaryContainer, cs.surfaceContainerHighest, 0.35)!
            .withValues(alpha: 0.88)
        : Color.lerp(Colors.white, cs.primaryContainer, 0.65)!
            .withValues(alpha: 0.92);
    final Color gradEnd = isDark
        ? Color.lerp(cs.secondaryContainer, cs.surface, 0.40)!
            .withValues(alpha: 0.78)
        : Color.lerp(cs.primaryContainer, cs.secondaryContainer, 0.55)!
            .withValues(alpha: 0.85);

    final Widget glyph = useGradient
        ? ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                cs.primary,
                Color.lerp(cs.primary, cs.secondary, 0.55)!,
              ],
            ).createShader(bounds),
            child: Text(
              'A',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: size * 0.56,
                fontWeight: FontWeight.w900,
                height: 1.0,
                color: Colors.white,
              ),
            ),
          )
        : Text(
            'A',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: size * 0.56,
              fontWeight: FontWeight.w900,
              height: 1.0,
              color: cs.primary,
            ),
          );

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: useGradient ? null : cs.primaryContainer,
        borderRadius: BorderRadius.circular(radius),
        gradient: useGradient
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [gradStart, gradEnd],
              )
            : null,
        border: Border.all(
          color: cs.primary.withValues(alpha: isDark ? 0.42 : 0.28),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: isDark ? 0.18 : 0.12),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: glyph,
    );
  }
}
