import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/theme/arete_appearance_theme.dart';
import 'package:arete/core/theme/arete_calm_backdrop.dart';
import 'package:arete/core/theme/arete_surface.dart';
import 'package:arete/core/theme/movie_edition_theme.dart';
import 'package:arete/core/widgets/arete_card.dart';
import 'package:arete/features/focus/presentation/focus_screen.dart';
import 'package:arete/features/learn/presentation/learn_screen.dart';
import 'package:arete/features/navigation/presentation/more_screen.dart';
import 'package:arete/features/settings/presentation/settings_screen.dart';
import 'package:arete/features/settings/presentation/theme_studio_sheet.dart';
import 'package:arete/features/tasks/presentation/tasks_screen.dart';
import 'package:arete/features/today/presentation/today_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Appearance Customization & Pastel Bloom Tests', () {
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
      'AppSettingsNotifier persists independent gradient & glassmorphism toggles and retains them across theme changes and restarts',
      () async {
        final notifier = AppSettingsNotifier(prefs);
        expect(notifier.state.gradientEffects, isTrue);
        expect(notifier.state.glassmorphismEffects, isTrue);

        // Changing Gradient OFF leaves Glassmorphism ON
        await notifier.setGradientEffects(false);
        expect(notifier.state.gradientEffects, isFalse);
        expect(notifier.state.glassmorphismEffects, isTrue);

        // Switching to Pastel Bloom & another theme retains toggles
        await notifier.setColorPalette('pastel_bloom');
        expect(notifier.state.colorPalette, 'pastel_bloom');
        expect(notifier.state.gradientEffects, isFalse);
        expect(notifier.state.glassmorphismEffects, isTrue);

        // Changing Glassmorphism OFF leaves Gradient OFF
        await notifier.setGlassmorphismEffects(false);
        expect(notifier.state.gradientEffects, isFalse);
        expect(notifier.state.glassmorphismEffects, isFalse);

        // Turning Gradient back ON keeps Glassmorphism OFF
        await notifier.setGradientEffects(true);
        expect(notifier.state.gradientEffects, isTrue);
        expect(notifier.state.glassmorphismEffects, isFalse);

        // Simulated cold restart reads persisted values from SharedPreferences
        final restarted = AppSettingsNotifier(prefs);
        expect(restarted.state.colorPalette, 'pastel_bloom');
        expect(restarted.state.gradientEffects, isTrue);
        expect(restarted.state.glassmorphismEffects, isFalse);

        notifier.dispose();
        restarted.dispose();
      },
    );

    test(
      'Each theme supplies its own distinct solid palette and preserves Fifty Shades unchanged',
      () {
        final palettes = [
          'pastel_bloom',
          'sage_coral',
          'sunset_terracotta',
          'sakura_blossom',
          'nordic_frost',
          'cyberpunk_neon',
          'midnight_orchid',
          'obsidian_minimal',
        ];
        final solidBgs = <Color>{};

        for (final p in palettes) {
          final light = AppTheme.getTheme(
            palette: p,
            isDark: false,
            gradientEffects: false,
            glassmorphismEffects: false,
          );
          final ext = light.extension<AreteAppearanceTheme>();
          expect(ext, isNotNull);
          expect(ext!.gradientEffects, isFalse);
          expect(ext.glassmorphismEffects, isFalse);
          expect(light.scaffoldBackgroundColor, ext.solidScaffoldBg);
          expect(ext.solidCardSurface.a, closeTo(1.0, 0.001));
          solidBgs.add(ext.solidScaffoldBg);
        }

        // Every standard theme has its own distinct solid background colour
        expect(solidBgs.length, palettes.length);

        // Fifty Shades Trilogy remains completely intact
        final grey = AppTheme.getTheme(palette: 'fifty_shades_grey', isDark: true);
        final darker = AppTheme.getTheme(palette: 'fifty_shades_darker', isDark: true);
        final freed = AppTheme.getTheme(palette: 'fifty_shades_freed', isDark: true);
        expect(grey.extension<MovieEditionTheme>()?.glassSurfaces, isTrue);
        expect(darker.extension<MovieEditionTheme>()?.chapter, 'darker');
        expect(freed.extension<MovieEditionTheme>()?.chapter, 'freed');
      },
    );

    testWidgets(
      'All four Gradient x Glassmorphism combinations control BackdropFilter blur, surface opacity, and gradients accurately',
      (tester) async {
        final combos = <(bool, bool, bool, bool)>[
          // (grad, glass, expectBackdropFilter, expectOpaqueCard)
          (true, true, true, false),
          (true, false, false, true),
          (false, true, true, false),
          (false, false, false, true),
        ];

        for (final (grad, glass, expectBlur, expectOpaque) in combos) {
          late BoxDecoration inspectedCardDeco;

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.getTheme(
                palette: 'pastel_bloom',
                isDark: false,
                gradientEffects: grad,
                glassmorphismEffects: glass,
              ),
              home: Scaffold(
                body: AreteScreenCanvas(
                  child: Center(
                    child: Builder(
                      builder: (ctx) {
                        inspectedCardDeco = AreteSurface.cardDecoration(ctx);
                        return const AreteCard(child: Text('Preview Item'));
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          // Allow MaterialApp's default 200ms AnimatedTheme transition to settle completely.
          await tester.pump(const Duration(milliseconds: 300));

          expect(
            find.byType(BackdropFilter),
            expectBlur ? findsAtLeastNWidgets(1) : findsNothing,
            reason: 'Blur mismatch for grad=$grad, glass=$glass',
          );

          if (!grad || !glass) {
            expect(
              inspectedCardDeco.gradient,
              isNull,
              reason: 'Card gradient must be null for grad=$grad, glass=$glass',
            );
            expect(inspectedCardDeco.color, isNotNull);
            if (expectOpaque) {
              expect(
                inspectedCardDeco.color!.a,
                closeTo(1.0, 0.001),
                reason: 'Card must be 100% opaque when Glassmorphism is OFF',
              );
            } else {
              expect(
                inspectedCardDeco.color!.a,
                lessThan(1.0),
                reason: 'Card must remain translucent when Glassmorphism is ON',
              );
            }
          } else {
            expect(inspectedCardDeco.gradient, isNotNull);
          }

          // When Gradient is OFF, AreteCalmBackdrop renders a solid ColoredBox instead of aurora CustomPaint
          expect(
            find.descendant(
              of: find.byType(AreteCalmBackdrop),
              matching: find.byType(CustomPaint),
            ),
            grad ? findsOneWidget : findsNothing,
          );
        }
      },
    );

    testWidgets(
      'ThemeStudioSheet & SettingsScreen show Pastel Bloom, Gradient Effects & Glassmorphism Effects toggles with live preview and zero overflow on 360dp',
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
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Pastel Bloom (Light)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(find.text('Pastel Bloom (Light)'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('toggle_glassmorphism_effects')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();

        expect(find.text('APPEARANCE CUSTOMIZATION'), findsOneWidget);
        expect(find.text('Gradient Effects'), findsOneWidget);
        expect(find.text('Glassmorphism Effects'), findsOneWidget);
        expect(find.byKey(const ValueKey('appearance_live_preview')), findsOneWidget);
        expect(find.text('Gradient • Glass'), findsOneWidget);

        // Toggle Gradient OFF cleanly while keeping Glassmorphism ON
        await tester.tap(find.byKey(const ValueKey('toggle_gradient_effects')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Solid • Glass'), findsOneWidget);

        // Toggle Glassmorphism OFF cleanly while keeping Solid mode
        await tester.tap(find.byKey(const ValueKey('toggle_glassmorphism_effects')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Solid • Opaque'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'Core screens render cleanly in Pastel Bloom Solid+Opaque mode and Gradient+Glass mode with zero overflow on 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final combo in [(false, false), (true, true)]) {
          final screens = [
            const TodayScreen(),
            const TasksScreen(),
            const FocusScreen(),
            const LearnScreen(),
            const MoreScreen(),
            const SettingsScreen(),
          ];

          for (final screen in screens) {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                ],
                child: MaterialApp(
                  theme: AppTheme.getTheme(
                    palette: 'pastel_bloom',
                    isDark: false,
                    gradientEffects: combo.$1,
                    glassmorphismEffects: combo.$2,
                  ),
                  home: screen,
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            await tester.pump(const Duration(seconds: 10));

            final err = tester.takeException();
            expect(
              err,
              isNull,
              reason:
                  'Unexpected error on ${screen.runtimeType} for grad=${combo.$1}, glass=${combo.$2}: $err',
            );

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 10));
          }
        }
      },
    );
  });
}
