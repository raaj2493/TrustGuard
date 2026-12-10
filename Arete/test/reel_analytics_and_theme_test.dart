import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/theme/movie_edition_theme.dart';
import 'package:arete/features/screentime/data/screen_time_providers.dart';
import 'package:arete/features/screentime/data/screen_time_repository.dart';
import 'package:arete/features/screentime/domain/reel_analytics_model.dart';
import 'package:arete/features/screentime/presentation/reels_analytics_screen.dart';

class _FakeReelsRepository extends ScreenTimeRepository {
  ReelAnalyticsData current;
  final List<({bool enabled, int limit})> updates = [];
  final List<int> customGoalUpdates = [];

  _FakeReelsRepository({
    required super.prefs,
    required this.current,
  });

  @override
  Future<ReelAnalyticsData> getReelAnalytics() async => current;

  @override
  Future<ReelAnalyticsData> setCustomReelGoal(int goal) async {
    customGoalUpdates.add(goal);
    current = current.copyWith(customReelGoal: goal);
    return current;
  }

  @override
  Future<ReelAnalyticsData> setReelsLimitConfig({
    required bool enabled,
    required int dailyLimit,
  }) async {
    updates.add((enabled: enabled, limit: dailyLimit));
    current = current.copyWith(
      limitEnabled: enabled,
      dailyLimit: dailyLimit,
      remainingReels: (dailyLimit - current.todayCount).clamp(0, 500),
      limitReached: current.todayCount >= dailyLimit,
      isBlockingActive: enabled && current.todayCount >= dailyLimit,
    );
    return current;
  }
}

void main() {
  group('BrainConditionLevel & Progressive Brain State Tests', () {
    test('Maps Reel counts to updated deterministic BrainConditionLevel thresholds', () {
      expect(BrainConditionLevel.fromReelCount(0), BrainConditionLevel.fresh);
      expect(BrainConditionLevel.fromReelCount(30), BrainConditionLevel.fresh);
      expect(
        BrainConditionLevel.fromReelCount(31),
        BrainConditionLevel.slightlyTired,
      );
      expect(
        BrainConditionLevel.fromReelCount(60),
        BrainConditionLevel.slightlyTired,
      );
      expect(BrainConditionLevel.fromReelCount(61), BrainConditionLevel.tired);
      expect(BrainConditionLevel.fromReelCount(100), BrainConditionLevel.tired);
      expect(
        BrainConditionLevel.fromReelCount(101),
        BrainConditionLevel.overloaded,
      );
      expect(
        BrainConditionLevel.fromReelCount(200),
        BrainConditionLevel.overloaded,
      );
    });

    test('Vitality and continuous BrainVisualSnapshot progress monotonically across 5..150 Reels', () {
      const checkpoints = [0, 5, 20, 35, 55, 75, 100, 150];
      double prevDamage = -1;
      int prevVitality = 101;
      Color? prevColor;
      for (final count in checkpoints) {
        final v = BrainConditionLevel.vitalityPercent(count);
        final snap = BrainVisualSnapshot.fromReelCount(count);
        expect(snap.damage, greaterThan(prevDamage), reason: 'at $count Reels');
        expect(v, lessThanOrEqualTo(prevVitality), reason: 'at $count Reels');
        expect(snap.baseBrainColor, isNot(equals(prevColor)), reason: 'color mutates continuously at $count Reels');
        prevDamage = snap.damage;
        prevVitality = v;
        prevColor = snap.baseBrainColor;
      }
      expect(BrainVisualSnapshot.fromReelCount(5).crackCount, 0);
      expect(BrainVisualSnapshot.fromReelCount(35).crackCount, greaterThanOrEqualTo(1));
      expect(BrainVisualSnapshot.fromReelCount(75).crackCount, greaterThanOrEqualTo(3));
      expect(BrainVisualSnapshot.fromReelCount(150).crackCount, greaterThanOrEqualTo(5));
    });
  });

  group('ReelAnalyticsData Parsing & Calculations Tests', () {
    test('Correctly parses today, yesterday, overall, and historical usage', () {
      final now = DateTime.now();
      final todayKey =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final yesterday = now.subtract(const Duration(days: 1));
      final yesterdayKey =
          '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

      final data = ReelAnalyticsData.fromMap({
        'todayCount': 24,
        'yesterdayCount': 18,
        'totalCount': 142,
        'todayWatchSeconds': 720, // 12m
        'yesterdayWatchSeconds': 540, // 9m
        'totalWatchSeconds': 4260, // 1h 11m
        'sessionCount': 8,
        'sessionWatchSeconds': 240,
        'sessionActive': true,
        'isMonitoring': true,
        'hasAccessibilityPermission': true,
        'dailyCounts': {
          todayKey: 24,
          yesterdayKey: 18,
        },
        'dailyWatchSeconds': {
          todayKey: 720,
          yesterdayKey: 540,
        },
      });

      expect(data.todayCount, 24);
      expect(data.yesterdayCount, 18);
      expect(data.totalCount, 142);
      expect(data.todayWatchSeconds, 720);
      expect(data.yesterdayWatchSeconds, 540);
      expect(data.totalWatchSeconds, 4260);
      expect(data.averageSecondsPerReelToday, 30.0);
      expect(data.vsYesterdayCountDiff, 6);
      expect(data.brainCondition, BrainConditionLevel.fresh);
      expect(data.last7Days.length, 7);
      expect(data.last30Days.length, 30);
      expect(data.weeklyReelCount, 42);
      expect(data.weeklyWatchSeconds, 1260);
      expect(ReelAnalyticsData.formatDuration(720), '12m');
      expect(ReelAnalyticsData.formatDuration(4260), '1h 11m');
      expect(ReelAnalyticsData.formatDuration(45), '45s');
    });
  });

  group('50 Shades / Ana & Grey Theme & Brain Widget Tests', () {
    test('50 Shades trilogy themes have distinct high-contrast color schemes', () {
      for (final palette in [
        'fifty_shades_grey',
        'fifty_shades_darker',
        'fifty_shades_freed',
      ]) {
        expect(MovieEditionTheme.isMovieEdition(palette), isTrue);

        final darkTheme = AppTheme.getTheme(palette: palette, isDark: true);
        final lightTheme = AppTheme.getTheme(palette: palette, isDark: false);

        expect(
          darkTheme.extension<MovieEditionTheme>()?.glassSurfaces,
          isTrue,
        );
        expect(
          darkTheme.colorScheme.onSecondaryContainer,
          isNot(equals(darkTheme.colorScheme.secondaryContainer)),
        );
        expect(
          lightTheme.colorScheme.onSecondaryContainer,
          isNot(equals(lightTheme.colorScheme.secondaryContainer)),
        );
      }
    });

    testWidgets('BrainConditionVisualWidget renders across progressive 5..150 Reel checkpoints', (
      tester,
    ) async {
      for (final count in [5, 20, 35, 55, 75, 100, 150]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: BrainConditionVisualWidget(
                  reelCount: count,
                  size: 80,
                  isMovieEdition: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BrainConditionVisualWidget), findsOneWidget);
      }
    });
  });

  group('Obsidian OLED & Palette Contrast Regression Tests', () {
    double contrastRatio(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final bright = la > lb ? la : lb;
      final dark = la > lb ? lb : la;
      return (bright + 0.05) / (dark + 0.05);
    }

    test('Obsidian OLED and all palettes enforce readable foreground/container contrast in light and dark modes', () {
      const palettes = [
        'sage_coral',
        'obsidian_minimal',
        'candy_pop',
        'retro_synthwave',
        'sakura_blossom',
        'nordic_frost',
        'sunset_terracotta',
        'cyberpunk_neon',
        'aurora_mint',
        'midnight_orchid',
        'desert_bloom',
        'glacier_dream',
      ];

      for (final palette in palettes) {
        for (final isDark in [false, true]) {
          final theme = AppTheme.getTheme(palette: palette, isDark: isDark);
          final cs = theme.colorScheme;

          expect(
            contrastRatio(cs.onPrimary, cs.primary),
            greaterThanOrEqualTo(4.5),
            reason: '$palette isDark=$isDark failed onPrimary/primary contrast',
          );
          expect(
            contrastRatio(cs.onPrimaryContainer, cs.primaryContainer),
            greaterThanOrEqualTo(4.5),
            reason: '$palette isDark=$isDark failed onPrimaryContainer/primaryContainer contrast',
          );
          expect(
            contrastRatio(cs.onSecondaryContainer, cs.secondaryContainer),
            greaterThanOrEqualTo(4.5),
            reason: '$palette isDark=$isDark failed onSecondaryContainer/secondaryContainer contrast',
          );
          expect(
            contrastRatio(cs.onSurface, cs.surface),
            greaterThanOrEqualTo(4.5),
            reason: '$palette isDark=$isDark failed onSurface/surface contrast',
          );
        }
      }

      // Specific Obsidian OLED assertions
      final obsidianDark = AppTheme.getTheme(palette: 'obsidian_minimal', isDark: true);
      expect(obsidianDark.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(obsidianDark.colorScheme.onPrimary.computeLuminance(), lessThan(0.05));
      expect(obsidianDark.colorScheme.onSecondaryContainer.computeLuminance(), greaterThan(0.8));

      final obsidianLight = AppTheme.getTheme(palette: 'obsidian_minimal', isDark: false);
      expect(obsidianLight.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(obsidianLight.colorScheme.onSecondaryContainer.computeLuminance(), lessThan(0.05));
    });
  });

  group('Daily Reels Limit & Hard Blocking Tests', () {
    test('ReelAnalyticsData accurately tracks limitReached, remainingReels, and ON/OFF blocking state', () {
      final underLimit = ReelAnalyticsData.fromMap({
        'todayCount': 19,
        'limitEnabled': true,
        'dailyLimit': 20,
        'remainingReels': 1,
        'limitReached': false,
        'isBlockingActive': false,
      });
      expect(underLimit.limitEnabled, isTrue);
      expect(underLimit.dailyLimit, 20);
      expect(underLimit.remainingReels, 1);
      expect(underLimit.limitReached, isFalse);
      expect(underLimit.isBlockingActive, isFalse);

      final atLimitBlocked = underLimit.copyWith(todayCount: 20);
      expect(atLimitBlocked.remainingReels, 0);
      expect(atLimitBlocked.limitReached, isTrue);
      expect(atLimitBlocked.isBlockingActive, isTrue);

      final disabledWhileExhausted = atLimitBlocked.copyWith(limitEnabled: false);
      expect(disabledWhileExhausted.limitReached, isTrue);
      expect(disabledWhileExhausted.isBlockingActive, isFalse);

      final reEnabledAfterExhausted =
          disabledWhileExhausted.copyWith(limitEnabled: true);
      expect(reEnabledAfterExhausted.limitReached, isTrue);
      expect(reEnabledAfterExhausted.isBlockingActive, isTrue);
    });

    test('ScreenTimeRepository persists daily limit & blocking toggle across repository reloads', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo1 = ScreenTimeRepository(prefs: prefs);

      final saved = await repo1.setReelsLimitConfig(
        enabled: true,
        dailyLimit: 20,
      );
      expect(saved.limitEnabled, isTrue);
      expect(saved.dailyLimit, 20);

      // Re-create repository to simulate app restart using persisted SharedPreferences
      final reloadedPrefs = await SharedPreferences.getInstance();
      final repo2 = ScreenTimeRepository(prefs: reloadedPrefs);
      final loaded = await repo2.getReelAnalytics();
      expect(loaded.limitEnabled, isTrue);
      expect(loaded.dailyLimit, 20);
      expect(loaded.remainingReels, 20);

      final turnedOff = await repo2.setReelsLimitConfig(
        enabled: false,
        dailyLimit: 20,
      );
      expect(turnedOff.limitEnabled, isFalse);
      expect(turnedOff.dailyLimit, 20);
      expect(turnedOff.isBlockingActive, isFalse);
    });

    testWidgets(
      'ReelsAnalyticsScreen toggles limit blocking ON/OFF, switches presets, opens custom limit dialog, and reflects exhausted block state',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 2800);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues({
          'theme_palette': 'obsidian_minimal',
          'dark_mode_enabled': true,
        });
        final prefs = await SharedPreferences.getInstance();
        final fakeRepo = _FakeReelsRepository(
          prefs: prefs,
          current: const ReelAnalyticsData(
            todayCount: 20,
            totalCount: 20,
            hasAccessibilityPermission: true,
            isMonitoring: true,
            limitEnabled: false,
            dailyLimit: 30,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              screenTimeRepositoryProvider.overrideWithValue(fakeRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(
                palette: 'obsidian_minimal',
                isDark: true,
              ),
              home: const ReelsAnalyticsScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('DAILY REELS LIMIT'), findsOneWidget);
        expect(find.text('OFF'), findsOneWidget);
        expect(find.text('10'), findsAtLeastNWidgets(1));
        expect(find.text('20'), findsAtLeastNWidgets(1));

        // 1. Set preset limit to 20 while count is 20 -> limitReached becomes true
        final preset20 = find.byKey(const Key('reels_limit_preset_20'));
        await tester.ensureVisible(preset20);
        await tester.tap(preset20);
        await tester.pumpAndSettle();
        expect(fakeRepo.updates.last.limit, 20);
        final remainingText = tester.widget<Text>(
          find.byKey(const Key('reels_limit_remaining_value')),
        );
        expect(remainingText.data, '0');

        // 2. Turn blocking ON after limit is exhausted -> BLOCKED status immediately
        final switchFinder = find.byKey(
          const Key('reels_limit_blocking_switch'),
        );
        await tester.ensureVisible(switchFinder);
        await tester.pumpAndSettle();
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(fakeRepo.updates.last.enabled, isTrue);
        expect(find.text('BLOCKED'), findsOneWidget);

        // 3. Turn blocking OFF -> immediately returns to OFF
        await tester.ensureVisible(switchFinder);
        await tester.pumpAndSettle();
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(fakeRepo.updates.last.enabled, isFalse);
        expect(find.text('OFF'), findsOneWidget);

        // 4. Custom numeric limit dialog -> set to 45
        final customBtn = find.byKey(const Key('reels_limit_custom_button'));
        await tester.ensureVisible(customBtn);
        await tester.pumpAndSettle();
        await tester.tap(customBtn);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '45');
        await tester.tap(find.text('Save Limit'));
        await tester.pumpAndSettle();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(fakeRepo.updates.last.limit, 45);
        expect(find.text('Custom (45)'), findsOneWidget);

        // Unmount cleanly so ReelAnalyticsNotifier disposes its polling timer
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Custom Reel Consumption Goal Tests', () {
    test('ScreenTimeRepository persists custom reel goal independently from Daily Limit', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo1 = ScreenTimeRepository(prefs: prefs);

      final limitUpdated = await repo1.setReelsLimitConfig(enabled: true, dailyLimit: 35);
      expect(limitUpdated.dailyLimit, 35);
      expect(limitUpdated.customReelGoal, ReelAnalyticsData.defaultCustomReelGoal);

      final goalUpdated = await repo1.setCustomReelGoal(150);
      expect(goalUpdated.customReelGoal, 150);
      expect(goalUpdated.dailyLimit, 35);
      expect(goalUpdated.limitEnabled, isTrue);

      final reloadedPrefs = await SharedPreferences.getInstance();
      final repo2 = ScreenTimeRepository(prefs: reloadedPrefs);
      final reloaded = await repo2.getReelAnalytics();
      expect(reloaded.customReelGoal, 150);
      expect(reloaded.dailyLimit, 35);
      expect(reloaded.limitEnabled, isTrue);
    });

    testWidgets(
      'ReelsAnalyticsScreen renders Custom Reel Goal presets (30..200), manual input dialog, validation, and progress on 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          'theme_palette': 'obsidian_minimal',
          'dark_mode_enabled': true,
        });
        final prefs = await SharedPreferences.getInstance();
        final fakeRepo = _FakeReelsRepository(
          prefs: prefs,
          current: const ReelAnalyticsData(
            todayCount: 45,
            totalCount: 45,
            hasAccessibilityPermission: true,
            isMonitoring: true,
            limitEnabled: false,
            dailyLimit: 30,
            customReelGoal: 50,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              screenTimeRepositoryProvider.overrideWithValue(fakeRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(
                palette: 'obsidian_minimal',
                isDark: true,
              ),
              home: const ReelsAnalyticsScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('CUSTOM REEL GOAL'), findsOneWidget);
        for (final preset in [30, 50, 100, 150, 200]) {
          expect(
            find.byKey(Key('custom_reel_goal_preset_$preset')),
            findsOneWidget,
          );
        }

        final preset150 = find.byKey(const Key('custom_reel_goal_preset_150'));
        await tester.ensureVisible(preset150);
        await tester.tap(preset150);
        await tester.pumpAndSettle();
        expect(fakeRepo.customGoalUpdates.last, 150);
        expect(fakeRepo.updates, isEmpty);

        // Open manual custom input dialog and verify validation + save
        final customBtn = find.byKey(const Key('custom_reel_goal_custom_button'));
        await tester.ensureVisible(customBtn);
        await tester.tap(customBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('custom_reel_goal_input_field')),
          '0',
        );
        await tester.tap(find.text('Save Goal'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Enter a target'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('custom_reel_goal_input_field')),
          '125',
        );
        await tester.tap(find.text('Save Goal'));
        await tester.pumpAndSettle();
        expect(fakeRepo.customGoalUpdates.last, 125);
        expect(find.text('Custom (125)'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
