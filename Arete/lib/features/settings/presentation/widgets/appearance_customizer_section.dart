import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/providers/app_settings_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/arete_appearance_theme.dart';
import '../../../../core/theme/arete_surface.dart';

/// Shared interactive Appearance Customization card featuring live preview +
/// independent Gradient Effects & Glassmorphism Effects toggles.
class AppearanceCustomizerSection extends ConsumerWidget {
  const AppearanceCustomizerSection({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final currentTheme = Theme.of(context);
    final isDark = currentTheme.brightness == Brightness.dark;

    // Resolve preview theme tokens from live provider settings so previews stay accurate
    // even inside isolated bottom sheets or ThemeStudio modals.
    final previewTheme = AppTheme.getTheme(
      palette: settings.colorPalette,
      isDark: isDark,
      gradientEffects: settings.gradientEffects,
      glassmorphismEffects: settings.glassmorphismEffects,
      enhancedTypographyUi: settings.enhancedTypographyUiEnabled,
    );
    final cs = previewTheme.colorScheme;
    final appearance = previewTheme.extension<AreteAppearanceTheme>() ??
        AreteAppearanceTheme.of(context);

    final bool gradOn = settings.gradientEffects;
    final bool glassOn = settings.glassmorphismEffects;
    final bool typoUiOn = settings.enhancedTypographyUiEnabled;

    final String modeSummary = '${gradOn ? "Gradient" : "Solid"} • ${glassOn ? "Glass" : "Opaque"}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'APPEARANCE CUSTOMIZATION',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: currentTheme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.25,
                  fontWeight: FontWeight.w800,
                  color: currentTheme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Container(
                key: ValueKey<String>(modeSummary),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  modeSummary,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Instant Visual Preview Canvas
        _AppearanceLivePreviewBanner(
          key: const ValueKey('appearance_live_preview'),
          previewTheme: previewTheme,
          appearance: appearance,
          gradOn: gradOn,
          glassOn: glassOn,
          typoUiOn: typoUiOn,
          isMovieEdition: settings.isMovieEdition,
        ),
        SizedBox(height: compact ? 10 : 12),

        // 1. Gradient Effects Toggle
        _AppearanceToggleTile(
          switchKey: const ValueKey('toggle_gradient_effects'),
          icon: Icons.gradient_rounded,
          title: 'Gradient Effects',
          description:
              'Choose between flowing gradients and beautiful solid colours.',
          value: gradOn,
          accentColor: cs.primary,
          onChanged: notifier.setGradientEffects,
        ),
        const SizedBox(height: 8),

        // 2. Glassmorphism Effects Toggle
        _AppearanceToggleTile(
          switchKey: const ValueKey('toggle_glassmorphism_effects'),
          icon: Icons.blur_on_rounded,
          title: 'Glassmorphism Effects',
          description: 'Control frosted-glass surfaces and transparency.',
          value: glassOn,
          accentColor: cs.secondary,
          onChanged: notifier.setGlassmorphismEffects,
        ),
        const SizedBox(height: 8),

        // 3. Premium Typography & UI Polish Toggle
        _AppearanceToggleTile(
          switchKey: const ValueKey('toggle_enhanced_typography_ui'),
          icon: Icons.text_fields_rounded,
          title: 'Premium Typography & UI Polish',
          description:
              'Confident Outfit headings, soft Plus Jakarta body copy & refined UI hierarchy.',
          value: typoUiOn,
          accentColor: cs.tertiary,
          onChanged: notifier.setEnhancedTypographyUiEnabled,
        ),
        const SizedBox(height: 14),

        // 4. Floating Focus Overlay Pill Opacity + Live Preview
        _FloatingPillOpacityCard(
          previewTheme: previewTheme,
          appearance: appearance,
          opacity: settings.overlayOpacity,
          onChanged: notifier.setOverlayOpacity,
        ),

        if (settings.isMovieEdition) ...[
          const SizedBox(height: 8),
          Text(
            'Fifty Shades Trilogy chapters keep their signature cinematic styling intact.',
            style: currentTheme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: currentTheme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _AppearanceLivePreviewBanner extends StatelessWidget {
  const _AppearanceLivePreviewBanner({
    super.key,
    required this.previewTheme,
    required this.appearance,
    required this.gradOn,
    required this.glassOn,
    required this.typoUiOn,
    required this.isMovieEdition,
  });

  final ThemeData previewTheme;
  final AreteAppearanceTheme appearance;
  final bool gradOn;
  final bool glassOn;
  final bool typoUiOn;
  final bool isMovieEdition;

  @override
  Widget build(BuildContext context) {
    final cs = previewTheme.colorScheme;
    final isDark = previewTheme.brightness == Brightness.dark;
    final effectiveGrad = isMovieEdition || gradOn;
    final effectiveGlass = isMovieEdition || glassOn;

    final BoxDecoration backdropDeco = BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: effectiveGrad ? null : appearance.solidScaffoldBg,
      gradient: effectiveGrad
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      Color.lerp(appearance.solidScaffoldBg, cs.primary, 0.28)!,
                      appearance.solidScaffoldBg,
                      Color.lerp(
                        appearance.solidScaffoldBg,
                        cs.secondary,
                        0.24,
                      )!,
                    ]
                  : [
                      Color.lerp(
                        appearance.solidScaffoldBg,
                        cs.primaryContainer,
                        0.68,
                      )!,
                      appearance.solidScaffoldBg,
                      Color.lerp(
                        appearance.solidScaffoldBg,
                        cs.secondaryContainer,
                        0.68,
                      )!,
                    ],
            )
          : null,
      border: Border.all(
        color: appearance.solidBorder.withValues(alpha: 0.75),
        width: 0.95,
      ),
    );

    final BoxDecoration innerCardDeco = !effectiveGlass
        ? BoxDecoration(
            color: appearance.solidCardSurface.withValues(alpha: 1.0),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: appearance.solidBorder, width: 0.9),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          )
        : !effectiveGrad
            ? BoxDecoration(
                color: appearance.solidCardSurface
                    .withValues(alpha: isDark ? 0.65 : 0.76),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.22 : 0.88),
                  width: 1.0,
                ),
              )
            : BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    appearance.solidCardSurface
                        .withValues(alpha: isDark ? 0.56 : 0.78),
                    Color.lerp(
                      appearance.solidCardSurface,
                      cs.primaryContainer,
                      0.32,
                    )!
                        .withValues(alpha: isDark ? 0.44 : 0.58),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.24 : 0.90),
                  width: 1.0,
                ),
              );

    final Widget miniCard = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: innerCardDeco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: effectiveGrad ? null : cs.primaryContainer,
                  gradient: effectiveGrad
                      ? LinearGradient(
                          colors: [cs.primary, cs.secondary],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  Icons.palette_outlined,
                  size: 13,
                  color: effectiveGrad ? Colors.white : cs.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Live Style Preview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: typoUiOn
                            ? AppTypography.displayFontFamily
                            : AppTypography.legacyFontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: typoUiOn ? -0.15 : 0.0,
                        color: cs.onSurface,
                      ),
                    ),
                    Text(
                      typoUiOn
                          ? 'Outfit + Plus Jakarta Sans • Calm UI'
                          : 'Classic System Typography',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: typoUiOn
                            ? AppTypography.bodyFontFamily
                            : AppTypography.legacyFontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SwatchDot(color: cs.primary),
                  const SizedBox(width: 4),
                  _SwatchDot(color: cs.secondary),
                  const SizedBox(width: 4),
                  _SwatchDot(color: cs.tertiary),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 6,
              color: cs.surfaceContainerHighest,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.68,
                child: Container(
                  decoration: BoxDecoration(
                    color: effectiveGrad ? null : cs.primary,
                    gradient: effectiveGrad
                        ? LinearGradient(
                            colors: [cs.primary, cs.secondary],
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(12),
      decoration: backdropDeco,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: effectiveGlass
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: miniCard,
              )
            : miniCard,
      ),
    );
  }
}

class _SwatchDot extends StatelessWidget {
  const _SwatchDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _AppearanceToggleTile extends StatelessWidget {
  const _AppearanceToggleTile({
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.description,
    required this.value,
    required this.accentColor,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final String title;
  final String description;
  final bool value;
  final Color accentColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: AreteSurface.innerTileDecoration(
        context,
        radius: 15,
        accentColor: accentColor,
        highlighted: value,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: AreteSurface.iconSquircle(
              context,
              accent: accentColor,
              radius: 10,
            ),
            child: Icon(icon, size: 17, color: accentColor),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.25,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            key: switchKey,
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _FloatingPillOpacityCard extends StatelessWidget {
  const _FloatingPillOpacityCard({
    required this.previewTheme,
    required this.appearance,
    required this.opacity,
    required this.onChanged,
  });

  final ThemeData previewTheme;
  final AreteAppearanceTheme appearance;
  final double opacity;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = previewTheme.colorScheme;
    final surfaceCard = appearance.solidCardSurface;
    final primaryAccent = cs.primary;
    final primaryContainer = cs.primaryContainer;
    final textPrimary = cs.onSurface;
    final percent = (opacity * 100).round().clamp(40, 100);

    final presets = <(String, double)>[
      ('Glass 65%', 0.65),
      ('Balanced 85%', 0.85),
      ('Solid 100%', 1.00),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AreteSurface.innerTileDecoration(
        context,
        radius: 16,
        accentColor: primaryAccent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.picture_in_picture_alt_rounded,
                size: 16,
                color: primaryAccent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'FLOATING PILL OPACITY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: previewTheme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.15,
                    fontWeight: FontWeight.w800,
                    color: primaryAccent,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$percent%',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: primaryAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Live Mini-Preview over split Light / Dark app backdrop
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 62,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          color: const Color(0xFFEAEDE8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 46,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: const Color(0x33161817),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 72,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: const Color(0x22161817),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          color: const Color(0xFF14161A),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 48,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: const Color(0x38FFFFFF),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 70,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: const Color(0x24FFFFFF),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Exact 54dp Circular Badge Live Preview
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: surfaceCard.withValues(alpha: opacity),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 47,
                          height: 47,
                          child: CircularProgressIndicator(
                            value: 0.72,
                            strokeWidth: 3.5,
                            strokeCap: StrokeCap.round,
                            color: primaryAccent,
                            backgroundColor:
                                primaryAccent.withValues(alpha: 0.20),
                          ),
                        ),
                        Text(
                          '13m',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: textPrimary,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Continuous Opacity Slider (40% - 100%)
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: primaryAccent,
              inactiveTrackColor: primaryAccent.withValues(alpha: 0.18),
              thumbColor: primaryAccent,
            ),
            child: Slider(
              key: const ValueKey('slider_overlay_opacity'),
              min: 0.40,
              max: 1.0,
              value: opacity.clamp(0.40, 1.0),
              onChanged: onChanged,
            ),
          ),

          // Quick Preset Chips
          Row(
            children: presets.map((entry) {
              final label = entry.$1;
              final val = entry.$2;
              final isSelected = (opacity - val).abs() < 0.025;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onChanged(val),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? primaryContainer
                            : cs.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isSelected
                              ? primaryAccent
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? primaryAccent
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
