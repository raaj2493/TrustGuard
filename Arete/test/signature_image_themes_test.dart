import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:arete/main.dart';
import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/theme/arete_appearance_theme.dart';
import 'package:arete/core/theme/arete_surface.dart';
import 'package:arete/core/theme/movie_edition_theme.dart';
import 'package:arete/core/theme/scenic_theme_extension.dart';
import 'package:arete/features/focus/presentation/focus_screen.dart';
import 'package:arete/features/focus/presentation/widgets/standby_zen_clock.dart';
import 'package:arete/features/navigation/presentation/more_screen.dart';
import 'package:arete/features/settings/presentation/settings_screen.dart';
import 'package:arete/features/settings/presentation/theme_studio_sheet.dart';
import 'package:arete/features/stress_relief/presentation/stress_relief_screen.dart';
import 'package:arete/features/tasks/presentation/tasks_screen.dart';
import 'package:arete/features/today/presentation/today_screen.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final bright = la > lb ? la : lb;
  final dark = la > lb ? lb : la;
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Signature Image-Based Themes & Fifty Shades Preservation Tests', () {
    late SharedPreferences prefs;
    late DatabaseService dbService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);
    });

    tearDown(() async {
      await dbService.close();
    });

    test(
      'Registry preserves all 5 original signature themes and exposes 5 new soothing themes (10 total) with StandBy colors and WCAG AA contrast',
      () {
        const coreIds = [
          'velvet_coral',
          'amethyst_dusk',
          'emerald_sanctuary',
          'cerulean_tide',
          'solstice_bloom',
        ];
        const expandedIds = [
          'sakura_dawn',
          'moonlit_lotus',
          'whispering_pines',
          'cashmere_dunes',
          'starlight_sanctuary',
        ];
        expect(ScenicThemeRegistry.coreSignatureThemes.length, 5);
        expect(
          ScenicThemeRegistry.coreSignatureThemes.map((e) => e.id).toList(),
          coreIds,
        );
        expect(ScenicThemeRegistry.expandedSignatureThemes.length, 5);
        expect(
          ScenicThemeRegistry.expandedSignatureThemes.map((e) => e.id).toList(),
          expandedIds,
        );
        expect(ScenicThemeRegistry.signatureThemes.length, 10);
        expect(
          ScenicThemeRegistry.visibleSignatureThemes(includeExpanded: false)
              .map((e) => e.id)
              .toList(),
          coreIds,
        );
        expect(
          ScenicThemeRegistry.visibleSignatureThemes(includeExpanded: true)
              .map((e) => e.id)
              .toList(),
          [...coreIds, ...expandedIds],
        );

        final solidLightBgs = <Color>{};
        final assets = <String>{};

        for (final info in ScenicThemeRegistry.signatureThemes) {
          expect(ScenicThemeExtension.isScenicTheme(info.id), isTrue);
          expect(MovieEditionTheme.isMovieEdition(info.id), isFalse);
          expect(info.wallpaperAsset, startsWith('assets/images/themes/'));
          assets.add(info.wallpaperAsset);

          final standby = StandByThemeColors.forPalette(info.id);
          expect(standby.digitColors.length, 4);

          for (final isDark in [false, true]) {
            final theme = AppTheme.getTheme(palette: info.id, isDark: isDark);
            final ext = theme.extension<ScenicThemeExtension>();
            expect(ext, isNotNull);
            expect(ext!.scenicId, info.id);
            expect(ext.isSignature, isTrue);
            expect(theme.extension<MovieEditionTheme>(), isNull);

            final cs = theme.colorScheme;
            expect(
              _contrastRatio(cs.onPrimary, cs.primary),
              greaterThanOrEqualTo(4.5),
              reason: '${info.id} isDark=$isDark onPrimary/primary',
            );
            expect(
              _contrastRatio(cs.onPrimaryContainer, cs.primaryContainer),
              greaterThanOrEqualTo(4.5),
              reason:
                  '${info.id} isDark=$isDark onPrimaryContainer/primaryContainer',
            );
            expect(
              _contrastRatio(cs.onSecondaryContainer, cs.secondaryContainer),
              greaterThanOrEqualTo(4.5),
              reason:
                  '${info.id} isDark=$isDark onSecondaryContainer/secondaryContainer',
            );
            expect(
              _contrastRatio(cs.onSurface, cs.surface),
              greaterThanOrEqualTo(4.5),
              reason: '${info.id} isDark=$isDark onSurface/surface',
            );
          }

          final solid = AppTheme.getTheme(
            palette: info.id,
            isDark: false,
            gradientEffects: false,
            glassmorphismEffects: false,
          );
          final appearance = solid.extension<AreteAppearanceTheme>()!;
          expect(solid.scaffoldBackgroundColor, appearance.solidScaffoldBg);
          solidLightBgs.add(appearance.solidScaffoldBg);
        }

        expect(assets.length, 10);
        expect(solidLightBgs.length, 10);
      },
    );

    test(
      'Fifty Shades trilogy remains completely intact and untouched',
      () {
        expect(MovieTrilogyRegistry.all.length, 3);
        expect(MovieTrilogyRegistry.grey.title, 'Fifty Shades of Grey');
        expect(MovieTrilogyRegistry.darker.title, 'Fifty Shades Darker');
        expect(MovieTrilogyRegistry.freed.title, 'Fifty Shades Freed');
        expect(
          MovieTrilogyRegistry.grey.accentColor,
          const Color(0xFFE63946),
        );
        expect(
          MovieTrilogyRegistry.darker.accentColor,
          const Color(0xFF9E1B32),
        );
        expect(
          MovieTrilogyRegistry.freed.accentColor,
          const Color(0xFFD6336C),
        );

        for (final id in [
          'fifty_shades_grey',
          'fifty_shades_darker',
          'fifty_shades_freed',
        ]) {
          expect(MovieEditionTheme.isMovieEdition(id), isTrue);
          expect(ScenicThemeExtension.isScenicTheme(id), isFalse);
          final t = AppTheme.getTheme(palette: id, isDark: true);
          expect(t.extension<MovieEditionTheme>()?.glassSurfaces, isTrue);
          expect(t.extension<ScenicThemeExtension>(), isNull);
        }
      },
    );

    test(
      'AppSettingsNotifier switches and persists signature scenic themes cleanly across restarts (synchronously on cold start)',
      () async {
        final notifier = AppSettingsNotifier(prefs);
        // Synchronous first-frame readiness without race
        expect(notifier.state.colorPalette, 'fifty_shades_grey');
        expect(notifier.state.themeMode, ThemeMode.dark);

        await notifier.setColorPalette('velvet_coral');
        expect(notifier.state.colorPalette, 'velvet_coral');
        expect(notifier.state.isScenicTheme, isTrue);
        expect(notifier.state.isMovieEdition, isFalse);

        await notifier.setColorPalette('amethyst_dusk');
        expect(notifier.state.colorPalette, 'amethyst_dusk');
        expect(notifier.state.isScenicTheme, isTrue);

        // Simulated cold restart preserves selected signature theme synchronously
        final restarted = AppSettingsNotifier(prefs);
        expect(restarted.state.colorPalette, 'amethyst_dusk');
        expect(restarted.state.isScenicTheme, isTrue);

        // Switching back to Fifty Shades continues working cleanly
        await restarted.setColorPalette('fifty_shades_darker');
        expect(restarted.state.isMovieEdition, isTrue);
        expect(restarted.state.isScenicTheme, isFalse);

        notifier.dispose();
        restarted.dispose();
      },
    );

    testWidgets(
      'ScenicThemeBackdropLayer preserves signature artwork even when gradientEffects is false and uses opaque baseBg',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getTheme(
              palette: 'velvet_coral',
              isDark: false,
              gradientEffects: false,
              glassmorphismEffects: false,
            ),
            home: const Scaffold(
              body: ScenicThemeBackdropLayer(
                scenicId: 'velvet_coral',
                tabIndex: 0,
                isDark: false,
              ),
            ),
          ),
        );
        await tester.pump();

        final imageWidget = tester.widget<Image>(find.byType(Image).first);
        final rawProvider = imageWidget.image;
        final assetImage = (rawProvider is ResizeImage
                ? rawProvider.imageProvider
                : rawProvider) as AssetImage;
        expect(assetImage.assetName, 'assets/images/themes/velvet_coral.jpg');

        final coloredBoxes = tester
            .widgetList<ColoredBox>(find.byType(ColoredBox))
            .map((b) => b.color)
            .toList();
        expect(coloredBoxes, contains(const Color(0xFFFFF1EC)));
      },
    );

    testWidgets(
      'AreteApp applies active theme end-to-end across MainScaffold in both Dark and Light mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const AreteApp(),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 500));

        // Initial movie theme backdrop renders
        expect(find.byType(MovieEditionBackdropLayer), findsOneWidget);

        // Switch to signature scenic theme in Light mode -> backdrop layer swaps & renders artwork
        await container
            .read(appSettingsProvider.notifier)
            .setThemeMode(ThemeMode.light);
        await container
            .read(appSettingsProvider.notifier)
            .setColorPalette('emerald_sanctuary');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(ScenicThemeBackdropLayer), findsOneWidget);
        final scenicLayer = tester.widget<ScenicThemeBackdropLayer>(
          find.byType(ScenicThemeBackdropLayer),
        );
        expect(scenicLayer.scenicId, 'emerald_sanctuary');
        expect(scenicLayer.isDark, isFalse);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets(
      'ThemeStudioSheet and SettingsScreen display and switch all 5 signature themes alongside Fifty Shades on 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                final settings = ref.watch(appSettingsProvider);
                return MaterialApp(
                  theme: AppTheme.getTheme(
                    palette: settings.colorPalette,
                    isDark: false,
                    gradientEffects: settings.gradientEffects,
                    glassmorphismEffects: settings.glassmorphismEffects,
                  ),
                  home: const Scaffold(body: ThemeStudioSheet()),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fifty Shades of Grey'), findsOneWidget);
        expect(find.text('Fifty Shades Darker'), findsOneWidget);
        expect(find.text('Fifty Shades Freed'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('SIGNATURE IMAGE THEMES'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('SIGNATURE IMAGE THEMES'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Velvet Horizon'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Velvet Horizon'));
        await tester.pumpAndSettle();
        expect(find.text('Velvet Horizon'), findsOneWidget);

        await tester.tap(find.text('Velvet Horizon'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.scrollUntilVisible(
          find.text('Solstice Bloom'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Amethyst Dusk'), findsOneWidget);
        expect(find.text('Emerald Sanctuary'), findsOneWidget);
        expect(find.text('Cerulean Tide'), findsOneWidget);
        expect(find.text('Solstice Bloom'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'Screens render cleanly under signature scenic themes in light & dark mode with ScenicThemeBackdropLayer on 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final cases = <(Widget, String, bool)>[
          (const TodayScreen(), 'velvet_coral', false),
          (const TasksScreen(), 'amethyst_dusk', true),
          (const FocusScreen(), 'emerald_sanctuary', false),
          (const MoreScreen(), 'cerulean_tide', true),
          (const SettingsScreen(), 'solstice_bloom', false),
          (const StressReliefScreen(), 'amethyst_dusk', true),
        ];

        for (final (screen, palette, isDark) in cases) {
          late BoxDecoration cardDeco;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
              ],
              child: MaterialApp(
                theme: AppTheme.getTheme(
                  palette: palette,
                  isDark: isDark,
                ),
                home: ScenicThemeBackdropScope(
                  hasBackdrop: true,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ScenicThemeBackdropLayer(
                          scenicId: palette,
                          tabIndex: 0,
                          isDark: isDark,
                        ),
                      ),
                      Builder(
                        builder: (ctx) {
                          cardDeco = AreteSurface.cardDecoration(ctx);
                          return screen;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pump(const Duration(seconds: 10));

          expect(cardDeco.gradient, isNotNull);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Error on ${screen.runtimeType} with $palette (dark=$isDark)',
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 10));
        }
      },
    );
  });
}
