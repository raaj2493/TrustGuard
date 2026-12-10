import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/database/database_service.dart';
import 'core/providers/app_settings_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/arete_appearance_theme.dart';
import 'features/focus/data/pip_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Storage & Preferences
  final prefs = await SharedPreferences.getInstance();

  // Initialize SQLite Database (starts 100% fresh and private for new users)
  try {
    final dbService = DatabaseService.instance;
    await dbService.initDatabase();
  } catch (e) {
    debugPrint('Database initialization warning: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const AreteApp(),
    ),
  );
}

class AreteApp extends ConsumerStatefulWidget {
  const AreteApp({super.key});

  @override
  ConsumerState<AreteApp> createState() => _AreteAppState();
}

class _AreteAppState extends ConsumerState<AreteApp> with WidgetsBindingObserver {
  String _lastSyncedOverlayKey = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pipService = ref.read(pipServiceProvider);
      pipService.setOverlayOpacityListener((opacity) {
        if (!mounted) return;
        ref.read(appSettingsProvider.notifier).setOverlayOpacity(opacity);
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (mounted) {
      setState(() {});
    }
  }

  void _syncNativeOverlayTheme(AppSettings settings, ThemeData lightTheme, ThemeData darkTheme) {
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final bool isDark = settings.themeMode == ThemeMode.dark ||
        (settings.themeMode == ThemeMode.system &&
            platformBrightness == Brightness.dark);

    final activeTheme = isDark ? darkTheme : lightTheme;
    final appearance = activeTheme.extension<AreteAppearanceTheme>();
    final cs = activeTheme.colorScheme;

    final backgroundCanvas =
        appearance?.solidScaffoldBg ?? activeTheme.scaffoldBackgroundColor;
    final surfaceCard = appearance?.solidCardSurface ?? cs.surface;
    final surfaceSubtle = cs.surfaceContainerHighest;
    final primaryAccent = cs.primary;
    final primaryContainer = cs.primaryContainer;
    final textPrimary = cs.onSurface;
    final textSecondary = cs.onSurfaceVariant;
    final hairlineDivider = appearance?.solidBorder ?? activeTheme.dividerColor;
    final opacity = settings.overlayOpacity.clamp(0.40, 1.0);
    final blockCardOpacity = settings.blockCardOpacity.clamp(0.0, 1.0);
    final blockCustomText = settings.blockCustomText;
    final blockTextPosition = settings.blockTextPosition;
    final blockTextSizeSp = settings.blockTextSizeSp.clamp(12.0, 28.0);

    final key =
        '${settings.colorPalette}|$isDark|${backgroundCanvas.toARGB32()}|${surfaceCard.toARGB32()}|${surfaceSubtle.toARGB32()}|${primaryAccent.toARGB32()}|${primaryContainer.toARGB32()}|${textPrimary.toARGB32()}|${textSecondary.toARGB32()}|${hairlineDivider.toARGB32()}|${opacity.toStringAsFixed(3)}|${blockCardOpacity.toStringAsFixed(3)}|$blockCustomText|$blockTextPosition|${blockTextSizeSp.toStringAsFixed(1)}';
    if (key == _lastSyncedOverlayKey) return;
    _lastSyncedOverlayKey = key;

    ref.read(pipServiceProvider).syncOverlayTheme(
          backgroundCanvas: backgroundCanvas,
          surfaceCard: surfaceCard,
          surfaceSubtle: surfaceSubtle,
          primaryAccent: primaryAccent,
          primaryContainer: primaryContainer,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          hairlineDivider: hairlineDivider,
          overlayOpacity: opacity,
          blockCardOpacity: blockCardOpacity,
          blockCustomText: blockCustomText,
          blockTextPosition: blockTextPosition,
          blockTextSizeSp: blockTextSizeSp,
          isDark: isDark,
        );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);

    final lightTheme = AppTheme.getTheme(
      palette: settings.colorPalette,
      isDark: false,
      gradientEffects: settings.gradientEffects,
      glassmorphismEffects: settings.glassmorphismEffects,
      enhancedTypographyUi: settings.enhancedTypographyUiEnabled,
    );
    final darkTheme = AppTheme.getTheme(
      palette: settings.colorPalette,
      isDark: true,
      gradientEffects: settings.gradientEffects,
      glassmorphismEffects: settings.glassmorphismEffects,
      enhancedTypographyUi: settings.enhancedTypographyUiEnabled,
    );

    _syncNativeOverlayTheme(settings, lightTheme, darkTheme);

    return MaterialApp.router(
      title: 'Areté',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: settings.themeMode,
      routerConfig: appRouter,
    );
  }
}
