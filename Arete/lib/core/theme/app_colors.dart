import 'package:flutter/material.dart';

/// Material You (Material 3) expressive dynamic color palettes for Areté.
/// Curated high-contrast, OLED-friendly, and playful palettes.
class AppColors {
  // --- 1. Warm Alabaster & Botanical Sage (Default Clean Modern Palette) ---
  static const Color sageBgLight = Color(0xFFF7F7F5);
  static const Color sagePrimary = Color(0xFF1F4E3D);
  static const Color sagePrimaryContainer = Color(0xFFE4EDE8);
  static const Color sageOnPrimaryContainer = Color(0xFF1F4E3D);
  static const Color sagePrimaryLight = sagePrimary;
  static const Color sagePrimaryContainerLight = sagePrimaryContainer;
  static const Color sageOnPrimaryContainerLight = sageOnPrimaryContainer;
  static const Color coralSecondaryLight = Color(0xFFEFEFE9);
  static const Color coralSecondaryContainerLight = Color(0xFFEFEFE9);
  static const Color coralOnSecondaryLight = Color(0xFF161817);
  static const Color lavenderTertiaryLight = Color(0xFFE4EDE8);
  static const Color lavenderOnTertiaryLight = Color(0xFF1F4E3D);

  // Botanical Sage Dark (Clean Charcoal & Mint)
  static const Color sageBgDark = Color(0xFF111214);
  static const Color sageSurfaceDark = Color(0xFF1A1C1E);
  static const Color sageSurfaceContainerDark = Color(0xFF1A1C1E);
  static const Color sageSurfaceVariantDark = Color(0xFF24272A);
  static const Color sagePrimaryDark = Color(0xFF52B788);
  static const Color sagePrimaryContainerDark = Color(0xFF1D352B);
  static const Color sageOnPrimaryContainerDark = Color(0xFFE6F4ED);
  static const Color sageOutlineDark = Color(0xFF2A2E31);
  static const Color sageTextLight = Color(0xFFF2F4F3);
  static const Color sageTextMutedDark = Color(0xFF8E9490);

  // --- 2. Obsidian Minimal (Architectural / True OLED Titanium & Smoke) ---
  static const Color obsidianBgDark = Color(0xFF000000);
  static const Color obsidianSurfaceDark = Color(0xFF0C0C0E);
  static const Color obsidianSurfaceContainerDark = Color(0xFF141418);
  static const Color obsidianSurfaceVariantDark = Color(0xFF202026);
  static const Color obsidianPrimaryDark = Color(0xFFE4E4E7);
  static const Color obsidianPrimaryContainerDark = Color(0xFF27272E);
  static const Color obsidianOnPrimaryContainerDark = Color(0xFFFAFAFA);
  static const Color obsidianOutlineDark = Color(0xFF32323A);
  static const Color obsidianTextLight = Color(0xFFFAFAFA);
  static const Color obsidianTextMutedDark = Color(0xFFA1A1AA);

  static const Color obsidianBgLight = Color(0xFFF6F6F8);
  static const Color obsidianSurfaceLight = Color(0xFFFFFFFF);
  static const Color obsidianPrimaryLight = Color(0xFF18181B);
  static const Color obsidianPrimaryContainerLight = Color(0xFFE4E4E8);

  // --- 3. Rose Quartz & Sand (Gentle Mineral / Dusty Rose & Dune) ---
  static const Color candyBgLight = Color(0xFFFAF7F6);
  static const Color candyPrimaryLight = Color(0xFF7D4954);
  static const Color candyPrimaryContainerLight = Color(0xFFF3DADF);
  static const Color candySecondaryLight = Color(0xFF80624E);
  static const Color candySecondaryContainerLight = Color(0xFFEFE5DC);
  static const Color candyTertiaryLight = Color(0xFF6B5876);

  static const Color candyBgDark = Color(0xFF120D0E);
  static const Color candySurfaceDark = Color(0xFF1A1315);
  static const Color candySurfaceContainerDark = Color(0xFF241A1D);
  static const Color candySurfaceVariantDark = Color(0xFF2E2226);
  static const Color candyPrimaryDark = Color(0xFFDA8B9A);
  static const Color candyPrimaryContainerDark = Color(0xFF471B24);
  static const Color candyOnPrimaryContainerDark = Color(0xFFFCEAEF);
  static const Color candyOutlineDark = Color(0xFF38252A);
  static const Color candyTextLight = Color(0xFFFDF5F6);
  static const Color candyTextMutedDark = Color(0xFFA38990);

  // --- 4. Dusk & Lavender (Calm Evening / Nordic Lilac & Slate) ---
  static const Color synthBgLight = Color(0xFFF8F7FB);
  static const Color synthPrimaryLight = Color(0xFF534C75);
  static const Color synthPrimaryContainerLight = Color(0xFFE2DEF2);
  static const Color synthSecondaryLight = Color(0xFF5E7385);
  static const Color synthSecondaryContainerLight = Color(0xFFDFE8EF);

  static const Color synthBgDark = Color(0xFF0D0C14);
  static const Color synthSurfaceDark = Color(0xFF141320);
  static const Color synthSurfaceContainerDark = Color(0xFF1C1A2B);
  static const Color synthSurfaceVariantDark = Color(0xFF26243A);
  static const Color synthPrimaryDark = Color(0xFFA79FE0);
  static const Color synthPrimaryContainerDark = Color(0xFF2C2552);
  static const Color synthOnPrimaryContainerDark = Color(0xFFEBE8FA);
  static const Color synthOutlineDark = Color(0xFF2F2B48);
  static const Color synthTextLight = Color(0xFFF7F6FD);
  static const Color synthTextMutedDark = Color(0xFF908CBA);

  // --- 5. Sakura & Matcha (Japanese Zen / Soft Blossom & Tea) ---
  static const Color sakuraBgLight = Color(0xFFFCF9FA);
  static const Color sakuraPrimaryLight = Color(0xFF8A4456);
  static const Color sakuraPrimaryContainerLight = Color(0xFFF6DAE2);
  static const Color sakuraSecondaryLight = Color(0xFF556B52);
  static const Color sakuraSecondaryContainerLight = Color(0xFFE2EAE0);

  static const Color sakuraBgDark = Color(0xFF120D10);
  static const Color sakuraSurfaceDark = Color(0xFF1A1217);
  static const Color sakuraSurfaceContainerDark = Color(0xFF23181F);
  static const Color sakuraSurfaceVariantDark = Color(0xFF2E2029);
  static const Color sakuraPrimaryDark = Color(0xFFE38EA3);
  static const Color sakuraPrimaryContainerDark = Color(0xFF451724);
  static const Color sakuraOnPrimaryContainerDark = Color(0xFFFCE8ED);
  static const Color sakuraOutlineDark = Color(0xFF38232D);
  static const Color sakuraTextLight = Color(0xFFFDF5F7);
  static const Color sakuraTextMutedDark = Color(0xFFA68894);

  // --- 6. Nordic Mist (Scandinavian / Slate Blue & Sea Salt) ---
  static const Color nordicBgDark = Color(0xFF090E13);
  static const Color nordicSurfaceDark = Color(0xFF10171F);
  static const Color nordicSurfaceContainerDark = Color(0xFF17202B);
  static const Color nordicSurfaceVariantDark = Color(0xFF212D3C);
  static const Color nordicPrimaryDark = Color(0xFF7CAEC9);
  static const Color nordicPrimaryContainerDark = Color(0xFF173447);
  static const Color nordicOnPrimaryContainerDark = Color(0xFFE1F0F7);
  static const Color nordicOutlineDark = Color(0xFF263749);
  static const Color nordicTextLight = Color(0xFFF2F7FA);
  static const Color nordicTextMutedDark = Color(0xFF7A97AD);

  static const Color nordicBgLight = Color(0xFFF6F9FA);
  static const Color nordicSurfaceLight = Color(0xFFEDF3F5);
  static const Color nordicPrimaryLight = Color(0xFF345468);
  static const Color nordicPrimaryContainerLight = Color(0xFFCFE0E8);
  static const Color nordicSecondaryLight = Color(0xFF4F7575);
  static const Color nordicSecondaryContainerLight = Color(0xFFD6E8E8);

  // --- 7. Terracotta & Oat (Warm Tuscan Clay & Roasted Linen) ---
  static const Color sunsetBgDark = Color(0xFF120D0A);
  static const Color sunsetSurfaceDark = Color(0xFF1A1410);
  static const Color sunsetSurfaceContainerDark = Color(0xFF241B16);
  static const Color sunsetSurfaceVariantDark = Color(0xFF2F241E);
  static const Color sunsetPrimaryDark = Color(0xFFE08C70);
  static const Color sunsetPrimaryContainerDark = Color(0xFF4A2014);
  static const Color sunsetOnPrimaryContainerDark = Color(0xFFFCE9E2);
  static const Color sunsetOutlineDark = Color(0xFF38261F);
  static const Color sunsetTextLight = Color(0xFFFAF5F2);
  static const Color sunsetTextMutedDark = Color(0xFFA3897E);

  static const Color sunsetBgLight = Color(0xFFFAF7F2);
  static const Color sunsetSurfaceLight = Color(0xFFF3EFE8);
  static const Color sunsetPrimaryLight = Color(0xFF874B38);
  static const Color sunsetPrimaryContainerLight = Color(0xFFF5E1D5);
  static const Color sunsetSecondaryLight = Color(0xFF946B4E);
  static const Color sunsetSecondaryContainerLight = Color(0xFFF7ECE3);

  // --- 8. Matcha & Cream (Zen Botanical / Moss & Rice Paper) ---
  static const Color cyberBgDark = Color(0xFF0A1109);
  static const Color cyberSurfaceDark = Color(0xFF111A10);
  static const Color cyberSurfaceContainerDark = Color(0xFF182417);
  static const Color cyberSurfaceVariantDark = Color(0xFF213020);
  static const Color cyberPrimaryDark = Color(0xFF72A868);
  static const Color cyberPrimaryContainerDark = Color(0xFF1E3B19);
  static const Color cyberOnPrimaryContainerDark = Color(0xFFE8F2E4);
  static const Color cyberOutlineDark = Color(0xFF293B27);
  static const Color cyberTextLight = Color(0xFFF3FAF1);
  static const Color cyberTextMutedDark = Color(0xFF809B7A);

  static const Color cyberBgLight = Color(0xFFFAFBF6);
  static const Color cyberSurfaceLight = Color(0xFFF2F5ED);
  static const Color cyberPrimaryLight = Color(0xFF3D5737);
  static const Color cyberPrimaryContainerLight = Color(0xFFDDE8D6);
  static const Color cyberSecondaryLight = Color(0xFF5E7A56);
  static const Color cyberSecondaryContainerLight = Color(0xFFE4EDE1);

  // --- 9. Pastel Bloom (Playful, Fresh & Vibrant Solid-First Light Theme) ---
  static const Color pastelBloomBgLight = Color(0xFFFFF3EC);
  static const Color pastelBloomSurfaceLight = Color(0xFFFFFFFF);
  static const Color pastelBloomPrimaryLight = Color(0xFFEA5846);
  static const Color pastelBloomPrimaryContainerLight = Color(0xFFFFDCD6);
  static const Color pastelBloomOnPrimaryContainerLight = Color(0xFF5E170E);
  static const Color pastelBloomSecondaryLight = Color(0xFF1F9D8B);
  static const Color pastelBloomSecondaryContainerLight = Color(0xFFD2F2EB);
  static const Color pastelBloomTertiaryLight = Color(0xFF7C5CBF);

  static const Color pastelBloomBgDark = Color(0xFF15101D);
  static const Color pastelBloomSurfaceDark = Color(0xFF1F182B);
  static const Color pastelBloomSurfaceContainerDark = Color(0xFF282038);
  static const Color pastelBloomSurfaceVariantDark = Color(0xFF342A48);
  static const Color pastelBloomPrimaryDark = Color(0xFFFF8775);
  static const Color pastelBloomPrimaryContainerDark = Color(0xFF5A211A);
  static const Color pastelBloomOnPrimaryContainerDark = Color(0xFFFFE5E0);
  static const Color pastelBloomOutlineDark = Color(0xFF423659);
  static const Color pastelBloomTextLight = Color(0xFFFAF6FF);
  static const Color pastelBloomTextMutedDark = Color(0xFFB5AACD);

  // --- 10. Signature Image-Based Themes (Velvet Horizon, Amethyst Dusk, Emerald Sanctuary, Cerulean Tide, Solstice Bloom) ---
  static const Color velvetCoralPrimaryLight = Color(0xFFC83E3B);
  static const Color velvetCoralSecondaryLight = Color(0xFF0E7D75);
  static const Color velvetCoralPrimaryDark = Color(0xFFFF8C82);

  static const Color amethystDuskPrimaryLight = Color(0xFF6242B8);
  static const Color amethystDuskSecondaryLight = Color(0xFFB33D7B);
  static const Color amethystDuskPrimaryDark = Color(0xFFC9B0FF);

  static const Color emeraldSanctuaryPrimaryLight = Color(0xFF1A6B50);
  static const Color emeraldSanctuarySecondaryLight = Color(0xFF9D6114);
  static const Color emeraldSanctuaryPrimaryDark = Color(0xFF64E2AE);

  static const Color ceruleanTidePrimaryLight = Color(0xFF1068A8);
  static const Color ceruleanTideSecondaryLight = Color(0xFF4757C4);
  static const Color ceruleanTidePrimaryDark = Color(0xFF63D4F7);

  static const Color solsticeBloomPrimaryLight = Color(0xFFA65210);
  static const Color solsticeBloomSecondaryLight = Color(0xFFB33E52);
  static const Color solsticeBloomPrimaryDark = Color(0xFFFFC164);

  // Expanded Signature Image-Based Themes (Sakura Dawn, Moonlit Lotus, Whispering Pines, Cashmere Dunes, Starlight Sanctuary)
  static const Color sakuraDawnPrimaryLight = Color(0xFFB03A64);
  static const Color sakuraDawnSecondaryLight = Color(0xFF6B5368);
  static const Color sakuraDawnPrimaryDark = Color(0xFFFFA6C5);

  static const Color moonlitLotusPrimaryLight = Color(0xFF3F51A8);
  static const Color moonlitLotusSecondaryLight = Color(0xFF1E6E78);
  static const Color moonlitLotusPrimaryDark = Color(0xFFB4C5FF);

  static const Color whisperingPinesPrimaryLight = Color(0xFF276354);
  static const Color whisperingPinesSecondaryLight = Color(0xFF6E6235);
  static const Color whisperingPinesPrimaryDark = Color(0xFF8BE3C8);

  static const Color cashmereDunesPrimaryLight = Color(0xFF945634);
  static const Color cashmereDunesSecondaryLight = Color(0xFF7A4E6E);
  static const Color cashmereDunesPrimaryDark = Color(0xFFF7BC99);

  static const Color starlightSanctuaryPrimaryLight = Color(0xFF0F6E7A);
  static const Color starlightSanctuarySecondaryLight = Color(0xFF5D4BB0);
  static const Color starlightSanctuaryPrimaryDark = Color(0xFF6FE7F2);

  // --- Fifty Shades Movie Trilogy Palettes ---
  // Chapter I: Fifty Shades of Grey (Seattle Escala Penthouse & Christian's World)
  static const Color greyPenthouseBgDark = Color(0xFF090A0E);
  static const Color greyPenthouseSurfaceDark = Color(0xFF14151C);
  static const Color greyPenthousePrimaryDark = Color(0xFFD5D6DC);
  static const Color greyPenthouseCrimsonDark = Color(0xFFE63946);
  static const Color greyPenthouseTieSteelDark = Color(0xFF8E93A4);

  static const Color greyPenthouseBgLight = Color(0xFFF2F3F6);
  static const Color greyPenthouseSurfaceLight = Color(0xFFFFFFFF);
  static const Color greyPenthousePrimaryLight = Color(0xFF20222A);
  static const Color greyPenthouseCrimsonLight = Color(0xFFB51A2B);

  // Chapter II: Fifty Shades Darker (Masquerade Ball & Seduction)
  static const Color darkerMasqueradeBgDark = Color(0xFF08060A);
  static const Color darkerMasqueradeSurfaceDark = Color(0xFF151019);
  static const Color darkerMasqueradePrimaryDark = Color(0xFFE8D5B5); // Champagne Gold
  static const Color darkerMasqueradeWineDark = Color(0xFF9E1B32); // Deep Wine
  static const Color darkerMasqueradeLaceDark = Color(0xFFB7A5C8); // Silver Lace

  static const Color darkerMasqueradeBgLight = Color(0xFFF7F3F5);
  static const Color darkerMasqueradeSurfaceLight = Color(0xFFFFFFFF);
  static const Color darkerMasqueradePrimaryLight = Color(0xFF321A28);
  static const Color darkerMasqueradeWineLight = Color(0xFF881326);

  // Chapter III: Fifty Shades Freed (Aspen, Sunset Freedom & Laters Baby)
  static const Color freedSilkBgDark = Color(0xFF0C090B);
  static const Color freedSilkSurfaceDark = Color(0xFF191316);
  static const Color freedSilkPrimaryDark = Color(0xFFF2A3B3); // Rose Silk
  static const Color freedSilkBlushDark = Color(0xFFD6336C); // Crimson Blush
  static const Color freedSilkPlatinumDark = Color(0xFFDAD6D8);

  static const Color freedSilkBgLight = Color(0xFFFAF6F7);
  static const Color freedSilkSurfaceLight = Color(0xFFFFFFFF);
  static const Color freedSilkPrimaryLight = Color(0xFF381F26);
  static const Color freedSilkBlushLight = Color(0xFFB82558);

  // --- Pastel Habit Card Palette ---
  static const List<Color> habitPastels = [
    Color(0xFFFFDDB3), // Warm Pastel Amber
    Color(0xFFFDE8E1), // Soft Peach / Coral
    Color(0xFFD2E8D4), // Soft Sage Mint
    Color(0xFFE8DEF8), // Lavender
    Color(0xFFCFFAFE), // Soft Sky Cyan
    Color(0xFFFEF3C7), // Morning Butter
  ];

  // Category Colors
  static const List<Color> categoryPalette = [
    Color(0xFF2A4E35),
    Color(0xFF38BDF8),
    Color(0xFFFB923C),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFFA3E635),
    Color(0xFFF43F5E),
    Color(0xFFEAB308),
  ];

  // Functional Status
  static const Color errorRed = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color statusGreen = Color(0xFF22C55E);
  static const Color statusAmber = Color(0xFFF59E0B);
  static const Color statusRed = Color(0xFFEF4444);
  static const Color statusBlue = Color(0xFF3B82F6);

  // Preserved backwards-compatibility getters
  static const Color lightBackground = sageBgLight;
  static const Color lightSurface = Color(0xFFF4F3ED);
  static const Color lightSurfaceVariant = Color(0xFFECEAE2);
  static const Color lightPrimaryText = Color(0xFF191C19);
  static const Color lightSecondaryText = Color(0xFF5A645D);
  static const Color lightPrimaryAccent = sagePrimaryLight;
  static const Color lightAccentHover = Color(0xFF1F3C28);
  static const Color lightAccentLight = sagePrimaryContainerLight;
  static const Color lightBorder = Color(0xFFE0DDD5);
  static const Color lightDivider = Color(0xFFE7E5DC);

  static const Color darkBackground = sageBgDark;
  static const Color darkSurface = sageSurfaceDark;
  static const Color darkSurfaceVariant = sageSurfaceVariantDark;
  static const Color darkPrimaryText = sageTextLight;
  static const Color darkSecondaryText = sageTextMutedDark;
  static const Color darkPrimaryAccent = sagePrimaryDark;
  static const Color darkAccentHover = Color(0xFFA5E6B4);
  static const Color darkAccentLight = sagePrimaryContainerDark;
  static const Color darkBorder = sageOutlineDark;
  static const Color darkDivider = Color(0xFF1A261F);

  static const Color dangerMuted = errorRed;
  static const Color dangerMutedDark = errorRed;
  static const Color dangerMutedLight = errorRed;
}
