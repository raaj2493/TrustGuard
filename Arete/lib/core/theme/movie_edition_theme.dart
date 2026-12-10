import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Enables the restrained glass treatment and chapter styling for the Fifty Shades trilogy.
class MovieEditionTheme extends ThemeExtension<MovieEditionTheme> {
  final bool glassSurfaces;
  final String chapter; // 'grey', 'darker', 'freed'

  const MovieEditionTheme({
    this.glassSurfaces = false,
    this.chapter = 'grey',
  });

  static bool isMovieEdition(String palette) =>
      palette == 'fifty_shades_movie' ||
      palette == 'fifty_shades_grey' ||
      palette == 'fifty_shades_darker' ||
      palette == 'fifty_shades_freed';

  @override
  MovieEditionTheme copyWith({bool? glassSurfaces, String? chapter}) =>
      MovieEditionTheme(
        glassSurfaces: glassSurfaces ?? this.glassSurfaces,
        chapter: chapter ?? this.chapter,
      );

  @override
  MovieEditionTheme lerp(ThemeExtension<MovieEditionTheme>? other, double t) {
    if (other is! MovieEditionTheme) return this;
    return MovieEditionTheme(
      glassSurfaces: t < 0.5 ? glassSurfaces : other.glassSurfaces,
      chapter: t < 0.5 ? chapter : other.chapter,
    );
  }
}

/// Metadata, quotes, and asset maps for each chapter of the Fifty Shades trilogy.
class MovieChapterInfo {
  final String id;
  final String chapterNumber;
  final String title;
  final String subtitle;
  final String quote;
  final String subQuote;
  final String heroBanner;
  final String stillImage;
  final Color accentColor;
  final Color secondaryColor;
  final String anaSuite;
  final String christianSuite;

  const MovieChapterInfo({
    required this.id,
    required this.chapterNumber,
    required this.title,
    required this.subtitle,
    required this.quote,
    required this.subQuote,
    required this.heroBanner,
    required this.stillImage,
    required this.accentColor,
    required this.secondaryColor,
    required this.anaSuite,
    required this.christianSuite,
  });

  String getWallpaperForTab(int tabIndex) => switch (id) {
        'fifty_shades_darker' => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_hero_banner.jpg',
            1 => 'assets/images/fifty_shades_scene_embrace.jpg',
            2 => 'assets/images/fifty_shades_scene_mask.jpg',
            3 => 'assets/images/fifty_shades_poster_christian.jpg',
            _ => 'assets/images/fifty_shades_couple_hero.jpg',
          },
        'fifty_shades_freed' => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_scene_freed.jpg',
            1 => 'assets/images/fifty_shades_ana.jpg',
            2 => 'assets/images/fifty_shades_couple_hero.jpg',
            3 => 'assets/images/fifty_shades_scene_embrace.jpg',
            _ => 'assets/images/fifty_shades_scene_freed.jpg',
          },
        _ => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_couple_hero.jpg',
            1 => 'assets/images/fifty_shades_poster_christian.jpg',
            2 => 'assets/images/fifty_shades_scene_embrace.jpg',
            3 => 'assets/images/fifty_shades_christian.jpg',
            _ => 'assets/images/fifty_shades_ana.jpg',
          },
      };

  Alignment getAlignmentForTab(int tabIndex) => switch (id) {
        'fifty_shades_darker' => switch (tabIndex) {
            0 => const Alignment(0.0, -0.10),
            1 => const Alignment(0.08, 0.35),
            2 => const Alignment(0.0, 0.0),
            3 => const Alignment(0.0, -0.15),
            _ => const Alignment(-0.56, -0.05),
          },
        'fifty_shades_freed' => switch (tabIndex) {
            0 => const Alignment(-0.12, -0.12),
            1 => const Alignment(-0.34, -0.10),
            2 => const Alignment(-0.56, -0.05),
            3 => const Alignment(0.08, 0.35),
            _ => const Alignment(-0.12, -0.12),
          },
        _ => switch (tabIndex) {
            0 => const Alignment(-0.56, -0.05),
            1 => const Alignment(0.0, -0.15),
            2 => const Alignment(0.08, 0.35),
            3 => const Alignment(0.0, -0.10),
            _ => const Alignment(-0.34, -0.10),
          },
      };

  String getCoupleStillForTab(int tabIndex) => switch (id) {
        'fifty_shades_darker' => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_scene_mask.jpg',
            1 => 'assets/images/fifty_shades_scene_embrace.jpg',
            2 => 'assets/images/fifty_shades_couple_hero.jpg',
            3 => 'assets/images/fifty_shades_scene_mask.jpg',
            _ => 'assets/images/fifty_shades_poster_christian.jpg',
          },
        'fifty_shades_freed' => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_scene_freed.jpg',
            1 => 'assets/images/fifty_shades_ana.jpg',
            2 => 'assets/images/fifty_shades_scene_freed.jpg',
            3 => 'assets/images/fifty_shades_couple_hero.jpg',
            _ => 'assets/images/fifty_shades_hero_banner.jpg',
          },
        _ => switch (tabIndex) {
            0 => 'assets/images/fifty_shades_couple_hero.jpg',
            1 => 'assets/images/fifty_shades_poster_christian.jpg',
            2 => 'assets/images/fifty_shades_scene_embrace.jpg',
            3 => 'assets/images/fifty_shades_ana.jpg',
            _ => 'assets/images/fifty_shades_christian.jpg',
          },
      };
}

class MovieTrilogyRegistry {
  static const grey = MovieChapterInfo(
    id: 'fifty_shades_grey',
    chapterNumber: 'CHAPTER I — GREY',
    title: 'Fifty Shades of Grey',
    subtitle: 'Escala Penthouse & Christian’s World',
    quote: '“Mr. Grey will see you now.”',
    subQuote: '“I exercise control in all things.”',
    heroBanner: 'assets/images/fifty_shades_hero_banner.jpg',
    stillImage: 'assets/images/fifty_shades_couple_hero.jpg',
    accentColor: Color(0xFFE63946),
    secondaryColor: Color(0xFFD5D6DC),
    anaSuite: 'Ana • Silver Suite',
    christianSuite: 'Christian • Crimson Silk',
  );

  static const darker = MovieChapterInfo(
    id: 'fifty_shades_darker',
    chapterNumber: 'CHAPTER II — DARKER',
    title: 'Fifty Shades Darker',
    subtitle: 'Masquerade Ball & Seduction',
    quote: '“No more rules. Just progress.”',
    subQuote: '“Every fairytale has a dark side.”',
    heroBanner: 'assets/images/fifty_shades_scene_mask.jpg',
    stillImage: 'assets/images/fifty_shades_scene_embrace.jpg',
    accentColor: Color(0xFF9E1B32),
    secondaryColor: Color(0xFFE8D5B5),
    anaSuite: 'Ana • Masquerade Lace',
    christianSuite: 'Christian • Noir Velvet',
  );

  static const freed = MovieChapterInfo(
    id: 'fifty_shades_freed',
    chapterNumber: 'CHAPTER III — FREED',
    title: 'Fifty Shades Freed',
    subtitle: 'Aspen & Sunset Freedom',
    quote: '“Laters, baby.”',
    subQuote: '“Don’t miss the climax.”',
    heroBanner: 'assets/images/fifty_shades_scene_freed.jpg',
    stillImage: 'assets/images/fifty_shades_ana.jpg',
    accentColor: Color(0xFFD6336C),
    secondaryColor: Color(0xFFDAD6D8),
    anaSuite: 'Ana • Rose Gold Silk',
    christianSuite: 'Christian • Platinum Slate',
  );

  static const all = [grey, darker, freed];

  static MovieChapterInfo forId(String id) {
    if (id == 'fifty_shades_darker' || id == 'darker') return darker;
    if (id == 'fifty_shades_freed' || id == 'freed') return freed;
    return grey;
  }

  static MovieChapterInfo getChapter(String chapter) => forId(chapter);
}

/// Original, lightweight vector wallpaper: Seattle at night with a silver tie
/// and crimson rose. It is painted only while this theme is selected.
class MovieEditionWallpaper extends CustomPainter {
  final bool isDark;
  final int tabIndex;
  final String chapter;

  const MovieEditionWallpaper({
    required this.isDark,
    this.tabIndex = 0,
    this.chapter = 'grey',
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintAtmosphere(canvas, size);
  }

  void _paintAtmosphere(Canvas canvas, Size size) {
    final highlightX = switch (tabIndex) {
      0 => .72,
      1 => .34,
      2 => .82,
      3 => .18,
      _ => .58,
    };
    final primaryGlow = switch (chapter) {
      'darker' => const Color(0x709E1B32),
      'freed' => const Color(0x70FF5C8A),
      _ => const Color(0x68E63946),
    };
    final secondaryGlow = switch (chapter) {
      'darker' => const Color(0x58E8D5B5),
      'freed' => const Color(0x58F2C6B8),
      _ => const Color(0x58AEB8CF),
    };
    final glows = [
      (
        Offset(size.width * highlightX, size.height * .32),
        size.width * .85,
        primaryGlow,
      ),
      (
        Offset(size.width * .18, size.height * .76),
        size.width * .62,
        secondaryGlow,
      ),
      (
        Offset(size.width * .52, size.height * .56),
        size.width * .42,
        const Color(0x3CD5D6E4),
      ),
    ];
    for (final (center, radius, color) in glows) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(center, radius, [
            color,
            color.withValues(alpha: color.a * .28),
            Colors.transparent,
          ], const [0.0, 0.72, 1.0]),
      );
    }

    // Soft moonlit & silk-rose atmospheric luminescence
    final bokehColorA = chapter == 'darker'
        ? const Color(0x52E8D5B5)
        : chapter == 'freed'
            ? const Color(0x52FFB8CA)
            : const Color(0x4CE63946);
    final bokehColorB = const Color(0x4EE8ECF6);
    final bokeh = <(double, double, double, Color)>[
      (.14, .22, 9, bokehColorA),
      (.36, .42, 6, bokehColorB),
      (.58, .15, 7.5, bokehColorA),
      (.86, .34, 11, bokehColorB),
      (.72, .64, 6.5, bokehColorA),
      (.24, .78, 8.5, bokehColorB),
      (.92, .74, 7, bokehColorA),
    ];
    for (final (x, y, radius, color) in bokeh) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        radius,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }

    // Serene flowing silk light ribbons instead of hard diagonal lines
    final silkColor = (isDark ? Colors.white : const Color(0xFF4A4E5A))
        .withValues(alpha: isDark ? .038 : .045);
    final silkPaint = Paint()
      ..color = silkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);

    final silkRibbon1 = Path()
      ..moveTo(-size.width * .12, size.height * .26)
      ..quadraticBezierTo(
        size.width * .38,
        size.height * .08,
        size.width * 1.12,
        size.height * .36,
      );
    canvas.drawPath(silkRibbon1, silkPaint);

    final silkRibbon2 = Path()
      ..moveTo(-size.width * .08, size.height * .82)
      ..quadraticBezierTo(
        size.width * .56,
        size.height * .62,
        size.width * 1.10,
        size.height * .88,
      );
    canvas.drawPath(silkRibbon2, silkPaint);
  }

  @override
  bool shouldRepaint(covariant MovieEditionWallpaper oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.tabIndex != tabIndex ||
      oldDelegate.chapter != chapter;
}

/// Marks whether a full-screen [MovieEditionBackdropLayer] is already painted behind a route.
class MovieEditionBackdropScope extends InheritedWidget {
  final bool hasBackdrop;

  const MovieEditionBackdropScope({
    super.key,
    required this.hasBackdrop,
    required super.child,
  });

  static bool hasBackdropOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MovieEditionBackdropScope>()
            ?.hasBackdrop ??
        false;
  }

  @override
  bool updateShouldNotify(MovieEditionBackdropScope oldWidget) =>
      hasBackdrop != oldWidget.hasBackdrop;
}

/// Shared Fifty Shades cinematic wallpaper, luminous contrast vignette, and bokeh overlay.
class MovieEditionBackdropLayer extends StatelessWidget {
  final String colorPalette;
  final String chapter;
  final int tabIndex;
  final bool isDark;

  const MovieEditionBackdropLayer({
    super.key,
    required this.colorPalette,
    required this.chapter,
    required this.tabIndex,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final chapterInfo = MovieTrilogyRegistry.forId(colorPalette);
    return ColoredBox(
      color: isDark ? const Color(0xFF0A090F) : const Color(0xFFF6F2F4),
      child: IgnorePointer(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                child: SizedBox.expand(
                  key: ValueKey<String>('${colorPalette}_$tabIndex'),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: 1.6,
                      sigmaY: 1.6,
                      tileMode: TileMode.clamp,
                    ),
                    child: Image.asset(
                      chapterInfo.getWallpaperForTab(tabIndex),
                      fit: BoxFit.cover,
                      alignment: chapterInfo.getAlignmentForTab(tabIndex),
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: isDark
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0x6E08060D),
                            const Color(0x4609070F),
                            chapterInfo.accentColor.withValues(alpha: 0.11),
                            const Color(0xA407050C),
                          ],
                          stops: const [0.0, 0.32, 0.68, 1.0],
                        )
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0x9EFBF9FB),
                            const Color(0x7CFFFFFF),
                            chapterInfo.accentColor.withValues(alpha: 0.055),
                            const Color(0xA8F5F0F4),
                          ],
                          stops: const [0.0, 0.34, 0.70, 1.0],
                        ),
                ),
              ),
              CustomPaint(
                painter: MovieEditionWallpaper(
                  isDark: isDark,
                  tabIndex: tabIndex,
                  chapter: chapter,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
