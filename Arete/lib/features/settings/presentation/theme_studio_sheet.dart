import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_appearance_theme.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/theme/movie_edition_theme.dart';
import '../../../core/theme/scenic_theme_extension.dart';
import 'widgets/appearance_customizer_section.dart';

class ThemeStudioSheet extends ConsumerWidget {
  const ThemeStudioSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ThemeStudioSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);

    final standardPalettes = [
      {
        'id': 'sage_coral',
        'name': 'Sage & Slate',
        'sub': 'Forest Pine & Mist',
        'primary': const Color(0xFF2A4E35),
        'accent': const Color(0xFFD2E8D4),
      },
      {
        'id': 'obsidian_minimal',
        'name': 'Obsidian OLED',
        'sub': 'Pure Black & Titanium',
        'primary': const Color(0xFF27272A),
        'accent': const Color(0xFFD4D4D8),
      },
      {
        'id': 'nordic_frost',
        'name': 'Nordic Mist',
        'sub': 'Slate Blue & Salt',
        'primary': const Color(0xFF345468),
        'accent': const Color(0xFFCFE0E8),
      },
      {
        'id': 'sunset_terracotta',
        'name': 'Sand & Oat',
        'sub': 'Warm Clay & Linen',
        'primary': const Color(0xFF874B38),
        'accent': const Color(0xFFF5E1D5),
      },
      {
        'id': 'sakura_blossom',
        'name': 'Sakura & Matcha',
        'sub': 'Blossom & Tea',
        'primary': const Color(0xFF8A4456),
        'accent': const Color(0xFFF6DAE2),
      },
      {
        'id': 'cyberpunk_neon',
        'name': 'Matcha & Cream',
        'sub': 'Moss & Rice Paper',
        'primary': const Color(0xFF3D5737),
        'accent': const Color(0xFFDDE8D6),
      },
      {
        'id': 'pastel_bloom',
        'name': 'Pastel Bloom',
        'sub': 'Coral & Mint',
        'primary': const Color(0xFFEA5846),
        'accent': const Color(0xFF1F9D8B),
      },
      {
        'id': 'midnight_orchid',
        'name': 'Midnight Orchid',
        'sub': 'Dusk & Lilac',
        'primary': const Color(0xFF68467C),
        'accent': const Color(0xFFEAD8F5),
      },
    ];

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.50,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        final glassOn = AreteSurface.isGlassEnabled(context);
        final appearance = AreteAppearanceTheme.of(context);
        final sheetContent = Container(
              decoration: BoxDecoration(
                color: !glassOn
                    ? appearance.solidCardSurface
                    : (isDark
                        ? const Color(0xF2101218)
                        : const Color(0xF7FAFAFD)),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(
                  color: !glassOn
                      ? appearance.solidBorder
                      : (isDark
                          ? const Color(0x33FFFFFF)
                          : const Color(0x1F000000)),
                ),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.25,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Header with Dark / Light Switch
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'THEME STUDIO',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      letterSpacing: 1.6,
                                      fontWeight: FontWeight.w800,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'PRO',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Palettes & Scenic Backdrops',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Light / Dark Switch Button
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          settingsNotifier.setThemeMode(
                            isDark ? ThemeMode.light : ThemeMode.dark,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0x33FFFFFF)
                                : const Color(0x12000000),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0x44FFFFFF)
                                  : const Color(0x1F000000),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDark
                                    ? Icons.dark_mode
                                    : Icons.light_mode_outlined,
                                size: 15,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isDark ? 'Dark Mode' : 'Light Mode',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Compact Scenic Backdrops (2-column sleek tiles, no giant banners)
                  Builder(
                    builder: (context) {
                      final visibleScenic =
                          ScenicThemeRegistry.visibleSignatureThemes(
                        includeExpanded:
                            settings.expandedSignatureThemesEnabled,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'SCENIC BACKDROPS',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.3,
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'More',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  SizedBox(
                                    height: 26,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Switch.adaptive(
                                        key: const ValueKey(
                                          'toggle_expanded_signature_themes',
                                        ),
                                        value: settings
                                            .expandedSignatureThemesEnabled,
                                        onChanged: (v) => settingsNotifier
                                            .setExpandedSignatureThemesEnabled(
                                              v,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: visibleScenic.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 2.75,
                            ),
                            itemBuilder: (context, index) {
                              final sc = visibleScenic[index];
                              final isSelected =
                                  settings.colorPalette == sc.id;
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () =>
                                    settingsNotifier.setColorPalette(sc.id),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ScenicThemeThumbnailImage(
                                        scenic: sc,
                                        logicalWidth: 160,
                                      ),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                            colors: [
                                              Colors.black.withValues(
                                                alpha: 0.62,
                                              ),
                                              Colors.black.withValues(
                                                alpha: 0.25,
                                              ),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: isSelected
                                                ? sc.accentColor
                                                : Colors.white.withValues(
                                                    alpha: 0.22,
                                                  ),
                                            width: isSelected ? 2.0 : 0.8,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                sc.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            if (isSelected)
                                              Container(
                                                width: 18,
                                                height: 18,
                                                decoration: BoxDecoration(
                                                  color: sc.accentColor,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.check_rounded,
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // Compact Cinematic Trilogy Pills (no giant banners)
                  Text(
                    'CINEMATIC EDITION',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: MovieTrilogyRegistry.all.map((ch) {
                      final isChSelected = settings.colorPalette == ch.id ||
                          (ch.id == 'fifty_shades_grey' &&
                              settings.colorPalette == 'fifty_shades_movie');
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                settingsNotifier.setColorPalette(ch.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isChSelected
                                    ? ch.accentColor.withValues(alpha: 0.22)
                                    : (isDark
                                        ? const Color(0x18FFFFFF)
                                        : const Color(0x0D000000)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isChSelected
                                      ? ch.accentColor
                                      : Colors.transparent,
                                  width: 1.2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  ch.title.replaceFirst('Fifty Shades ', ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isChSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isChSelected
                                        ? ch.accentColor
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 16),

                  // Section Title: Minimal Palettes
                  Text(
                    'MINIMAL PALETTES',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Compact Minimal Palette Grid
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: standardPalettes.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.65,
                    ),
                    itemBuilder: (context, index) {
                      final item = standardPalettes[index];
                      final id = item['id'] as String;
                      final isSelected = settings.colorPalette == id;

                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => settingsNotifier.setColorPalette(id),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0x22FFFFFF)
                                : const Color(0xFFFFFFFF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : (isDark
                                      ? const Color(0x1FFFFFFF)
                                      : const Color(0x1F000000)),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              // Color Swatch Pair
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9),
                                  color: AreteSurface.isGradientEnabled(context)
                                      ? null
                                      : (item['primary'] as Color),
                                  gradient: AreteSurface.isGradientEnabled(context)
                                      ? LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            item['primary'] as Color,
                                            item['accent'] as Color,
                                          ],
                                        )
                                      : null,
                                ),
                                child: isSelected
                                    ? Container(
                                        decoration: BoxDecoration(
                                          color: const Color(0x59000000),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          size: 18,
                                          color: Colors.white,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      item['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item['sub'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  const AppearanceCustomizerSection(compact: true),
                ],
              ),
            );

        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: glassOn
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: sheetContent,
                )
              : sheetContent,
        );
      },
    );
  }
}

