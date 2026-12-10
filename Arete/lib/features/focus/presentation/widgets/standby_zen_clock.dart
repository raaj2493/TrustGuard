import 'package:flutter/material.dart';

/// Theme-matched vibrant multi-digit color palette for pure-black (#000000)
/// StandBy Zen Mode clocks.
class StandByThemeColors {
  final List<Color> digitColors;
  final Color colonColor;
  final Color completeAccent;

  const StandByThemeColors({
    required this.digitColors,
    required this.colonColor,
    required this.completeAccent,
  });

  static StandByThemeColors forPalette(String palette) {
    final resolved = switch (palette) {
      'ocean_sunrise' => 'nordic_frost',
      'berry_lavender' || 'candy_pop' => 'sakura_blossom',
      'cyber_lime' => 'cyberpunk_neon',
      'royal_amethyst' => 'midnight_orchid',
      'desert_bloom' => 'sunset_terracotta',
      'glacier_dream' => 'nordic_frost',
      'aurora_mint' => 'sage_coral',
      'fifty_shades_movie' => 'fifty_shades_grey',
      _ => palette,
    };

    return switch (resolved) {
      'fifty_shades_grey' => const StandByThemeColors(
        digitColors: [
          Color(0xFFF43F5E), // Crimson silk
          Color(0xFFE2E8F0), // Platinum mist
          Color(0xFFFB7185), // Rose coral
          Color(0xFFC084FC), // Velvet orchid
        ],
        colonColor: Color(0xCCECEFF4),
        completeAccent: Color(0xFFF43F5E),
      ),
      'fifty_shades_darker' => const StandByThemeColors(
        digitColors: [
          Color(0xFFE11D48), // Ruby velvet
          Color(0xFFF3D5A5), // Champagne gold
          Color(0xFFC084FC), // Masquerade plum
          Color(0xFFFB7185), // Dusk rose
        ],
        colonColor: Color(0xCCF5E6D3),
        completeAccent: Color(0xFFF3D5A5),
      ),
      'fifty_shades_freed' => const StandByThemeColors(
        digitColors: [
          Color(0xFFF263B8), // Flamingo pink
          Color(0xFF8B8DF8), // Periwinkle iris
          Color(0xFFB535B8), // Magenta violet
          Color(0xFFF472B6), // Warm rosewood
        ],
        colonColor: Color(0xCCDCDCE8),
        completeAccent: Color(0xFFF263B8),
      ),
      'velvet_coral' => const StandByThemeColors(
        digitColors: [
          Color(0xFFFF8C82), // Sunset coral
          Color(0xFF5EEAD4), // Seafoam mist
          Color(0xFFFFC1A6), // Champagne peach
          Color(0xFFF3B4D4), // Rose quartz
        ],
        colonColor: Color(0xCCFFE4E0),
        completeAccent: Color(0xFFFF8C82),
      ),
      'amethyst_dusk' => const StandByThemeColors(
        digitColors: [
          Color(0xFFC9B0FF), // Twilight violet
          Color(0xFFFF95CA), // Orchid blush
          Color(0xFF91B8FF), // Celestial periwinkle
          Color(0xFFE7DAFF), // Moonlit pearl
        ],
        colonColor: Color(0xCCF2EBFF),
        completeAccent: Color(0xFFC9B0FF),
      ),
      'emerald_sanctuary' => const StandByThemeColors(
        digitColors: [
          Color(0xFF64E2AE), // Luminous jade
          Color(0xFFF6C06B), // Sunbeam honey
          Color(0xFF7BE3D9), // Mist celadon
          Color(0xFFA3F7C7), // New leaf
        ],
        colonColor: Color(0xCCD5FBE7),
        completeAccent: Color(0xFF64E2AE),
      ),
      'cerulean_tide' => const StandByThemeColors(
        digitColors: [
          Color(0xFF63D4F7), // Fjord cyan
          Color(0xFFA2AEFF), // Periwinkle sky
          Color(0xFF72F2DF), // Aurora aqua
          Color(0xFFBBEAFF), // Glacial mist
        ],
        colonColor: Color(0xCCD6F5FF),
        completeAccent: Color(0xFF63D4F7),
      ),
      'solstice_bloom' => const StandByThemeColors(
        digitColors: [
          Color(0xFFFFC164), // Honey gold
          Color(0xFFFF97A5), // Rose sunset
          Color(0xFF83D9A0), // Meadow sage
          Color(0xFFFFDFA6), // Golden mist
        ],
        colonColor: Color(0xCCFFEBD0),
        completeAccent: Color(0xFFFFC164),
      ),
      'sakura_dawn' => const StandByThemeColors(
        digitColors: [
          Color(0xFFFFA6C5), // Blossom pink
          Color(0xFFFADCE7), // Dawn mist
          Color(0xFFE6BDD8), // Soft wisteria
          Color(0xFFF5C9A8), // Warm sunrise
        ],
        colonColor: Color(0xCCFFE3ED),
        completeAccent: Color(0xFFFFA6C5),
      ),
      'moonlit_lotus' => const StandByThemeColors(
        digitColors: [
          Color(0xFFB4C5FF), // Moonlit periwinkle
          Color(0xFF7CE2EC), // Lagoon aqua
          Color(0xFFD6BAFF), // Lotus iris
          Color(0xFFE8EDFF), // Silver pearl
        ],
        colonColor: Color(0xCCE8EDFF),
        completeAccent: Color(0xFFB4C5FF),
      ),
      'whispering_pines' => const StandByThemeColors(
        digitColors: [
          Color(0xFF8BE3C8), // Eucalyptus mist
          Color(0xFFE8D59B), // Horizon gold
          Color(0xFF8BD8EE), // Alpine lake
          Color(0xFFDCFAF0), // Soft sage
        ],
        colonColor: Color(0xCCDCFAF0),
        completeAccent: Color(0xFF8BE3C8),
      ),
      'cashmere_dunes' => const StandByThemeColors(
        digitColors: [
          Color(0xFFF7BC99), // Champagne sand
          Color(0xFFEAB5DB), // Pastel twilight
          Color(0xFFC7D49E), // Desert sage
          Color(0xFFFFECE0), // Warm silk
        ],
        colonColor: Color(0xCCFFECE0),
        completeAccent: Color(0xFFF7BC99),
      ),
      'starlight_sanctuary' => const StandByThemeColors(
        digitColors: [
          Color(0xFF6FE7F2), // Aurora aqua
          Color(0xFFC8BCFF), // Celestial lavender
          Color(0xFF7FE8C4), // Seafoam ribbon
          Color(0xFFD9FAFE), // Starlight ice
        ],
        colonColor: Color(0xCCD9FAFE),
        completeAccent: Color(0xFF6FE7F2),
      ),
      'sage_coral' => const StandByThemeColors(
        digitColors: [
          Color(0xFF6AD47B), // Fresh StandBy mint
          Color(0xFF86EFAC), // Pastel leaf
          Color(0xFFFCA584), // Warm coral
          Color(0xFF4ADE80), // Sage Emerald
        ],
        colonColor: Color(0xCCDCFCE7),
        completeAccent: Color(0xFF6AD47B),
      ),
      'sunset_terracotta' => const StandByThemeColors(
        digitColors: [
          Color(0xFFF9735B), // Tuscan terracotta
          Color(0xFFFBBF77), // Golden apricot
          Color(0xFFFDE08D), // Warm oat glow
          Color(0xFFEC6F66), // Sunbaked rose
        ],
        colonColor: Color(0xCCFEF3C7),
        completeAccent: Color(0xFFFBBF77),
      ),
      'sakura_blossom' => const StandByThemeColors(
        digitColors: [
          Color(0xFFF472B6), // Sakura pink
          Color(0xFFA5B4FC), // Blossom lavender
          Color(0xFFD946EF), // Electric orchid
          Color(0xFFFDA4AF), // Petal blush
        ],
        colonColor: Color(0xCCFCE7F3),
        completeAccent: Color(0xFFF472B6),
      ),
      'nordic_frost' => const StandByThemeColors(
        digitColors: [
          Color(0xFF60A5FA), // Nordic sky
          Color(0xFF5EEAD4), // Glacier aqua
          Color(0xFF93C5FD), // Pale fjord ice
          Color(0xFF38BDF8), // Aurora azure
        ],
        colonColor: Color(0xCCE0F2FE),
        completeAccent: Color(0xFF60A5FA),
      ),
      'cyberpunk_neon' => const StandByThemeColors(
        digitColors: [
          Color(0xFF84CC16), // Vibrant chartreuse
          Color(0xFFA3E635), // Luminous lime
          Color(0xFF4ADE80), // Matcha mint
          Color(0xFFBEF264), // Neon cream green
        ],
        colonColor: Color(0xCCE8F5D4),
        completeAccent: Color(0xFFA3E635),
      ),
      'obsidian_minimal' => const StandByThemeColors(
        digitColors: [
          Color(0xFFFFFFFF), // Pure OLED white
          Color(0xFFD4D4D8), // Titanium mist
          Color(0xFFA1A1AA), // Smoked silver
          Color(0xFFF4F4F5), // Crisp pearl
        ],
        colonColor: Color(0xCCA1A1AA),
        completeAccent: Color(0xFFFFFFFF),
      ),
      'midnight_orchid' => const StandByThemeColors(
        digitColors: [
          Color(0xFFC084FC), // Amethyst
          Color(0xFF818CF8), // Indigo glow
          Color(0xFFE879F9), // Neon plum
          Color(0xFFA78BFA), // Twilight lilac
        ],
        colonColor: Color(0xCCEDE9FE),
        completeAccent: Color(0xFFC084FC),
      ),
      _ => const StandByThemeColors(
        digitColors: [
          Color(0xFF6AD47B),
          Color(0xFF86EFAC),
          Color(0xFFFCA584),
          Color(0xFF4ADE80),
        ],
        colonColor: Color(0xCCDCFCE7),
        completeAccent: Color(0xFF6AD47B),
      ),
    };
  }
}

/// StandBy-inspired bubbly multi-color digital Focus countdown clock rendered
/// cleanly in both wide horizontal Desk StandBy and bold stacked Portrait views.
class StandByZenClock extends StatelessWidget {
  final String formattedTime;
  final String colorPalette;
  final bool isPaused;
  final bool isCompleted;

  const StandByZenClock({
    super.key,
    required this.formattedTime,
    required this.colorPalette,
    this.isPaused = false,
    this.isCompleted = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = StandByThemeColors.forPalette(colorPalette);
    final dimFactor = isPaused ? 0.72 : 1.0;

    return Semantics(
      label: formattedTime,
      value: formattedTime,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
          final maxH = constraints.maxHeight.isFinite ? constraints.maxHeight : 640.0;
          final isWide = maxW > maxH * 1.05;

          final segments = formattedTime.split(':');
          // Support both MM:SS and HH:MM:SS cleanly
          if (isWide || segments.length >= 3) {
            return _buildHorizontalStandBy(
              maxW: maxW,
              maxH: maxH,
              formattedTime: formattedTime,
              palette: palette,
              dimFactor: dimFactor,
            );
          }

          final topDigits = segments.isNotEmpty ? segments[0] : '00';
          final bottomDigits = segments.length > 1 ? segments[1] : '00';
          return _buildStackedPortraitStandBy(
            maxW: maxW,
            maxH: maxH,
            topDigits: topDigits,
            bottomDigits: bottomDigits,
            palette: palette,
            dimFactor: dimFactor,
          );
        },
      ),
    );
  }

  Widget _buildHorizontalStandBy({
    required double maxW,
    required double maxH,
    required String formattedTime,
    required StandByThemeColors palette,
    required double dimFactor,
  }) {
    final chars = formattedTime.split('');
    final digitCount = chars.where((c) => c != ':').length.clamp(1, 8);
    final colonCount = chars.where((c) => c == ':').length;
    // Logical aspect ratio: each digit is 100w x 140h, colon is 26w x 140h
    // With playful slight negative overlap margins between glyphs.
    final totalUnitsW = (digitCount * 88.0) + (colonCount * 16.0);
    final scaleByW = (maxW * 0.90) / totalUnitsW;
    final scaleByH = (maxH * 0.80) / 140.0;
    final unit = scaleByW < scaleByH ? scaleByW : scaleByH;

    final digitW = 100.0 * unit;
    final digitH = 140.0 * unit;
    final colonW = 30.0 * unit;

    var colorIndex = 0;
    final children = <Widget>[];
    for (var i = 0; i < chars.length; i++) {
      final ch = chars[i];
      if (ch == ':') {
        children.add(
          Transform.translate(
            offset: Offset(0, 0),
            child: SizedBox(
              width: colonW,
              height: digitH,
              child: CustomPaint(
                painter: _StandByColonPainter(
                  color: palette.colonColor.withValues(
                    alpha: palette.colonColor.a * dimFactor,
                  ),
                ),
              ),
            ),
          ),
        );
      } else {
        final rawColor =
            palette.digitColors[colorIndex % palette.digitColors.length];
        colorIndex++;
        final color = rawColor.withValues(alpha: rawColor.a * dimFactor);
        children.add(
          SizedBox(
            width: digitW,
            height: digitH,
            child: CustomPaint(
              painter: _StandByDigitPainter(digit: ch, color: color),
            ),
          ),
        );
      }
    }

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: _applyTightOverlap(children, chars),
        ),
      ),
    );
  }

  Widget _buildStackedPortraitStandBy({
    required double maxW,
    required double maxH,
    required String topDigits,
    required String bottomDigits,
    required StandByThemeColors palette,
    required double dimFactor,
  }) {
    final maxRowChars = topDigits.length > bottomDigits.length
        ? topDigits.length
        : bottomDigits.length;
    final rowUnitsW = (maxRowChars.clamp(2, 4) * 90.0);
    // 2 vertical digit rows + tight center colon divider (140 + 26 + 140 = 306 units tall)
    final scaleByW = (maxW * 0.84) / rowUnitsW;
    final scaleByH = (maxH * 0.72) / 304.0;
    final unit = scaleByW < scaleByH ? scaleByW : scaleByH;

    final digitW = 100.0 * unit;
    final digitH = 140.0 * unit;

    Widget buildDigitRow(String str, int startColorOffset) {
      final chars = str.split('');
      final rowWidgets = <Widget>[];
      for (var i = 0; i < chars.length; i++) {
        final raw =
            palette.digitColors[(startColorOffset + i) % palette.digitColors.length];
        rowWidgets.add(
          SizedBox(
            width: digitW,
            height: digitH,
            child: CustomPaint(
              painter: _StandByDigitPainter(
                digit: chars[i],
                color: raw.withValues(alpha: raw.a * dimFactor),
              ),
            ),
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in rowWidgets)
            Align(
              widthFactor: 0.88,
              child: item,
            ),
        ],
      );
    }

    final dotSize = (13.0 * unit).clamp(7.0, 20.0);
    final dotColor = palette.colonColor.withValues(
      alpha: palette.colonColor.a * dimFactor,
    );

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildDigitRow(topDigits, 0),
            SizedBox(height: 6.0 * unit),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: dotSize * 1.15),
                Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6.0 * unit),
            buildDigitRow(bottomDigits, 2),
          ],
        ),
      ),
    );
  }

  List<Widget> _applyTightOverlap(
    List<Widget> widgets,
    List<String> chars,
  ) {
    if (widgets.isEmpty) return widgets;
    return [
      for (var i = 0; i < widgets.length; i++)
        Align(
          widthFactor: chars[i] == ':' ? 0.50 : 0.87,
          child: widgets[i],
        ),
    ];
  }
}

class _StandByColonPainter extends CustomPainter {
  final Color color;

  const _StandByColonPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 30.0;
    final sy = size.height / 140.0;
    final r = 11.0 * ((sx + sy) * 0.5);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(size.width * 0.5, 48.0 * sy), r, paint);
    canvas.drawCircle(Offset(size.width * 0.5, 94.0 * sy), r, paint);
  }

  @override
  bool shouldRepaint(covariant _StandByColonPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _StandByDigitPainter extends CustomPainter {
  final String digit;
  final Color color;

  const _StandByDigitPainter({required this.digit, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100.0;
    final sy = size.height / 140.0;
    canvas.save();
    canvas.scale(sx, sy);

    final strokePaint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 25.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = _buildGlyphPath(digit);
    canvas.drawPath(path, strokePaint);
    canvas.restore();
  }

  Path _buildGlyphPath(String d) {
    final p = Path();
    switch (d) {
      case '0':
        p.addRRect(
          RRect.fromLTRBR(21, 20, 79, 120, const Radius.circular(29)),
        );
        break;
      case '1':
        p.moveTo(27, 41);
        p.lineTo(54, 20);
        p.lineTo(54, 120);
        break;
      case '2':
        p.moveTo(22, 46);
        p.cubicTo(22, 18, 78, 18, 78, 45);
        p.cubicTo(78, 67, 46, 86, 21, 118);
        p.lineTo(79, 118);
        break;
      case '3':
        p.moveTo(24, 34);
        p.cubicTo(36, 16, 78, 18, 76, 44);
        p.cubicTo(76, 61, 58, 68, 45, 68);
        p.cubicTo(64, 68, 80, 78, 78, 96);
        p.cubicTo(78, 122, 34, 124, 22, 106);
        break;
      case '4':
        p.moveTo(63, 118);
        p.lineTo(63, 22);
        p.lineTo(20, 88);
        p.lineTo(82, 88);
        break;
      case '5':
        p.moveTo(75, 20);
        p.lineTo(27, 20);
        p.lineTo(24, 63);
        p.cubicTo(35, 53, 78, 57, 78, 87);
        p.cubicTo(78, 119, 36, 124, 22, 108);
        break;
      case '6':
        p.moveTo(64, 20);
        p.cubicTo(34, 24, 20, 54, 20, 86);
        p.addOval(const Rect.fromLTRB(20, 62, 80, 120));
        break;
      case '7':
        p.moveTo(21, 20);
        p.lineTo(79, 20);
        p.cubicTo(64, 52, 46, 86, 38, 118);
        break;
      case '8':
        p.addOval(const Rect.fromLTRB(24, 20, 76, 68));
        p.addOval(const Rect.fromLTRB(20, 68, 80, 120));
        break;
      case '9':
        p.addOval(const Rect.fromLTRB(20, 20, 80, 78));
        p.moveTo(79, 48);
        p.cubicTo(81, 82, 62, 112, 34, 120);
        break;
      default:
        p.addRRect(
          RRect.fromLTRBR(21, 20, 79, 120, const Radius.circular(29)),
        );
    }
    return p;
  }

  @override
  bool shouldRepaint(covariant _StandByDigitPainter oldDelegate) =>
      oldDelegate.digit != digit || oldDelegate.color != color;
}
