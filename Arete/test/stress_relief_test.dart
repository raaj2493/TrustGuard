import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/utils/date_utils.dart';
import 'package:arete/features/navigation/presentation/more_screen.dart';
import 'package:arete/features/stress_relief/data/stress_relief_provider.dart';
import 'package:arete/features/stress_relief/presentation/stress_relief_screen.dart';

void main() {
  group('StressReliefNotifier Tracker, Vault & Relief Unit Tests', () {
    test('persists dual stress/overthinking logs, trigger analytics, worry vault, reframes & daily rollover', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final notifier = StressReliefNotifier(prefs);
      expect(notifier.state.currentStressLevel, 5);
      expect(notifier.state.currentOverthinkingLevel, 5);

      await notifier.setStressLevel(8);
      await notifier.setOverthinkingLevel(9);
      expect(notifier.state.moodLabel, 'Overwhelmed — Reset Gently');

      await notifier.recordThoughtShredded(triggerTag: 'Future Fear');
      expect(notifier.state.totalThoughtsReleased, 1);
      expect(notifier.state.logs.length, 1);

      await notifier.completeReliefSession(
        techniqueTitle: 'Physiological Sigh',
        calmMinutes: 3,
        afterStressLevel: 4,
        afterOverthinkingLevel: 5,
        triggers: const ['Work / Studies', 'Future Fear'],
        note: 'Exhale cycles really slowed racing pulse.',
      );
      expect(notifier.state.currentStressLevel, 4);
      expect(notifier.state.lastStressDrop, 4);
      expect(notifier.state.todayCalmMinutes, 4);
      expect(notifier.state.logs.length, 2);
      expect(notifier.state.topTrigger, 'Future Fear');
      expect(notifier.state.bestReliefTechnique, 'Physiological Sigh');
      expect(notifier.state.chart14Days.length, 1);
      expect(notifier.state.buildShareableSummary(), contains('Physiological Sigh'));

      // Worry Vault park + release
      await notifier.parkInWorryVault(
        thoughtText: 'Waiting for reply tomorrow',
        triggerTag: 'Work / Studies',
        inControl: false,
      );
      expect(notifier.state.worryVault.length, 1);

      await notifier.saveReframe(
        worrySummary: 'Too much workload',
        compassionateReframe: 'One small calm step is enough right now.',
        horizonLabel: '1 Year',
        inControl: true,
      );
      expect(notifier.state.reframes.length, 1);
      final savedReframeId = notifier.state.reframes.first.id;
      final savedVaultId = notifier.state.worryVault.first.id;

      // Verify full persistence across reload on the same date
      final reloaded = StressReliefNotifier(prefs);
      expect(reloaded.state.todayCalmMinutes, 5);
      expect(reloaded.state.logs.length, 2);
      expect(reloaded.state.worryVault.length, 1);
      expect(reloaded.state.reframes.length, 1);

      await reloaded.releaseVaultItem(savedVaultId);
      expect(reloaded.state.worryVault, isEmpty);
      expect(reloaded.state.totalThoughtsReleased, 2);

      await reloaded.deleteReframe(savedReframeId);
      expect(reloaded.state.reframes, isEmpty);

      // Date rollover resets daily counters while keeping historical logs & totals
      await prefs.setString('stress_relief_date_key', '2020-01-01');
      final rolledOver = StressReliefNotifier(prefs);
      expect(rolledOver.state.todayCalmMinutes, 0);
      expect(rolledOver.state.todaySessions, 0);
      expect(rolledOver.state.logs.length, 2);
      expect(rolledOver.state.totalThoughtsReleased, 2);
      expect(prefs.getString('stress_relief_date_key'), AppDateUtils.todayIso);
    });
  });

  group('StressReliefScreen & MoreScreen Widget Tests', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    Future<void> pumpStressScreen(
      WidgetTester tester, {
      ThemeData? theme,
      Size size = const Size(360, 780),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: theme ?? AppTheme.getTheme(palette: 'sage_coral', isDark: false),
            home: const StressReliefScreen(),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('renders lotus breathing + custom music across light, sakura & Fifty Shades glass themes without overflow on 360dp', (tester) async {
      for (final theme in [
        AppTheme.getTheme(palette: 'sage_coral', isDark: false),
        AppTheme.getTheme(palette: 'sakura_blossom', isDark: false),
        AppTheme.getTheme(palette: 'fifty_shades_darker', isDark: true),
      ]) {
        await pumpStressScreen(tester, theme: theme, size: const Size(360, 780));
        expect(find.text('Stress & Overthinking Control'), findsOneWidget);
        expect(find.text('Physiological Sigh'), findsOneWidget);
        expect(find.byKey(const ValueKey('add_custom_calm_music_btn')), findsOneWidget);
        expect(find.text('🌊 Ocean Waves'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('thought dissolver, 24h worry vault & CBT reframe save and update UI', (tester) async {
      await pumpStressScreen(tester, size: const Size(412, 892));

      await tester.tap(find.byKey(const ValueKey('stress_mode_1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Overthinking Dissolver & Vault'), findsOneWidget);

      // Dissolve looping thought with particle animation
      await tester.enterText(
        find.byKey(const ValueKey('worry_shredder_input')),
        'Overthinking about tomorrow meeting',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('shred_thought_button')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('shred_thought_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      await tester.pump();

      expect(find.textContaining('Thought dissolved & logged'), findsOneWidget);

      // Park another thought inside 24h Worry Vault
      await tester.enterText(
        find.byKey(const ValueKey('worry_shredder_input')),
        'Pending email reply',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('park_worry_vault_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('park_worry_vault_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).removeCurrentSnackBar();
      await tester.pump();
      expect(find.text('24h Worry Vault (1 parked)'), findsOneWidget);

      // Save CBT Perspective
      await tester.ensureVisible(find.byKey(const ValueKey('cbt_reframe_input')));
      await tester.enterText(
        find.byKey(const ValueKey('cbt_reframe_input')),
        'One calm step is enough today.',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('save_cbt_reframe_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save_cbt_reframe_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Saved Calm Perspectives'), findsOneWidget);
      expect(find.text('One calm step is enough today.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Body bilateral/grounding, Touch Sanctuary & Track history logger all work seamlessly', (tester) async {
      await pumpStressScreen(tester, size: const Size(412, 892));

      // Body tab (index 2): Bilateral Butterfly + 5-4-3-2-1 Grounding
      await tester.ensureVisible(find.byKey(const ValueKey('stress_mode_2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('stress_mode_2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Bilateral Butterfly Calm Tapping'), findsOneWidget);
      expect(find.text('Step 5: 5 thing(s) you See'), findsOneWidget);

      for (final stageCounts in [5, 4, 3, 2, 1]) {
        await tester.ensureVisible(find.byKey(const ValueKey('ground_orb_0')));
        await tester.pump();
        for (var i = 0; i < stageCounts; i++) {
          await tester.tap(find.byKey(ValueKey('ground_orb_$i')));
          await tester.pump();
        }
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('How does your mind feel now?'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('save_calm_checkout_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save_calm_checkout_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold))).removeCurrentSnackBar();
      await tester.pump();

      // Switch to Track tab (index 4) and verify logged session + manual check-in + chart
      await tester.ensureVisible(find.byKey(const ValueKey('stress_mode_4')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('stress_mode_4')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Stress & Overthinking Tracker'), findsOneWidget);
      expect(find.text('14-Day Stress vs Overthinking Curve'), findsOneWidget);
      expect(find.text('Saved Check-Ins & History (1)'), findsOneWidget);

      // Log another manual check-in with note
      await tester.ensureVisible(find.byKey(const ValueKey('tracker_add_log_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('tracker_add_log_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.ensureVisible(find.byKey(const ValueKey('sheet_stress_note_input')));
      await tester.enterText(
        find.byKey(const ValueKey('sheet_stress_note_input')),
        'Felt lighter after breathing',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('save_calm_checkout_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('save_calm_checkout_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Saved Check-Ins & History (2)'), findsOneWidget);
      expect(find.text('Felt lighter after breathing'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MoreScreen shows Stress & Overthinking Control entry card and quick button', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.getTheme(palette: 'fifty_shades_grey', isDark: true),
            home: const MoreScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(
        find.byKey(const ValueKey('more_quick_stress_relief_btn')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Stress & Overthinking Control'),
        220,
      );
      expect(find.text('Stress & Overthinking Control'), findsOneWidget);
      expect(find.text('RELIEF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
