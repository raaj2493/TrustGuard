import 'dart:ui';

import 'package:flutter/material.dart';
import 'arete_appearance_theme.dart';

/// Marks a scenic image-based theme with curated backdrop and glass surface support.
class ScenicThemeExtension extends ThemeExtension<ScenicThemeExtension> {
  final bool glassSurfaces;
  final String scenicId;
  final bool isSignature;

  const ScenicThemeExtension({
    this.glassSurfaces = true,
    this.scenicId = 'velvet_coral',
    this.isSignature = true,
  });

  static bool isScenicTheme(String palette) =>
      ScenicThemeRegistry.isScenic(palette);

  @override
  ScenicThemeExtension copyWith({
    bool? glassSurfaces,
    String? scenicId,
    bool? isSignature,
  }) =>
      ScenicThemeExtension(
        glassSurfaces: glassSurfaces ?? this.glassSurfaces,
        scenicId: scenicId ?? this.scenicId,
        isSignature: isSignature ?? this.isSignature,
      );

  @override
  ScenicThemeExtension lerp(
    ThemeExtension<ScenicThemeExtension>? other,
    double t,
  ) {
    if (other is! ScenicThemeExtension) return this;
    return ScenicThemeExtension(
      glassSurfaces: t < 0.5 ? glassSurfaces : other.glassSurfaces,
      scenicId: t < 0.5 ? scenicId : other.scenicId,
      isSignature: t < 0.5 ? isSignature : other.isSignature,
    );
  }
}

/// Curated editorial artwork, color accents, and atmospheric overlay tokens
/// for each signature image-based theme.
class ScenicThemeInfo {
  final String id;
  final String badgeLabel;
  final String title;
  final String subtitle;
  final String tagline;
  final String wallpaperAsset;
  final Color accentColor;
  final Color secondaryColor;
  final Color tertiaryColor;
  final Color lightTopVeil;
  final Color lightMidVeil;
  final Color lightBottomVeil;
  final Color darkTopVeil;
  final Color darkMidVeil;
  final Color darkBottomVeil;
  final bool isSignature;
  final bool isExpandedPack;

  const ScenicThemeInfo({
    required this.id,
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    required this.tagline,
    required this.wallpaperAsset,
    required this.accentColor,
    required this.secondaryColor,
    required this.tertiaryColor,
    required this.lightTopVeil,
    required this.lightMidVeil,
    required this.lightBottomVeil,
    required this.darkTopVeil,
    required this.darkMidVeil,
    required this.darkBottomVeil,
    this.isSignature = true,
    this.isExpandedPack = false,
  });

  Alignment getAlignmentForTab(int tabIndex) => switch (tabIndex) {
        0 => const Alignment(0.0, -0.10),
        1 => const Alignment(-0.14, 0.08),
        2 => const Alignment(0.14, -0.04),
        3 => const Alignment(0.0, 0.14),
        4 => const Alignment(-0.08, -0.06),
        _ => Alignment.center,
      };
}

class ScenicThemeRegistry {
  // --- Original 5 Signature Image Themes (Preserved & Cross-Device Calibrated) ---
  static const velvetCoral = ScenicThemeInfo(
    id: 'velvet_coral',
    badgeLabel: 'CORAL HORIZON',
    title: 'Velvet Horizon',
    subtitle: 'Coral sunset silk & seafoam tide',
    tagline: 'Radiant rose-peach warmth balanced by calm coastal mist.',
    wallpaperAsset: 'assets/images/themes/velvet_coral.jpg',
    accentColor: Color(0xFFC83E3B),
    secondaryColor: Color(0xFF0E7D75),
    tertiaryColor: Color(0xFF8E4D76),
    lightTopVeil: Color(0x52FFF5F2),
    lightMidVeil: Color(0x18FFF5F2),
    lightBottomVeil: Color(0x4CFDF6F4),
    darkTopVeil: Color(0x66140B10),
    darkMidVeil: Color(0x42140B10),
    darkBottomVeil: Color(0x8C0E080C),
  );

  static const amethystDusk = ScenicThemeInfo(
    id: 'amethyst_dusk',
    badgeLabel: 'TWILIGHT VIOLET',
    title: 'Amethyst Dusk',
    subtitle: 'Crescent velvet sky & lilac peaks',
    tagline: 'Deep twilight serenity tuned for unhurried evening clarity.',
    wallpaperAsset: 'assets/images/themes/amethyst_dusk.jpg',
    accentColor: Color(0xFF6242B8),
    secondaryColor: Color(0xFFB33D7B),
    tertiaryColor: Color(0xFF3E6BC4),
    lightTopVeil: Color(0x54FAF6FF),
    lightMidVeil: Color(0x1AF6F1FF),
    lightBottomVeil: Color(0x4EF5EFFD),
    darkTopVeil: Color(0x63100B1E),
    darkMidVeil: Color(0x40120D22),
    darkBottomVeil: Color(0x8A0C0818),
  );

  static const emeraldSanctuary = ScenicThemeInfo(
    id: 'emerald_sanctuary',
    badgeLabel: 'BOTANICAL JADE',
    title: 'Emerald Sanctuary',
    subtitle: 'Misty valley sunbeams & sage ferns',
    tagline: 'Restorative forest stillness that quiets visual noise.',
    wallpaperAsset: 'assets/images/themes/emerald_sanctuary.jpg',
    accentColor: Color(0xFF1A6B50),
    secondaryColor: Color(0xFF9D6114),
    tertiaryColor: Color(0xFF257475),
    lightTopVeil: Color(0x52F2F9F5),
    lightMidVeil: Color(0x18EFF8F3),
    lightBottomVeil: Color(0x4CECF6F0),
    darkTopVeil: Color(0x66091410),
    darkMidVeil: Color(0x400A1712),
    darkBottomVeil: Color(0x8C07110D),
  );

  static const ceruleanTide = ScenicThemeInfo(
    id: 'cerulean_tide',
    badgeLabel: 'AZURE FJORD',
    title: 'Cerulean Tide',
    subtitle: 'Luminous sky aurora & mirror fjord',
    tagline: 'Weightless alpine air and glassy cerulean calm.',
    wallpaperAsset: 'assets/images/themes/cerulean_tide.jpg',
    accentColor: Color(0xFF1068A8),
    secondaryColor: Color(0xFF4757C4),
    tertiaryColor: Color(0xFF0F8287),
    lightTopVeil: Color(0x54F1F8FF),
    lightMidVeil: Color(0x18EEF7FF),
    lightBottomVeil: Color(0x4CEAF4FC),
    darkTopVeil: Color(0x6407111C),
    darkMidVeil: Color(0x40091522),
    darkBottomVeil: Color(0x8C060E18),
  );

  static const solsticeBloom = ScenicThemeInfo(
    id: 'solstice_bloom',
    badgeLabel: 'GOLDEN HOUR',
    title: 'Solstice Bloom',
    subtitle: 'Amber sunbeams & wildflower dusk',
    tagline: 'Warm honeyed glow that keeps daily momentum grounded.',
    wallpaperAsset: 'assets/images/themes/solstice_bloom.jpg',
    accentColor: Color(0xFFA65210),
    secondaryColor: Color(0xFFB33E52),
    tertiaryColor: Color(0xFF39704D),
    lightTopVeil: Color(0x52FDF6EE),
    lightMidVeil: Color(0x18FDF6EE),
    lightBottomVeil: Color(0x4CFAF2E8),
    darkTopVeil: Color(0x66160F09),
    darkMidVeil: Color(0x4217100A),
    darkBottomVeil: Color(0x8C110B07),
  );

  // --- 5 Additional Soothing Signature Image Themes ---
  static const sakuraDawn = ScenicThemeInfo(
    id: 'sakura_dawn',
    badgeLabel: 'BLOSSOM MIST',
    title: 'Sakura Dawn',
    subtitle: 'Drifting petals & misty Zen pond',
    tagline: 'Soft rose-ivory morning hush over mirror-still water.',
    wallpaperAsset: 'assets/images/themes/sakura_dawn.jpg',
    accentColor: Color(0xFFB03A64),
    secondaryColor: Color(0xFF6B5368),
    tertiaryColor: Color(0xFF8C5A3C),
    lightTopVeil: Color(0x4EFFF6F9),
    lightMidVeil: Color(0x18FFF8FA),
    lightBottomVeil: Color(0x4CFAF0F5),
    darkTopVeil: Color(0x68170D13),
    darkMidVeil: Color(0x44170D13),
    darkBottomVeil: Color(0x8E10080D),
    isExpandedPack: true,
  );

  static const moonlitLotus = ScenicThemeInfo(
    id: 'moonlit_lotus',
    badgeLabel: 'SILVER LAGOON',
    title: 'Moonlit Lotus',
    subtitle: 'Tranquil night pond & luminous blooms',
    tagline: 'Peaceful silver moonbeams over deep meditative stillness.',
    wallpaperAsset: 'assets/images/themes/moonlit_lotus.jpg',
    accentColor: Color(0xFF3F51A8),
    secondaryColor: Color(0xFF1E6E78),
    tertiaryColor: Color(0xFF6D4CA8),
    lightTopVeil: Color(0x56F2F5FF),
    lightMidVeil: Color(0x1EF4F7FF),
    lightBottomVeil: Color(0x50EDF2FC),
    darkTopVeil: Color(0x5E0A101E),
    darkMidVeil: Color(0x3A0B1222),
    darkBottomVeil: Color(0x86070C17),
    isExpandedPack: true,
  );

  static const whisperingPines = ScenicThemeInfo(
    id: 'whispering_pines',
    badgeLabel: 'MISTY HIGHLANDS',
    title: 'Whispering Pines',
    subtitle: 'Rolling alpine fog & glassy lake',
    tagline: 'Gentle eucalyptus mist and unhurried mountain calm.',
    wallpaperAsset: 'assets/images/themes/whispering_pines.jpg',
    accentColor: Color(0xFF276354),
    secondaryColor: Color(0xFF6E6235),
    tertiaryColor: Color(0xFF2E6B7E),
    lightTopVeil: Color(0x4EF2F8F5),
    lightMidVeil: Color(0x18F4F9F7),
    lightBottomVeil: Color(0x4AEDF6F2),
    darkTopVeil: Color(0x660A1512),
    darkMidVeil: Color(0x420B1714),
    darkBottomVeil: Color(0x8C07100E),
    isExpandedPack: true,
  );

  static const cashmereDunes = ScenicThemeInfo(
    id: 'cashmere_dunes',
    badgeLabel: 'SILK HORIZON',
    title: 'Cashmere Dunes',
    subtitle: 'Champagne sand & pastel twilight',
    tagline: 'Minimalist desert silk under a diffused peach-lilac sky.',
    wallpaperAsset: 'assets/images/themes/cashmere_dunes.jpg',
    accentColor: Color(0xFF945634),
    secondaryColor: Color(0xFF7A4E6E),
    tertiaryColor: Color(0xFF5D6640),
    lightTopVeil: Color(0x4EFEF7F2),
    lightMidVeil: Color(0x18FEF8F4),
    lightBottomVeil: Color(0x4AFBF2EB),
    darkTopVeil: Color(0x6818110C),
    darkMidVeil: Color(0x441A120D),
    darkBottomVeil: Color(0x8E120C08),
    isExpandedPack: true,
  );

  static const starlightSanctuary = ScenicThemeInfo(
    id: 'starlight_sanctuary',
    badgeLabel: 'CELESTIAL CALM',
    title: 'Starlight Sanctuary',
    subtitle: 'Pastel aurora & mirror-still fjord',
    tagline: 'Dreamy seafoam-and-lavender starlight reflected in calm water.',
    wallpaperAsset: 'assets/images/themes/starlight_sanctuary.jpg',
    accentColor: Color(0xFF0F6E7A),
    secondaryColor: Color(0xFF5D4BB0),
    tertiaryColor: Color(0xFF1E755B),
    lightTopVeil: Color(0x54F0FAFC),
    lightMidVeil: Color(0x1CF2FBFD),
    lightBottomVeil: Color(0x4EEBF7FA),
    darkTopVeil: Color(0x5E07121A),
    darkMidVeil: Color(0x3A08151E),
    darkBottomVeil: Color(0x86050D14),
    isExpandedPack: true,
  );

  static const coreSignatureThemes = [
    velvetCoral,
    amethystDusk,
    emeraldSanctuary,
    ceruleanTide,
    solsticeBloom,
  ];

  static const expandedSignatureThemes = [
    sakuraDawn,
    moonlitLotus,
    whisperingPines,
    cashmereDunes,
    starlightSanctuary,
  ];

  static const signatureThemes = [
    ...coreSignatureThemes,
    ...expandedSignatureThemes,
  ];

  static const all = signatureThemes;

  static List<ScenicThemeInfo> visibleSignatureThemes({
    bool includeExpanded = true,
  }) =>
      includeExpanded ? signatureThemes : coreSignatureThemes;

  static bool isScenic(String id) => all.any((t) => t.id == id);

  static bool isExpandedTheme(String id) =>
      expandedSignatureThemes.any((t) => t.id == id);

  static ScenicThemeInfo forId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => velvetCoral);

  /// Computes a GPU-safe target decode width bounded within all mobile OpenGL/Vulkan
  /// texture limits while remaining crisp across compact 320dp phones through QHD+ displays.
  static int computeSafeDecodeWidth(
    BuildContext context, {
    double? logicalWidth,
    int minPx = 540,
    int maxPx = 1440,
  }) {
    final mq = MediaQuery.maybeOf(context);
    final dpr = (mq?.devicePixelRatio ?? 2.0).clamp(1.0, 3.5);
    final widthDp = logicalWidth ?? mq?.size.width ?? 412.0;
    if (!widthDp.isFinite || widthDp <= 0) return 1080.clamp(minPx, maxPx);
    return (widthDp * dpr).round().clamp(minPx, maxPx);
  }
}

/// Marks whether a parent shell already paints a [ScenicThemeBackdropLayer].
class ScenicThemeBackdropScope extends InheritedWidget {
  final bool hasBackdrop;

  const ScenicThemeBackdropScope({
    super.key,
    required this.hasBackdrop,
    required super.child,
  });

  static bool hasBackdropOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<ScenicThemeBackdropScope>()
            ?.hasBackdrop ??
        false;
  }

  @override
  bool updateShouldNotify(ScenicThemeBackdropScope oldWidget) =>
      hasBackdrop != oldWidget.hasBackdrop;
}

/// Memory-safe, GPU-friendly scenic thumbnail image widget for Theme Studio,
/// Settings, and More cards with automatic gradient fallback.
class ScenicThemeThumbnailImage extends StatelessWidget {
  final ScenicThemeInfo scenic;
  final double? logicalWidth;

  const ScenicThemeThumbnailImage({
    super.key,
    required this.scenic,
    this.logicalWidth,
  });

  @override
  Widget build(BuildContext context) {
    final decodeWidth = ScenicThemeRegistry.computeSafeDecodeWidth(
      context,
      logicalWidth: logicalWidth ?? 220,
      minPx: 240,
      maxPx: 640,
    );

    return Image.asset(
      scenic.wallpaperAsset,
      fit: BoxFit.cover,
      cacheWidth: decodeWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, _, __) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scenic.accentColor,
              scenic.secondaryColor,
              scenic.tertiaryColor,
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Renders the selected scenic theme wallpaper with tuned atmospheric overlays
/// for crisp typography in both Light and Dark mode across all Android GPUs,
/// screen sizes, and resolutions.
///
/// Note: Intentionally avoids wrapping the backdrop in an isolated [RepaintBoundary]
/// (matching [MovieEditionBackdropLayer]) so ancestor-sampling [BackdropFilter]
/// cards never hit blank/black offscreen FBO reads under Skia OpenGL ES on Mali/Adreno GPUs.
class ScenicThemeBackdropLayer extends StatefulWidget {
  final String scenicId;
  final int tabIndex;
  final bool isDark;

  const ScenicThemeBackdropLayer({
    super.key,
    required this.scenicId,
    required this.tabIndex,
    required this.isDark,
  });

  @override
  State<ScenicThemeBackdropLayer> createState() =>
      _ScenicThemeBackdropLayerState();
}

class _ScenicThemeBackdropLayerState extends State<ScenicThemeBackdropLayer> {
  String? _precachedAsset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheActiveWallpaper();
  }

  @override
  void didUpdateWidget(covariant ScenicThemeBackdropLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scenicId != widget.scenicId) {
      _precacheActiveWallpaper();
    }
  }

  void _precacheActiveWallpaper() {
    final info = ScenicThemeRegistry.forId(widget.scenicId);
    final decodeWidth = ScenicThemeRegistry.computeSafeDecodeWidth(context);
    final key = '${info.wallpaperAsset}@$decodeWidth';
    if (_precachedAsset == key) return;
    _precachedAsset = key;
    final provider = ResizeImage.resizeIfNeeded(
      decodeWidth,
      null,
      AssetImage(info.wallpaperAsset),
    );
    precacheImage(provider, context).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = AreteAppearanceTheme.of(context);
    final info = ScenicThemeRegistry.forId(widget.scenicId);
    final baseBg = appearance.solidScaffoldBg;
    final tabAlign = info.getAlignmentForTab(widget.tabIndex);
    final useGrad = appearance.gradientEffects;
    final decodeWidth = ScenicThemeRegistry.computeSafeDecodeWidth(context);

    return ColoredBox(
      color: baseBg,
      child: IgnorePointer(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: SizedBox.expand(
                  key: ValueKey<String>(info.id),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 7.0, sigmaY: 7.0),
                    child: Transform.scale(
                      scale: 1.04,
                      child: Image.asset(
                        info.wallpaperAsset,
                        fit: BoxFit.cover,
                        alignment: tabAlign,
                        cacheWidth: decodeWidth,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (context, _, __) => DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color.lerp(baseBg, info.accentColor, 0.38)!,
                                Color.lerp(baseBg, info.secondaryColor, 0.30)!,
                                Color.lerp(baseBg, info.tertiaryColor, 0.32)!,
                              ],
                              stops: const [0.0, 0.52, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Soft theme-tinted peripheral aura glow shifting gently per tab
              if (useGrad)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: widget.tabIndex.isEven
                          ? const Alignment(0.75, -0.55)
                          : const Alignment(-0.75, -0.45),
                      radius: 1.15,
                      colors: [
                        info.accentColor
                            .withValues(alpha: widget.isDark ? 0.14 : 0.08),
                        info.secondaryColor
                            .withValues(alpha: widget.isDark ? 0.08 : 0.04),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              // Soft sage/cream vertical legibility scrim (18%–25% top & bottom) for crisp text contrast
              DecoratedBox(
                decoration: useGrad
                    ? BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: widget.isDark
                              ? [
                                  const Color(0xFF0E1412).withValues(alpha: 0.48),
                                  info.darkMidVeil.withValues(alpha: 0.32),
                                  info.darkMidVeil.withValues(alpha: 0.36),
                                  const Color(0xFF0B110F).withValues(alpha: 0.62),
                                ]
                              : [
                                  const Color(0xFFF3F7F2).withValues(alpha: 0.34),
                                  const Color(0xFFF6F8F4).withValues(alpha: 0.16),
                                  const Color(0xFFF4F7F2).withValues(alpha: 0.18),
                                  const Color(0xFFEEF4EE).withValues(alpha: 0.38),
                                ],
                          stops: const [0.0, 0.26, 0.72, 1.0],
                        ),
                      )
                    : BoxDecoration(
                        color: widget.isDark
                            ? const Color(0xFF0E1412).withValues(alpha: 0.42)
                            : const Color(0xFFF4F7F3).withValues(alpha: 0.25),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
