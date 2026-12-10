import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import 'arete_appearance_theme.dart';
import 'movie_edition_theme.dart';
import 'scenic_theme_extension.dart';

class AppTheme {
  static ThemeData get lightTheme =>
      getTheme(palette: 'sage_coral', isDark: false);
  static ThemeData get darkTheme =>
      getTheme(palette: 'sage_coral', isDark: true);

  static ThemeData getTheme({
    String palette = 'sage_coral',
    bool isDark = false,
    bool gradientEffects = true,
    bool glassmorphismEffects = true,
    bool enhancedTypographyUi = true,
  }) {
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    // Map backwards-compatible names
    String resolvedPalette = palette;
    if (palette == 'ocean_sunrise') resolvedPalette = 'nordic_frost';
    if (palette == 'berry_lavender') resolvedPalette = 'sakura_blossom';
    if (palette == 'candy_pop') resolvedPalette = 'sakura_blossom';
    if (palette == 'cyber_lime') resolvedPalette = 'cyberpunk_neon';
    if (palette == 'royal_amethyst') resolvedPalette = 'midnight_orchid';
    if (palette == 'desert_bloom') resolvedPalette = 'sunset_terracotta';
    if (palette == 'glacier_dream') resolvedPalette = 'nordic_frost';
    if (palette == 'aurora_mint') resolvedPalette = 'sage_coral';
    if (palette == 'fifty_shades_movie') resolvedPalette = 'fifty_shades_grey';

    final isMovieEdition = resolvedPalette == 'fifty_shades_grey' ||
        resolvedPalette == 'fifty_shades_darker' ||
        resolvedPalette == 'fifty_shades_freed';

    final isScenicTheme = ScenicThemeRegistry.isScenic(resolvedPalette);

    final movieChapter = switch (resolvedPalette) {
      'fifty_shades_darker' => 'darker',
      'fifty_shades_freed' => 'freed',
      _ => 'grey',
    };

    final Color bg;
    final Color surface;
    final Color surfaceContainer;
    final Color surfaceContainerHighest;
    final Color primary;
    final Color primaryContainer;
    final Color onPrimary;
    final Color onPrimaryContainer;
    final Color secondary;
    final Color secondaryContainer;
    final Color onSecondary;
    final Color tertiary;
    final Color onTertiary;
    final Color outline;
    final Color onSurface;
    final Color textMuted;

    if (!isDark) {
      switch (resolvedPalette) {
        case 'obsidian_minimal':
          bg = AppColors.obsidianBgLight;
          surface = AppColors.obsidianSurfaceLight;
          surfaceContainer = const Color(0xFFF0F0F3);
          surfaceContainerHighest = AppColors.obsidianPrimaryContainerLight;
          primary = AppColors.obsidianPrimaryLight;
          primaryContainer = AppColors.obsidianPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF18181B);
          secondary = const Color(0xFF3F3F46);
          secondaryContainer = const Color(0xFFE4E4E8);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF52525B);
          onTertiary = Colors.white;
          outline = const Color(0xFFD4D4DC);
          onSurface = const Color(0xFF111114);
          textMuted = const Color(0xFF52525B);
          break;

        case 'candy_pop':
          bg = AppColors.candyBgLight;
          surface = const Color(0xFFF7F2F3);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFEFE6E8);
          primary = AppColors.candyPrimaryLight;
          primaryContainer = AppColors.candyPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF38151D);
          secondary = AppColors.candySecondaryLight;
          secondaryContainer = AppColors.candySecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = AppColors.candyTertiaryLight;
          onTertiary = Colors.white;
          outline = const Color(0xFFE4D2D6);
          onSurface = const Color(0xFF26171B);
          textMuted = const Color(0xFF6B535A);
          break;

        case 'retro_synthwave':
          bg = AppColors.synthBgLight;
          surface = const Color(0xFFF1EFF8);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFE7E3F1);
          primary = AppColors.synthPrimaryLight;
          primaryContainer = AppColors.synthPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF221C3D);
          secondary = AppColors.synthSecondaryLight;
          secondaryContainer = AppColors.synthSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = const Color(0xFF6B5876);
          onTertiary = Colors.white;
          outline = const Color(0xFFD6D1E8);
          onSurface = const Color(0xFF1E1A2D);
          textMuted = const Color(0xFF60597A);
          break;

        case 'sakura_blossom':
          bg = AppColors.sakuraBgLight;
          surface = const Color(0xFFF8F0F3);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFEFE5E9);
          primary = AppColors.sakuraPrimaryLight;
          primaryContainer = AppColors.sakuraPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF3D131F);
          secondary = AppColors.sakuraSecondaryLight;
          secondaryContainer = AppColors.sakuraSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = const Color(0xFF825867);
          onTertiary = Colors.white;
          outline = const Color(0xFFE6D0D8);
          onSurface = const Color(0xFF25151B);
          textMuted = const Color(0xFF6E535C);
          break;

        case 'nordic_frost':
          bg = AppColors.nordicBgLight;
          surface = const Color(0xFFEDF3F5);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFE0EAEF);
          primary = AppColors.nordicPrimaryLight;
          primaryContainer = AppColors.nordicPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF112430);
          secondary = AppColors.nordicSecondaryLight;
          secondaryContainer = AppColors.nordicSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = const Color(0xFF506B7B);
          onTertiary = Colors.white;
          outline = const Color(0xFFCBD8DF);
          onSurface = const Color(0xFF111E26);
          textMuted = const Color(0xFF506471);
          break;

        case 'sunset_terracotta':
          bg = AppColors.sunsetBgLight;
          surface = const Color(0xFFF3EFE8);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFEAE2D8);
          primary = AppColors.sunsetPrimaryLight;
          primaryContainer = AppColors.sunsetPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF411B10);
          secondary = AppColors.sunsetSecondaryLight;
          secondaryContainer = AppColors.sunsetSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = const Color(0xFFA67153);
          onTertiary = Colors.white;
          outline = const Color(0xFFE2D6CB);
          onSurface = const Color(0xFF261914);
          textMuted = const Color(0xFF69544C);
          break;

        case 'cyberpunk_neon':
          bg = AppColors.cyberBgLight;
          surface = const Color(0xFFF2F5ED);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFE3EADF);
          primary = AppColors.cyberPrimaryLight;
          primaryContainer = AppColors.cyberPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF1A2B15);
          secondary = AppColors.cyberSecondaryLight;
          secondaryContainer = AppColors.cyberSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = const Color(0xFF54704E);
          onTertiary = Colors.white;
          outline = const Color(0xFFD3DECF);
          onSurface = const Color(0xFF182215);
          textMuted = const Color(0xFF566752);
          break;

        case 'pastel_bloom':
          bg = AppColors.pastelBloomBgLight;
          surface = AppColors.pastelBloomSurfaceLight;
          surfaceContainer = const Color(0xFFFFE9DE);
          surfaceContainerHighest = const Color(0xFFE3F5EE);
          primary = AppColors.pastelBloomPrimaryLight;
          primaryContainer = AppColors.pastelBloomPrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = AppColors.pastelBloomOnPrimaryContainerLight;
          secondary = AppColors.pastelBloomSecondaryLight;
          secondaryContainer = AppColors.pastelBloomSecondaryContainerLight;
          onSecondary = Colors.white;
          tertiary = AppColors.pastelBloomTertiaryLight;
          onTertiary = Colors.white;
          outline = const Color(0xFFECCEC0);
          onSurface = const Color(0xFF231F32);
          textMuted = const Color(0xFF625B75);
          break;

        case 'aurora_mint':
          bg = const Color(0xFFF2F8F3);
          surface = const Color(0xFFFFFEFA);
          surfaceContainer = const Color(0xFFE5F0E8);
          surfaceContainerHighest = const Color(0xFFD4E7DB);
          primary = const Color(0xFF176B58);
          primaryContainer = const Color(0xFFB8E0CE);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF0A392E);
          secondary = const Color(0xFF8A4F78);
          secondaryContainer = const Color(0xFFF1D9E9);
          onSecondary = Colors.white;
          tertiary = const Color(0xFFB7783F);
          onTertiary = Colors.white;
          outline = const Color(0xFFBED5C8);
          onSurface = const Color(0xFF172820);
          textMuted = const Color(0xFF52685C);
          break;

        case 'midnight_orchid':
          bg = const Color(0xFFFBF5FA);
          surface = const Color(0xFFFFFCFE);
          surfaceContainer = const Color(0xFFF2E5EF);
          surfaceContainerHighest = const Color(0xFFEAD4E5);
          primary = const Color(0xFF784078);
          primaryContainer = const Color(0xFFF0D5EC);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF3C173B);
          secondary = const Color(0xFFB04E79);
          secondaryContainer = const Color(0xFFF8DCE8);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF526BA6);
          onTertiary = Colors.white;
          outline = const Color(0xFFDEC4D8);
          onSurface = const Color(0xFF2B192B);
          textMuted = const Color(0xFF70566D);
          break;

        case 'desert_bloom':
          bg = const Color(0xFFFBF4E9);
          surface = const Color(0xFFFFFCF5);
          surfaceContainer = const Color(0xFFF3E5D1);
          surfaceContainerHighest = const Color(0xFFEBD5B7);
          primary = const Color(0xFF98502F);
          primaryContainer = const Color(0xFFF5D5B5);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF4C2415);
          secondary = const Color(0xFF79613C);
          secondaryContainer = const Color(0xFFF2E3BF);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF9B5265);
          onTertiary = Colors.white;
          outline = const Color(0xFFDDC6A8);
          onSurface = const Color(0xFF302117);
          textMuted = const Color(0xFF745A42);
          break;

        case 'glacier_dream':
          bg = const Color(0xFFF1F6FF);
          surface = const Color(0xFFFCFDFF);
          surfaceContainer = const Color(0xFFE2ECFA);
          surfaceContainerHighest = const Color(0xFFD3E2F7);
          primary = const Color(0xFF315FA8);
          primaryContainer = const Color(0xFFD3E1FF);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF17305B);
          secondary = const Color(0xFF277F91);
          secondaryContainer = const Color(0xFFD2F0F2);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF7654A2);
          onTertiary = Colors.white;
          outline = const Color(0xFFC3D4ED);
          onSurface = const Color(0xFF17263D);
          textMuted = const Color(0xFF516783);
          break;

        case 'fifty_shades_grey':
        case 'fifty_shades_movie':
          bg = const Color(0x30F6F5F9);
          surface = const Color(0xE0FFFFFF);
          surfaceContainer = const Color(0xDAEFF1F7);
          surfaceContainerHighest = const Color(0xE2E5E7F0);
          primary = const Color(0xFFC31E40);
          primaryContainer = const Color(0xFFFBE6EB);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF3D0814);
          secondary = const Color(0xFF3E4251);
          secondaryContainer = const Color(0xFFE4E6EE);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF636777);
          onTertiary = Colors.white;
          outline = const Color(0xFFD2D6E2);
          onSurface = const Color(0xFF14151B);
          textMuted = const Color(0xFF565A68);
          break;

        case 'fifty_shades_darker':
          bg = const Color(0x30F9F4F7);
          surface = const Color(0xE0FFFFFF);
          surfaceContainer = const Color(0xDAF3ECF0);
          surfaceContainerHighest = const Color(0xE2E9DFE5);
          primary = const Color(0xFF9E1B32);
          primaryContainer = const Color(0xFFF9E4E8);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF380711);
          secondary = const Color(0xFF5C4738);
          secondaryContainer = const Color(0xFFF3E8DC);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF7A6482);
          onTertiary = Colors.white;
          outline = const Color(0xFFDED2DA);
          onSurface = const Color(0xFF1A1116);
          textMuted = const Color(0xFF604F59);
          break;

        case 'fifty_shades_freed':
          bg = const Color(0x30FCF7F9);
          surface = const Color(0xE0FFFFFF);
          surfaceContainer = const Color(0xDAF6EDF1);
          surfaceContainerHighest = const Color(0xE2EDE2E6);
          primary = const Color(0xFFC92A5D);
          primaryContainer = const Color(0xFFFCE6EE);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF3D091B);
          secondary = const Color(0xFF6E4753);
          secondaryContainer = const Color(0xFFF2E2E7);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF8C5C6B);
          onTertiary = Colors.white;
          outline = const Color(0xFFE6D5DC);
          onSurface = const Color(0xFF1A0E13);
          textMuted = const Color(0xFF654F57);
          break;

        case 'velvet_coral':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9FFF8F6);
          surfaceContainerHighest = const Color(0xE0FFE9E4);
          primary = AppColors.velvetCoralPrimaryLight;
          primaryContainer = const Color(0xFFFFDCD6);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF561311);
          secondary = AppColors.velvetCoralSecondaryLight;
          secondaryContainer = const Color(0xFFCFF2EE);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF8E4D76);
          onTertiary = Colors.white;
          outline = const Color(0xFFECC5BE);
          onSurface = const Color(0xFF23161B);
          textMuted = const Color(0xFF695057);
          break;

        case 'amethyst_dusk':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9FAF7FF);
          surfaceContainerHighest = const Color(0xE0EDE4FD);
          primary = AppColors.amethystDuskPrimaryLight;
          primaryContainer = const Color(0xFFE9DFFF);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF2C1666);
          secondary = AppColors.amethystDuskSecondaryLight;
          secondaryContainer = const Color(0xFFFBE1EE);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF3E6BC4);
          onTertiary = Colors.white;
          outline = const Color(0xFFD5C6F0);
          onSurface = const Color(0xFF1E1730);
          textMuted = const Color(0xFF5C5278);
          break;

        case 'emerald_sanctuary':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9F6FBF8);
          surfaceContainerHighest = const Color(0xE0E0EFE6);
          primary = AppColors.emeraldSanctuaryPrimaryLight;
          primaryContainer = const Color(0xFFCEF0DF);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF093625);
          secondary = AppColors.emeraldSanctuarySecondaryLight;
          secondaryContainer = const Color(0xFFFDE9CC);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF257475);
          onTertiary = Colors.white;
          outline = const Color(0xFFC0DCCB);
          onSurface = const Color(0xFF11241B);
          textMuted = const Color(0xFF476354);
          break;

        case 'cerulean_tide':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9F5FAFF);
          surfaceContainerHighest = const Color(0xE0DDEDF9);
          primary = AppColors.ceruleanTidePrimaryLight;
          primaryContainer = const Color(0xFFD0ECFF);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF063256);
          secondary = AppColors.ceruleanTideSecondaryLight;
          secondaryContainer = const Color(0xFFE0E5FF);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF0F8287);
          onTertiary = Colors.white;
          outline = const Color(0xFFBDD9EE);
          onSurface = const Color(0xFF0E2031);
          textMuted = const Color(0xFF46627B);
          break;

        case 'solstice_bloom':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9FFFBF5);
          surfaceContainerHighest = const Color(0xE0F6EAD9);
          primary = AppColors.solsticeBloomPrimaryLight;
          primaryContainer = const Color(0xFFFFE6CB);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF472002);
          secondary = AppColors.solsticeBloomSecondaryLight;
          secondaryContainer = const Color(0xFFFCE2E6);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF39704D);
          onTertiary = Colors.white;
          outline = const Color(0xFFE6CFB5);
          onSurface = const Color(0xFF261A10);
          textMuted = const Color(0xFF695542);
          break;

        case 'sakura_dawn':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9FFF7FA);
          surfaceContainerHighest = const Color(0xE0F6E4ED);
          primary = AppColors.sakuraDawnPrimaryLight;
          primaryContainer = const Color(0xFFFADCE7);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF420D22);
          secondary = AppColors.sakuraDawnSecondaryLight;
          secondaryContainer = const Color(0xFFEEE0EC);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF8C5A3C);
          onTertiary = Colors.white;
          outline = const Color(0xFFE8C8D6);
          onSurface = const Color(0xFF23151B);
          textMuted = const Color(0xFF654D57);
          break;

        case 'moonlit_lotus':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9F5F7FF);
          surfaceContainerHighest = const Color(0xE0E2E7FA);
          primary = AppColors.moonlitLotusPrimaryLight;
          primaryContainer = const Color(0xFFDDE2FF);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF101D59);
          secondary = AppColors.moonlitLotusSecondaryLight;
          secondaryContainer = const Color(0xFFCFF0F4);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF6D4CA8);
          onTertiary = Colors.white;
          outline = const Color(0xFFC3CCE8);
          onSurface = const Color(0xFF121829);
          textMuted = const Color(0xFF4B5572);
          break;

        case 'whispering_pines':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9F6FAF8);
          surfaceContainerHighest = const Color(0xE0E0EEE9);
          primary = AppColors.whisperingPinesPrimaryLight;
          primaryContainer = const Color(0xFFD2EFE6);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF0B3328);
          secondary = AppColors.whisperingPinesSecondaryLight;
          secondaryContainer = const Color(0xFFF2EAD0);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF2E6B7E);
          onTertiary = Colors.white;
          outline = const Color(0xFFC2DBD2);
          onSurface = const Color(0xFF13221D);
          textMuted = const Color(0xFF4A6159);
          break;

        case 'cashmere_dunes':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9FFF9F5);
          surfaceContainerHighest = const Color(0xE0F4E8DF);
          primary = AppColors.cashmereDunesPrimaryLight;
          primaryContainer = const Color(0xFFF8E2D4);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF42200C);
          secondary = AppColors.cashmereDunesSecondaryLight;
          secondaryContainer = const Color(0xFFF3DFED);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF5D6640);
          onTertiary = Colors.white;
          outline = const Color(0xFFE5CEC0);
          onSurface = const Color(0xFF251A14);
          textMuted = const Color(0xFF665449);
          break;

        case 'starlight_sanctuary':
          bg = Colors.transparent;
          surface = const Color(0xDEFFFFFF);
          surfaceContainer = const Color(0xD9F4FBFD);
          surfaceContainerHighest = const Color(0xE0DCEFF3);
          primary = AppColors.starlightSanctuaryPrimaryLight;
          primaryContainer = const Color(0xFFCFF1F5);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFF053339);
          secondary = AppColors.starlightSanctuarySecondaryLight;
          secondaryContainer = const Color(0xFFE5DFFF);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF1E755B);
          onTertiary = Colors.white;
          outline = const Color(0xFFBCDCE2);
          onSurface = const Color(0xFF0F2026);
          textMuted = const Color(0xFF476069);
          break;

        case 'sage_coral':
        default:
          bg = AppColors.sageBgLight;
          surface = const Color(0xFFFFFFFF);
          surfaceContainer = const Color(0xFFFFFFFF);
          surfaceContainerHighest = const Color(0xFFEFEFE9);
          primary = AppColors.sagePrimaryLight;
          primaryContainer = AppColors.sagePrimaryContainerLight;
          onPrimary = Colors.white;
          onPrimaryContainer = AppColors.sageOnPrimaryContainerLight;
          secondary = const Color(0xFF3A6B57);
          secondaryContainer = const Color(0xFFEFEFE9);
          onSecondary = Colors.white;
          tertiary = const Color(0xFF5B6B62);
          onTertiary = Colors.white;
          outline = const Color(0xFFE8E8E4);
          onSurface = const Color(0xFF161817);
          textMuted = const Color(0xFF6B706C);
          break;
      }
    } else {
      // Dark Mode (Tailored per palette, sleek, high-contrast, OLED-friendly!)
      switch (resolvedPalette) {
        case 'obsidian_minimal':
          bg = AppColors.obsidianBgDark;
          surface = AppColors.obsidianSurfaceDark;
          surfaceContainer = AppColors.obsidianSurfaceContainerDark;
          surfaceContainerHighest = AppColors.obsidianSurfaceVariantDark;
          primary = AppColors.obsidianPrimaryDark;
          primaryContainer = AppColors.obsidianPrimaryContainerDark;
          onPrimary = const Color(0xFF09090B);
          onPrimaryContainer = AppColors.obsidianOnPrimaryContainerDark;
          secondary = const Color(0xFFA1A1AA);
          secondaryContainer = const Color(0xFF23232A);
          onSecondary = const Color(0xFF09090B);
          tertiary = const Color(0xFFB4B4BE);
          onTertiary = const Color(0xFF09090B);
          outline = AppColors.obsidianOutlineDark;
          onSurface = AppColors.obsidianTextLight;
          textMuted = AppColors.obsidianTextMutedDark;
          break;

        case 'candy_pop':
          bg = AppColors.candyBgDark;
          surface = AppColors.candySurfaceDark;
          surfaceContainer = AppColors.candySurfaceContainerDark;
          surfaceContainerHighest = AppColors.candySurfaceVariantDark;
          primary = AppColors.candyPrimaryDark;
          primaryContainer = AppColors.candyPrimaryContainerDark;
          onPrimary = const Color(0xFF38151D);
          onPrimaryContainer = AppColors.candyOnPrimaryContainerDark;
          secondary = const Color(0xFFC2A18A);
          secondaryContainer = const Color(0xFF4A3427);
          onSecondary = const Color(0xFF261810);
          tertiary = const Color(0xFFC4A8B3);
          onTertiary = const Color(0xFF38232B);
          outline = AppColors.candyOutlineDark;
          onSurface = AppColors.candyTextLight;
          textMuted = AppColors.candyTextMutedDark;
          break;

        case 'retro_synthwave':
          bg = AppColors.synthBgDark;
          surface = AppColors.synthSurfaceDark;
          surfaceContainer = AppColors.synthSurfaceContainerDark;
          surfaceContainerHighest = AppColors.synthSurfaceVariantDark;
          primary = AppColors.synthPrimaryDark;
          primaryContainer = AppColors.synthPrimaryContainerDark;
          onPrimary = const Color(0xFF1E173D);
          onPrimaryContainer = AppColors.synthOnPrimaryContainerDark;
          secondary = const Color(0xFF8FAEC4);
          secondaryContainer = const Color(0xFF233644);
          onSecondary = const Color(0xFF0E1C26);
          tertiary = const Color(0xFFB5A8C9);
          onTertiary = const Color(0xFF281F38);
          outline = AppColors.synthOutlineDark;
          onSurface = AppColors.synthTextLight;
          textMuted = AppColors.synthTextMutedDark;
          break;

        case 'sakura_blossom':
          bg = AppColors.sakuraBgDark;
          surface = AppColors.sakuraSurfaceDark;
          surfaceContainer = AppColors.sakuraSurfaceContainerDark;
          surfaceContainerHighest = AppColors.sakuraSurfaceVariantDark;
          primary = AppColors.sakuraPrimaryDark;
          primaryContainer = AppColors.sakuraPrimaryContainerDark;
          onPrimary = const Color(0xFF380E1A);
          onPrimaryContainer = AppColors.sakuraOnPrimaryContainerDark;
          secondary = const Color(0xFF8FA88B);
          secondaryContainer = const Color(0xFF253324);
          onSecondary = const Color(0xFF121C11);
          tertiary = const Color(0xFFD4A5B3);
          onTertiary = const Color(0xFF381F26);
          outline = AppColors.sakuraOutlineDark;
          onSurface = AppColors.sakuraTextLight;
          textMuted = AppColors.sakuraTextMutedDark;
          break;

        case 'nordic_frost':
          bg = AppColors.nordicBgDark;
          surface = AppColors.nordicSurfaceDark;
          surfaceContainer = AppColors.nordicSurfaceContainerDark;
          surfaceContainerHighest = AppColors.nordicSurfaceVariantDark;
          primary = AppColors.nordicPrimaryDark;
          primaryContainer = AppColors.nordicPrimaryContainerDark;
          onPrimary = const Color(0xFF0E2330);
          onPrimaryContainer = AppColors.nordicOnPrimaryContainerDark;
          secondary = const Color(0xFF88B7B7);
          secondaryContainer = const Color(0xFF1F3D3D);
          onSecondary = const Color(0xFF0D1E1E);
          tertiary = const Color(0xFFA1BED1);
          onTertiary = const Color(0xFF192C38);
          outline = AppColors.nordicOutlineDark;
          onSurface = AppColors.nordicTextLight;
          textMuted = AppColors.nordicTextMutedDark;
          break;

        case 'sunset_terracotta':
          bg = AppColors.sunsetBgDark;
          surface = AppColors.sunsetSurfaceDark;
          surfaceContainer = AppColors.sunsetSurfaceContainerDark;
          surfaceContainerHighest = AppColors.sunsetSurfaceVariantDark;
          primary = AppColors.sunsetPrimaryDark;
          primaryContainer = AppColors.sunsetPrimaryContainerDark;
          onPrimary = const Color(0xFF3B150A);
          onPrimaryContainer = AppColors.sunsetOnPrimaryContainerDark;
          secondary = const Color(0xFFDEB088);
          secondaryContainer = const Color(0xFF472D18);
          onSecondary = const Color(0xFF291708);
          tertiary = const Color(0xFFD6A596);
          onTertiary = const Color(0xFF3B1E16);
          outline = AppColors.sunsetOutlineDark;
          onSurface = AppColors.sunsetTextLight;
          textMuted = AppColors.sunsetTextMutedDark;
          break;

        case 'cyberpunk_neon':
          bg = AppColors.cyberBgDark;
          surface = AppColors.cyberSurfaceDark;
          surfaceContainer = AppColors.cyberSurfaceContainerDark;
          surfaceContainerHighest = AppColors.cyberSurfaceVariantDark;
          primary = AppColors.cyberPrimaryDark;
          primaryContainer = AppColors.cyberPrimaryContainerDark;
          onPrimary = const Color(0xFF12260E);
          onPrimaryContainer = AppColors.cyberOnPrimaryContainerDark;
          secondary = const Color(0xFFBA9477);
          secondaryContainer = const Color(0xFF3D2C1F);
          onSecondary = const Color(0xFF21150C);
          tertiary = const Color(0xFF91B889);
          onTertiary = const Color(0xFF1B2E18);
          outline = AppColors.cyberOutlineDark;
          onSurface = AppColors.cyberTextLight;
          textMuted = AppColors.cyberTextMutedDark;
          break;

        case 'pastel_bloom':
          bg = AppColors.pastelBloomBgDark;
          surface = AppColors.pastelBloomSurfaceDark;
          surfaceContainer = AppColors.pastelBloomSurfaceContainerDark;
          surfaceContainerHighest = AppColors.pastelBloomSurfaceVariantDark;
          primary = AppColors.pastelBloomPrimaryDark;
          primaryContainer = AppColors.pastelBloomPrimaryContainerDark;
          onPrimary = const Color(0xFF3E100A);
          onPrimaryContainer = AppColors.pastelBloomOnPrimaryContainerDark;
          secondary = const Color(0xFF4FD1C5);
          secondaryContainer = const Color(0xFF14423E);
          onSecondary = const Color(0xFF062926);
          tertiary = const Color(0xFFB79CFF);
          onTertiary = const Color(0xFF22134A);
          outline = AppColors.pastelBloomOutlineDark;
          onSurface = AppColors.pastelBloomTextLight;
          textMuted = AppColors.pastelBloomTextMutedDark;
          break;

        case 'aurora_mint':
          bg = const Color(0xFF071712);
          surface = const Color(0xFF10231B);
          surfaceContainer = const Color(0xFF193328);
          surfaceContainerHighest = const Color(0xFF254638);
          primary = const Color(0xFF8BE3B6);
          primaryContainer = const Color(0xFF1A5842);
          onPrimary = const Color(0xFF073125);
          onPrimaryContainer = const Color(0xFFD5F9E5);
          secondary = const Color(0xFFE1A5D2);
          secondaryContainer = const Color(0xFF59334F);
          onSecondary = const Color(0xFF35182E);
          tertiary = const Color(0xFFE7B66E);
          onTertiary = const Color(0xFF3D260B);
          outline = const Color(0xFF355446);
          onSurface = const Color(0xFFF0FBF3);
          textMuted = const Color(0xFFAAC6B6);
          break;

        case 'midnight_orchid':
          bg = const Color(0xFF160C1B);
          surface = const Color(0xFF241329);
          surfaceContainer = const Color(0xFF351B3A);
          surfaceContainerHighest = const Color(0xFF48234C);
          primary = const Color(0xFFE7A7F1);
          primaryContainer = const Color(0xFF66376F);
          onPrimary = const Color(0xFF391640);
          onPrimaryContainer = const Color(0xFFF8D8FB);
          secondary = const Color(0xFFFFA7C8);
          secondaryContainer = const Color(0xFF66324C);
          onSecondary = const Color(0xFF40182B);
          tertiary = const Color(0xFFBBA8FF);
          onTertiary = const Color(0xFF291B52);
          outline = const Color(0xFF543A59);
          onSurface = const Color(0xFFFFF0FC);
          textMuted = const Color(0xFFC6A9C8);
          break;

        case 'desert_bloom':
          bg = const Color(0xFF1C100B);
          surface = const Color(0xFF2B1A12);
          surfaceContainer = const Color(0xFF3C2619);
          surfaceContainerHighest = const Color(0xFF503321);
          primary = const Color(0xFFFFBD79);
          primaryContainer = const Color(0xFF714324);
          onPrimary = const Color(0xFF49240D);
          onPrimaryContainer = const Color(0xFFFFE7CB);
          secondary = const Color(0xFFE4C18A);
          secondaryContainer = const Color(0xFF554327);
          onSecondary = const Color(0xFF2E210F);
          tertiary = const Color(0xFFFF9F9A);
          onTertiary = const Color(0xFF4B1719);
          outline = const Color(0xFF5C3E2B);
          onSurface = const Color(0xFFFFF2E6);
          textMuted = const Color(0xFFD4B59A);
          break;

        case 'glacier_dream':
          bg = const Color(0xFF081323);
          surface = const Color(0xFF102039);
          surfaceContainer = const Color(0xFF192D4C);
          surfaceContainerHighest = const Color(0xFF254066);
          primary = const Color(0xFFA6C7FF);
          primaryContainer = const Color(0xFF315A98);
          onPrimary = const Color(0xFF102D58);
          onPrimaryContainer = const Color(0xFFE0ECFF);
          secondary = const Color(0xFF76D8E5);
          secondaryContainer = const Color(0xFF195363);
          onSecondary = const Color(0xFF0B3039);
          tertiary = const Color(0xFFD0AFFF);
          onTertiary = const Color(0xFF342052);
          outline = const Color(0xFF355276);
          onSurface = const Color(0xFFF0F5FF);
          textMuted = const Color(0xFFA9BCD8);
          break;

        case 'fifty_shades_grey':
        case 'fifty_shades_movie':
          bg = Colors.transparent;
          surface = const Color(0xAD11131D);
          surfaceContainer = const Color(0xBA181B28);
          surfaceContainerHighest = const Color(0xCC24293A);
          primary = const Color(0xFFFF405E);
          primaryContainer = const Color(0xD44C1421);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFFFFE0E5);
          secondary = const Color(0xFFE4E6F0);
          secondaryContainer = const Color(0xBA292D3C);
          onSecondary = const Color(0xFF101217);
          tertiary = const Color(0xFFBDC4D8);
          onTertiary = const Color(0xFF141720);
          outline = const Color(0x52CBD1E6);
          onSurface = const Color(0xFFFAF9FC);
          textMuted = const Color(0xFFD2D5E1);
          break;

        case 'fifty_shades_darker':
          bg = Colors.transparent;
          surface = const Color(0xAD160F1C);
          surfaceContainer = const Color(0xBA201529);
          surfaceContainerHighest = const Color(0xCC2E1E3B);
          primary = const Color(0xFFF44666);
          primaryContainer = const Color(0xD4521223);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFFFFE2E8);
          secondary = const Color(0xFFF3DFC1);
          secondaryContainer = const Color(0xBA3E2C1B);
          onSecondary = const Color(0xFF1D1409);
          tertiary = const Color(0xFFD8C4EC);
          onTertiary = const Color(0xFF1E1428);
          outline = const Color(0x56EEDCC4);
          onSurface = const Color(0xFFFCF7FA);
          textMuted = const Color(0xFFD9CEE2);
          break;

        case 'fifty_shades_freed':
          bg = Colors.transparent;
          surface = const Color(0xAD1B1016);
          surfaceContainer = const Color(0xBA27161F);
          surfaceContainerHighest = const Color(0xCC37202C);
          primary = const Color(0xFFFF6693);
          primaryContainer = const Color(0xD458162A);
          onPrimary = Colors.white;
          onPrimaryContainer = const Color(0xFFFFE4EC);
          secondary = const Color(0xFFFFC2CF);
          secondaryContainer = const Color(0xBA441E29);
          onSecondary = const Color(0xFF220911);
          tertiary = const Color(0xFFEDDDE2);
          onTertiary = const Color(0xFF24151B);
          outline = const Color(0x56F5C4D5);
          onSurface = const Color(0xFFFFF8FA);
          textMuted = const Color(0xFFE0CAD2);
          break;

        case 'velvet_coral':
          bg = Colors.transparent;
          surface = const Color(0xBF1A1116);
          surfaceContainer = const Color(0xCC24171E);
          surfaceContainerHighest = const Color(0xD632212A);
          primary = AppColors.velvetCoralPrimaryDark;
          primaryContainer = const Color(0xFF5D1D1E);
          onPrimary = const Color(0xFF3A0908);
          onPrimaryContainer = const Color(0xFFFFE3E0);
          secondary = const Color(0xFF5EEAD4);
          secondaryContainer = const Color(0xFF103E3A);
          onSecondary = const Color(0xFF032320);
          tertiary = const Color(0xFFF3B4D4);
          onTertiary = const Color(0xFF381026);
          outline = const Color(0x5CEFB8B4);
          onSurface = const Color(0xFFFFF7F6);
          textMuted = const Color(0xFFD8BDC4);
          break;

        case 'amethyst_dusk':
          bg = Colors.transparent;
          surface = const Color(0xBF141024);
          surfaceContainer = const Color(0xCC1D1733);
          surfaceContainerHighest = const Color(0xD62A2247);
          primary = AppColors.amethystDuskPrimaryDark;
          primaryContainer = const Color(0xFF3B2670);
          onPrimary = const Color(0xFF1F0E47);
          onPrimaryContainer = const Color(0xFFF2EBFF);
          secondary = const Color(0xFFFF95CA);
          secondaryContainer = const Color(0xFF541C3B);
          onSecondary = const Color(0xFF330820);
          tertiary = const Color(0xFF91B8FF);
          onTertiary = const Color(0xFF0A244A);
          outline = const Color(0x5CD0BDF9);
          onSurface = const Color(0xFFFAF7FF);
          textMuted = const Color(0xFFC4B9DF);
          break;

        case 'emerald_sanctuary':
          bg = Colors.transparent;
          surface = const Color(0xBF0D1914);
          surfaceContainer = const Color(0xCC13251D);
          surfaceContainerHighest = const Color(0xD61C352A);
          primary = AppColors.emeraldSanctuaryPrimaryDark;
          primaryContainer = const Color(0xFF144731);
          onPrimary = const Color(0xFF03281A);
          onPrimaryContainer = const Color(0xFFD5FBE7);
          secondary = const Color(0xFFF6C06B);
          secondaryContainer = const Color(0xFF4A310E);
          onSecondary = const Color(0xFF291702);
          tertiary = const Color(0xFF7BE3D9);
          onTertiary = const Color(0xFF052926);
          outline = const Color(0x5CA2DBBE);
          onSurface = const Color(0xFFF2FBF6);
          textMuted = const Color(0xFFB0CEBE);
          break;

        case 'cerulean_tide':
          bg = Colors.transparent;
          surface = const Color(0xBF0A1622);
          surfaceContainer = const Color(0xCC102133);
          surfaceContainerHighest = const Color(0xD6183049);
          primary = AppColors.ceruleanTidePrimaryDark;
          primaryContainer = const Color(0xFF0E4361);
          onPrimary = const Color(0xFF022433);
          onPrimaryContainer = const Color(0xFFD6F5FF);
          secondary = const Color(0xFFA2AEFF);
          secondaryContainer = const Color(0xFF222B66);
          onSecondary = const Color(0xFF0D133D);
          tertiary = const Color(0xFF72F2DF);
          onTertiary = const Color(0xFF032A24);
          outline = const Color(0x5C98D8F0);
          onSurface = const Color(0xFFF0F9FF);
          textMuted = const Color(0xFFA6C8DC);
          break;

        case 'solstice_bloom':
          bg = Colors.transparent;
          surface = const Color(0xBF1A130C);
          surfaceContainer = const Color(0xCC261C12);
          surfaceContainerHighest = const Color(0xD635281B);
          primary = AppColors.solsticeBloomPrimaryDark;
          primaryContainer = const Color(0xFF563409);
          onPrimary = const Color(0xFF2C1802);
          onPrimaryContainer = const Color(0xFFFFEBD0);
          secondary = const Color(0xFFFF97A5);
          secondaryContainer = const Color(0xFF551E28);
          onSecondary = const Color(0xFF330811);
          tertiary = const Color(0xFF83D9A0);
          onTertiary = const Color(0xFF072913);
          outline = const Color(0x5CEACAA5);
          onSurface = const Color(0xFFFFFAF2);
          textMuted = const Color(0xFFD5C1AC);
          break;

        case 'sakura_dawn':
          bg = Colors.transparent;
          surface = const Color(0xBF1A1116);
          surfaceContainer = const Color(0xCC24171F);
          surfaceContainerHighest = const Color(0xD632202B);
          primary = AppColors.sakuraDawnPrimaryDark;
          primaryContainer = const Color(0xFF591B34);
          onPrimary = const Color(0xFF42091E);
          onPrimaryContainer = const Color(0xFFFFE3ED);
          secondary = const Color(0xFFE6BDD8);
          secondaryContainer = const Color(0xFF4A2C41);
          onSecondary = const Color(0xFF281122);
          tertiary = const Color(0xFFF5C9A8);
          onTertiary = const Color(0xFF381F0C);
          outline = const Color(0x5CEFB8CE);
          onSurface = const Color(0xFFFFF6F9);
          textMuted = const Color(0xFFD9BECA);
          break;

        case 'moonlit_lotus':
          bg = Colors.transparent;
          surface = const Color(0xBF0E1422);
          surfaceContainer = const Color(0xCC151D30);
          surfaceContainerHighest = const Color(0xD61F2A45);
          primary = AppColors.moonlitLotusPrimaryDark;
          primaryContainer = const Color(0xFF26377A);
          onPrimary = const Color(0xFF0E1E59);
          onPrimaryContainer = const Color(0xFFE8EDFF);
          secondary = const Color(0xFF7CE2EC);
          secondaryContainer = const Color(0xFF10464E);
          onSecondary = const Color(0xFF03262B);
          tertiary = const Color(0xFFD6BAFF);
          onTertiary = const Color(0xFF29114D);
          outline = const Color(0x5CB5C4F7);
          onSurface = const Color(0xFFF3F6FF);
          textMuted = const Color(0xFFB5C1DF);
          break;

        case 'whispering_pines':
          bg = Colors.transparent;
          surface = const Color(0xBF0E1A16);
          surfaceContainer = const Color(0xCC152621);
          surfaceContainerHighest = const Color(0xD61E362E);
          primary = AppColors.whisperingPinesPrimaryDark;
          primaryContainer = const Color(0xFF184D3E);
          onPrimary = const Color(0xFF063326);
          onPrimaryContainer = const Color(0xFFDCFAF0);
          secondary = const Color(0xFFE8D59B);
          secondaryContainer = const Color(0xFF473D1B);
          onSecondary = const Color(0xFF261F07);
          tertiary = const Color(0xFF8BD8EE);
          onTertiary = const Color(0xFF062936);
          outline = const Color(0x5CA5DBCB);
          onSurface = const Color(0xFFF2FAF7);
          textMuted = const Color(0xFFB2CCC3);
          break;

        case 'cashmere_dunes':
          bg = Colors.transparent;
          surface = const Color(0xBF1B1410);
          surfaceContainer = const Color(0xCC261D17);
          surfaceContainerHighest = const Color(0xD6352920);
          primary = AppColors.cashmereDunesPrimaryDark;
          primaryContainer = const Color(0xFF5C3118);
          onPrimary = const Color(0xFF3E1C08);
          onPrimaryContainer = const Color(0xFFFFECE0);
          secondary = const Color(0xFFEAB5DB);
          secondaryContainer = const Color(0xFF4F2845);
          onSecondary = const Color(0xFF2B0E24);
          tertiary = const Color(0xFFC7D49E);
          onTertiary = const Color(0xFF21290B);
          outline = const Color(0x5CEAC7B0);
          onSurface = const Color(0xFFFFF8F3);
          textMuted = const Color(0xFFD9C4B6);
          break;

        case 'starlight_sanctuary':
          bg = Colors.transparent;
          surface = const Color(0xBF0B161E);
          surfaceContainer = const Color(0xCC11222E);
          surfaceContainerHighest = const Color(0xD6193142);
          primary = AppColors.starlightSanctuaryPrimaryDark;
          primaryContainer = const Color(0xFF0E4952);
          onPrimary = const Color(0xFF032D33);
          onPrimaryContainer = const Color(0xFFD9FAFE);
          secondary = const Color(0xFFC8BCFF);
          secondaryContainer = const Color(0xFF372975);
          onSecondary = const Color(0xFF1C104D);
          tertiary = const Color(0xFF7FE8C4);
          onTertiary = const Color(0xFF052E20);
          outline = const Color(0x5C9CE0EA);
          onSurface = const Color(0xFFF0FAFC);
          textMuted = const Color(0xFFACC7CF);
          break;

        case 'sage_coral':
        default:
          bg = AppColors.sageBgDark;
          surface = AppColors.sageSurfaceDark;
          surfaceContainer = AppColors.sageSurfaceContainerDark;
          surfaceContainerHighest = AppColors.sageSurfaceVariantDark;
          primary = AppColors.sagePrimaryDark;
          primaryContainer = AppColors.sagePrimaryContainerDark;
          onPrimary = const Color(0xFF052E16);
          onPrimaryContainer = AppColors.sageOnPrimaryContainerDark;
          secondary = const Color(0xFFFDBA74);
          secondaryContainer = const Color(0xFF7C2D12);
          onSecondary = const Color(0xFF431407);
          tertiary = const Color(0xFFD8B4FE);
          onTertiary = const Color(0xFF3B0764);
          outline = AppColors.sageOutlineDark;
          onSurface = AppColors.sageTextLight;
          textMuted = AppColors.sageTextMutedDark;
          break;
      }
    }

    final resolvedOnSecondaryContainer =
        (!isDark && resolvedPalette == 'sage_coral')
            ? AppColors.coralOnSecondaryLight
            : onSurface;

    final colorScheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: secondary,
      onSecondary: onSecondary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: resolvedOnSecondaryContainer,
      tertiary: tertiary,
      onTertiary: onTertiary,
      tertiaryContainer: surfaceContainerHighest,
      onTertiaryContainer: onSurface,
      error: AppColors.dangerMuted,
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: textMuted,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHighest,
      surfaceContainerHighest: surfaceContainerHighest,
      surfaceBright: surface,
      surfaceDim: bg,
      outline: outline,
      outlineVariant: outline.withValues(alpha: 0.6),
    );

    final appearanceTheme = _resolveAppearanceTokens(
      resolvedPalette: resolvedPalette,
      isDark: isDark,
      isMovieEdition: isMovieEdition,
      gradientEffects: gradientEffects,
      glassmorphismEffects: glassmorphismEffects,
      enhancedTypographyUi: enhancedTypographyUi,
      bg: bg,
      surface: surface,
      surfaceContainer: surfaceContainer,
      surfaceContainerHighest: surfaceContainerHighest,
      primaryContainer: primaryContainer,
      secondaryContainer: secondaryContainer,
      outline: outline,
    );

    final resolvedScaffoldBg = (!isMovieEdition && !gradientEffects)
        ? appearanceTheme.solidScaffoldBg
        : bg;

    final resolvedTextTheme = AppTypography.buildTextTheme(
      base: base.textTheme,
      onSurface: onSurface,
      textMuted: textMuted,
      isMovieEdition: isMovieEdition,
      enhanced: enhancedTypographyUi,
    );
    final buttonRadius = enhancedTypographyUi ? 14.0 : 12.0;
    final buttonTextStyle = enhancedTypographyUi
        ? const TextStyle(
            fontFamily: AppTypography.bodyFontFamily,
            fontFamilyFallback: AppTypography.enhancedBodyFallbacks,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.15,
            height: 1.2,
          )
        : null;

    return base.copyWith(
      extensions: [
        ...base.extensions.values,
        appearanceTheme,
        if (isMovieEdition)
          MovieEditionTheme(
            glassSurfaces: true,
            chapter: movieChapter,
          ),
        if (isScenicTheme)
          ScenicThemeExtension(
            glassSurfaces: glassmorphismEffects,
            scenicId: resolvedPalette,
            isSignature: true,
          ),
      ],
      scaffoldBackgroundColor: resolvedScaffoldBg,
      canvasColor: resolvedScaffoldBg,
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: AppTypography.appBarTitleStyle(
          onSurface: onSurface,
          isMovieEdition: isMovieEdition,
          enhanced: enhancedTypographyUi,
        ),
      ),
      cardTheme: CardThemeData(
        color: (!isMovieEdition && !glassmorphismEffects)
            ? appearanceTheme.solidCardSurface
            : surface.withValues(alpha: isDark ? 0.56 : 0.66),
        elevation: (!isMovieEdition && !glassmorphismEffects) ? 1.5 : 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            (isMovieEdition || enhancedTypographyUi) ? 22 : 20,
          ),
          side: BorderSide(
            color: (!isMovieEdition && !glassmorphismEffects)
                ? appearanceTheme.solidBorder
                : Colors.white.withValues(alpha: isDark ? 0.18 : 0.85),
            width: enhancedTypographyUi ? 0.9 : 1.0,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: enhancedTypographyUi
            ? outline.withValues(alpha: isDark ? 0.36 : 0.44)
            : outline.withValues(alpha: 0.5),
        thickness: enhancedTypographyUi ? 0.8 : 1,
        space: 1,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: onPrimaryContainer,
        unselectedItemColor: textMuted,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: enhancedTypographyUi
          ? FilledButtonThemeData(
              style: FilledButton.styleFrom(
                textStyle: buttonTextStyle,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(buttonRadius),
                ),
              ),
            )
          : null,
      outlinedButtonTheme: enhancedTypographyUi
          ? OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                textStyle: buttonTextStyle,
                side: BorderSide(
                  color: outline.withValues(alpha: 0.72),
                  width: 0.9,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(buttonRadius),
                ),
              ),
            )
          : null,
      textButtonTheme: enhancedTypographyUi
          ? TextButtonThemeData(
              style: TextButton.styleFrom(
                textStyle: buttonTextStyle,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(buttonRadius),
                ),
              ),
            )
          : null,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: surfaceContainerHighest,
          foregroundColor: onSurface,
          elevation: 0,
          textStyle: buttonTextStyle,
          shape: enhancedTypographyUi
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(buttonRadius),
                )
              : null,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceContainer,
        selectedColor: primaryContainer,
        disabledColor: surfaceContainerHighest.withValues(alpha: 0.4),
        checkmarkColor: onPrimaryContainer,
        labelStyle: TextStyle(
          fontFamily: enhancedTypographyUi ? AppTypography.bodyFontFamily : null,
          color: onSurface,
          fontSize: 12.5,
          fontWeight: enhancedTypographyUi ? FontWeight.w600 : FontWeight.w500,
          letterSpacing: enhancedTypographyUi ? 0.08 : null,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: enhancedTypographyUi ? AppTypography.bodyFontFamily : null,
          color: onPrimaryContainer,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: enhancedTypographyUi ? 0.08 : null,
        ),
        side: BorderSide(
          color: outline.withValues(alpha: enhancedTypographyUi ? 0.56 : 0.65),
          width: enhancedTypographyUi ? 0.85 : 1.0,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onPrimary;
          return textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return outline;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(onPrimary),
        side: BorderSide(color: outline, width: 1.5),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceContainerHighest,
        contentTextStyle: (resolvedTextTheme.bodyMedium ?? AppTypography.bodyMedium)
            .copyWith(color: onSurface),
        actionTextColor: primary,
        behavior: SnackBarBehavior.floating,
        shape: enhancedTypographyUi
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
            : null,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface.withValues(alpha: isDark ? 0.48 : 0.62),
        hintStyle: TextStyle(
          fontFamily: enhancedTypographyUi ? AppTypography.bodyFontFamily : null,
          color: textMuted,
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 15 : 14),
          borderSide: BorderSide(
            color: outline,
            width: enhancedTypographyUi ? 0.9 : 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 15 : 14),
          borderSide: BorderSide(
            color: outline,
            width: enhancedTypographyUi ? 0.9 : 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 15 : 14),
          borderSide: BorderSide(
            color: primary,
            width: enhancedTypographyUi ? 1.6 : 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 15 : 14),
          borderSide: const BorderSide(color: AppColors.dangerMuted, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 15 : 14),
          borderSide: const BorderSide(
            color: AppColors.dangerMuted,
            width: 1.8,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: (!isMovieEdition && !glassmorphismEffects)
            ? appearanceTheme.solidCardSurface
            : surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(enhancedTypographyUi ? 26 : 24),
          side: BorderSide(
            color: (!isMovieEdition && !glassmorphismEffects)
                ? appearanceTheme.solidBorder
                : outline,
            width: enhancedTypographyUi ? 0.9 : 1,
          ),
        ),
        titleTextStyle: (resolvedTextTheme.headlineMedium ?? AppTypography.heading2)
            .copyWith(color: onSurface),
        contentTextStyle: (resolvedTextTheme.bodyMedium ?? AppTypography.bodyMedium)
            .copyWith(color: onSurface),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: (!isMovieEdition && !glassmorphismEffects)
            ? appearanceTheme.solidCardSurface
            : surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surfaceContainer),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(6),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: outline,
                width: enhancedTypographyUi ? 0.9 : 1,
              ),
            ),
          ),
        ),
      ),
      textTheme: resolvedTextTheme,
    );
  }

  static AreteAppearanceTheme _resolveAppearanceTokens({
    required String resolvedPalette,
    required bool isDark,
    required bool isMovieEdition,
    required bool gradientEffects,
    required bool glassmorphismEffects,
    required bool enhancedTypographyUi,
    required Color bg,
    required Color surface,
    required Color surfaceContainer,
    required Color surfaceContainerHighest,
    required Color primaryContainer,
    required Color secondaryContainer,
    required Color outline,
  }) {
    if (isMovieEdition) {
      return AreteAppearanceTheme(
        gradientEffects: gradientEffects,
        glassmorphismEffects: glassmorphismEffects,
        enhancedTypographyUi: enhancedTypographyUi,
        solidScaffoldBg:
            isDark ? const Color(0xFF0A090F) : const Color(0xFFF6F2F4),
        solidCardSurface:
            isDark ? const Color(0xFF15121D) : const Color(0xFFFFFFFF),
        solidElevatedSurface:
            isDark ? const Color(0xFF211C2C) : const Color(0xFFF2ECF0),
        solidNavBarSurface:
            isDark ? const Color(0xFF16131F) : const Color(0xFFFFFFFF),
        solidBorder: outline,
      );
    }

    if (!isDark) {
      return switch (resolvedPalette) {
        'pastel_bloom' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFFF2EA),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFE3F5EE),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFECCEC0),
          ),
        'sage_coral' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFF7F7F5),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFEFEFE9),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFE8E8E4),
          ),
        'sunset_terracotta' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFF6EBE2),
            solidCardSurface: Color(0xFFFFFCF9),
            solidElevatedSurface: Color(0xFFEDE0D4),
            solidNavBarSurface: Color(0xFFFFFCF9),
            solidBorder: Color(0xFFDEC9B9),
          ),
        'sakura_blossom' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFAECF0),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFF4DFE6),
            solidNavBarSurface: Color(0xFFFFFBFC),
            solidBorder: Color(0xFFE6C8D2),
          ),
        'nordic_frost' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFE9F2F6),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFDCE9EF),
            solidNavBarSurface: Color(0xFFFAFCFD),
            solidBorder: Color(0xFFC4D7E1),
          ),
        'cyberpunk_neon' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFEDF3E8),
            solidCardSurface: Color(0xFFFCFEF9),
            solidElevatedSurface: Color(0xFFE1EBDB),
            solidNavBarSurface: Color(0xFFFCFEF9),
            solidBorder: Color(0xFFC9D9C0),
          ),
        'obsidian_minimal' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFEEEEF2),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFE4E4EA),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFD2D2DC),
          ),
        'midnight_orchid' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFF4EAF6),
            solidCardSurface: Color(0xFFFFFDFF),
            solidElevatedSurface: Color(0xFFEADAF0),
            solidNavBarSurface: Color(0xFFFFFDFF),
            solidBorder: Color(0xFFDBC2E3),
          ),
        'velvet_coral' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFFF1EC),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFE5F4F2),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFECC5BE),
          ),
        'amethyst_dusk' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFF3EEFD),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFECE3FB),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFD5C6F0),
          ),
        'emerald_sanctuary' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFEDF6F0),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFDFEFE5),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFC0DCCB),
          ),
        'cerulean_tide' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFEAF4FC),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFDDEDF9),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFBDD9EE),
          ),
        'solstice_bloom' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFAF2E6),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFF4E8D7),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFE6CFB5),
          ),
        'sakura_dawn' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFFF0F5),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFF7E2EC),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFE8C8D6),
          ),
        'moonlit_lotus' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFEDF1FC),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFE0E6FA),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFC3CCE8),
          ),
        'whispering_pines' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFECF5F1),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFDCEEE7),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFC2DBD2),
          ),
        'cashmere_dunes' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFFBF1EA),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFF3E4DA),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFE5CEC0),
          ),
        'starlight_sanctuary' => const AreteAppearanceTheme(
            solidScaffoldBg: Color(0xFFE8F6F9),
            solidCardSurface: Color(0xFFFFFFFF),
            solidElevatedSurface: Color(0xFFD8EDF2),
            solidNavBarSurface: Color(0xFFFFFFFF),
            solidBorder: Color(0xFFBCDCE2),
          ),
        _ => AreteAppearanceTheme(
            solidScaffoldBg: Color.lerp(bg, primaryContainer, 0.25)!,
            solidCardSurface: Colors.white,
            solidElevatedSurface:
                Color.lerp(surfaceContainerHighest, secondaryContainer, 0.35)!,
            solidNavBarSurface: Colors.white,
            solidBorder: outline,
          ),
      }.copyWith(
        gradientEffects: gradientEffects,
        glassmorphismEffects: glassmorphismEffects,
        enhancedTypographyUi: enhancedTypographyUi,
      );
    }

    return switch (resolvedPalette) {
      'pastel_bloom' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF16111F),
          solidCardSurface: Color(0xFF221B30),
          solidElevatedSurface: Color(0xFF2E2440),
          solidNavBarSurface: Color(0xFF221B30),
          solidBorder: Color(0xFF3E3156),
        ),
      'sage_coral' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF111214),
          solidCardSurface: Color(0xFF1A1C1E),
          solidElevatedSurface: Color(0xFF24272A),
          solidNavBarSurface: Color(0xFF1A1C1E),
          solidBorder: Color(0xFF2A2E31),
        ),
      'sunset_terracotta' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF130D0A),
          solidCardSurface: Color(0xFF201712),
          solidElevatedSurface: Color(0xFF2B201A),
          solidNavBarSurface: Color(0xFF201712),
          solidBorder: Color(0xFF3E2D24),
        ),
      'sakura_blossom' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF130D11),
          solidCardSurface: Color(0xFF20161D),
          solidElevatedSurface: Color(0xFF2B1E27),
          solidNavBarSurface: Color(0xFF20161D),
          solidBorder: Color(0xFF3D2A36),
        ),
      'nordic_frost' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF090F15),
          solidCardSurface: Color(0xFF121C26),
          solidElevatedSurface: Color(0xFF1A2836),
          solidNavBarSurface: Color(0xFF121C26),
          solidBorder: Color(0xFF27394B),
        ),
      'cyberpunk_neon' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF0B120A),
          solidCardSurface: Color(0xFF141F13),
          solidElevatedSurface: Color(0xFF1D2C1B),
          solidNavBarSurface: Color(0xFF141F13),
          solidBorder: Color(0xFF2C4029),
        ),
      'obsidian_minimal' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF000000),
          solidCardSurface: Color(0xFF111114),
          solidElevatedSurface: Color(0xFF1A1A1F),
          solidNavBarSurface: Color(0xFF111114),
          solidBorder: Color(0xFF2B2B33),
        ),
      'midnight_orchid' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF150B1A),
          solidCardSurface: Color(0xFF23132B),
          solidElevatedSurface: Color(0xFF301A3B),
          solidNavBarSurface: Color(0xFF23132B),
          solidBorder: Color(0xFF472C54),
        ),
      'velvet_coral' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF140D11),
          solidCardSurface: Color(0xFF21161C),
          solidElevatedSurface: Color(0xFF2F2028),
          solidNavBarSurface: Color(0xFF21161C),
          solidBorder: Color(0xFF47313B),
        ),
      'amethyst_dusk' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF110D1E),
          solidCardSurface: Color(0xFF1B1630),
          solidElevatedSurface: Color(0xFF272042),
          solidNavBarSurface: Color(0xFF1B1630),
          solidBorder: Color(0xFF3D3263),
        ),
      'emerald_sanctuary' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF0A1410),
          solidCardSurface: Color(0xFF12211B),
          solidElevatedSurface: Color(0xFF1B3027),
          solidNavBarSurface: Color(0xFF12211B),
          solidBorder: Color(0xFF2B473B),
        ),
      'cerulean_tide' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF08121C),
          solidCardSurface: Color(0xFF102030),
          solidElevatedSurface: Color(0xFF182F45),
          solidNavBarSurface: Color(0xFF102030),
          solidBorder: Color(0xFF284763),
        ),
      'solstice_bloom' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF150F09),
          solidCardSurface: Color(0xFF221910),
          solidElevatedSurface: Color(0xFF302418),
          solidNavBarSurface: Color(0xFF221910),
          solidBorder: Color(0xFF4A3826),
        ),
      'sakura_dawn' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF160D12),
          solidCardSurface: Color(0xFF23151E),
          solidElevatedSurface: Color(0xFF301E29),
          solidNavBarSurface: Color(0xFF23151E),
          solidBorder: Color(0xFF4A2E3F),
        ),
      'moonlit_lotus' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF0A0F1C),
          solidCardSurface: Color(0xFF131B2E),
          solidElevatedSurface: Color(0xFF1C2742),
          solidNavBarSurface: Color(0xFF131B2E),
          solidBorder: Color(0xFF2E3E66),
        ),
      'whispering_pines' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF0B1512),
          solidCardSurface: Color(0xFF13241E),
          solidElevatedSurface: Color(0xFF1C332B),
          solidNavBarSurface: Color(0xFF13241E),
          solidBorder: Color(0xFF2D4D42),
        ),
      'cashmere_dunes' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF17100C),
          solidCardSurface: Color(0xFF241B15),
          solidElevatedSurface: Color(0xFF33261E),
          solidNavBarSurface: Color(0xFF241B15),
          solidBorder: Color(0xFF4D392D),
        ),
      'starlight_sanctuary' => const AreteAppearanceTheme(
          solidScaffoldBg: Color(0xFF071118),
          solidCardSurface: Color(0xFF0F202B),
          solidElevatedSurface: Color(0xFF172F3F),
          solidNavBarSurface: Color(0xFF0F202B),
          solidBorder: Color(0xFF274A60),
        ),
      _ => AreteAppearanceTheme(
          solidScaffoldBg: bg,
          solidCardSurface: surfaceContainer,
          solidElevatedSurface: surfaceContainerHighest,
          solidNavBarSurface: surfaceContainer,
          solidBorder: outline,
        ),
    }.copyWith(
      gradientEffects: gradientEffects,
      glassmorphismEffects: glassmorphismEffects,
      enhancedTypographyUi: enhancedTypographyUi,
    );
  }
}
