import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/widgets/arete_shimmer.dart';
import 'package:arete/features/screentime/data/app_daily_limits_provider.dart';
import 'package:arete/features/screentime/domain/digital_wellbeing_model.dart';
import 'package:arete/features/screentime/presentation/live_screen_time_dashboard_card.dart';
import 'package:arete/features/screentime/presentation/screen_time_stats_card.dart';

class _FakeReGainGateway implements ReGainControlGateway {
  _FakeReGainGateway({
    required List<Map<String, dynamic>> initialApps,
    this.loadDelayCompleter,
  }) : _apps = initialApps.map((m) => Map<String, dynamic>.from(m)).toList();

  final Completer<void>? loadDelayCompleter;

  bool hasUsagePermission = true;
  bool isAccessibilityConnected = true;
  bool hasOverlayPermission = true;
  bool isIgnoringBatteryOptimizations = true;
  int totalPhoneScreenTimeSeconds = 13140; // 3h 39m exact phone usage
  int yesterdayTotalScreenTimeSeconds = 11700; // 3h 15m yesterday
  int averageDailySeconds = 11700; // 3h 15m rolling 7-day daily average
  int deviceUnlockCount = 19;
  int totalLaunchesToday = 42;
  bool autoLimitsEnabled = true;
  bool askBeforeOpenDefault = true;
  String topPillMode = 'all';
  bool preLimitRemindersEnabled = true;
  int maxEmergencyUsesPerDay = 3;
  int emergencyDurationMinutes = 2;
  final List<Map<String, dynamic>> _apps;

  int setLimitCalls = 0;
  int removeLimitCalls = 0;
  int toggleLimitEnabledCalls = 0;
  int askBeforeOpenCalls = 0;
  int updateReGainCalls = 0;
  int autoLimitApplyCalls = 0;
  int lastAutoLimitOverwriteCount = 0;
  String? lastUpdatedPkg;
  int? lastLimitMinutes;
  bool? lastToggleEnabledValue;
  bool? lastAskBeforeOpenValue;

  Map<String, dynamic> _buildPayload() {
    var totalUsed = 0;
    var activeLimits = 0;
    var blocked = 0;
    final formatted = <Map<String, dynamic>>[];

    for (final raw in _apps) {
      final usedSec = (raw['usedSeconds'] as num?)?.toInt() ?? 0;
      final limitMin = (raw['limitMinutes'] as num?)?.toInt() ?? 0;
      final reached = limitMin > 0 && usedSec >= limitMin * 60;
      totalUsed += usedSec;
      if (limitMin > 0) activeLimits++;
      if (reached) blocked++;
      formatted.add({
        ...raw,
        'usedMinutes': usedSec ~/ 60,
        'isLimitReached': reached,
        'emergencyUsesRemaining':
            (maxEmergencyUsesPerDay - ((raw['emergencyUsesToday'] as num?)?.toInt() ?? 0))
                .clamp(0, maxEmergencyUsesPerDay),
      });
    }

    return {
      'hasUsagePermission': hasUsagePermission,
      'isAccessibilityConnected': isAccessibilityConnected,
      'hasOverlayPermission': hasOverlayPermission,
      'isIgnoringBatteryOptimizations': isIgnoringBatteryOptimizations,
      'totalUsedSeconds': totalUsed,
      'totalPhoneScreenTimeSeconds': totalPhoneScreenTimeSeconds,
      'yesterdayTotalScreenTimeSeconds': yesterdayTotalScreenTimeSeconds,
      'averageDailySeconds': averageDailySeconds,
      'deviceUnlockCount': deviceUnlockCount,
      'totalLaunchesToday': totalLaunchesToday,
      'appsUsedCount': formatted.where((a) => ((a['usedSeconds'] as num?)?.toInt() ?? 0) > 0).length,
      'notificationCount': 8,
      'currentPackage': 'com.whatsapp',
      'currentAppName': 'WhatsApp',
      'currentAppUsedSeconds': 13140,
      'activeLimitsCount': activeLimits,
      'blockedCount': blocked,
      'autoLimitsEnabled': autoLimitsEnabled,
      'askBeforeOpenDefault': askBeforeOpenDefault,
      'topPillMode': topPillMode,
      'preLimitRemindersEnabled': preLimitRemindersEnabled,
      'maxEmergencyUsesPerDay': maxEmergencyUsesPerDay,
      'emergencyDurationMinutes': emergencyDurationMinutes,
      'apps': formatted,
    };
  }

  @override
  Future<Map<String, dynamic>?> getAppUsageAndLimits() async {
    if (loadDelayCompleter != null && !loadDelayCompleter!.isCompleted) {
      await loadDelayCompleter!.future;
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> setAppDailyLimit(
    String packageName,
    int limitMinutes,
  ) async {
    setLimitCalls++;
    lastUpdatedPkg = packageName;
    lastLimitMinutes = limitMinutes;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        raw['limitMinutes'] = limitMinutes;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> removeAppDailyLimit(String packageName) async {
    removeLimitCalls++;
    lastUpdatedPkg = packageName;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        final cur = (raw['limitMinutes'] as num?)?.toInt() ?? 0;
        if (cur > 0) raw['savedLimitMinutes'] = cur;
        raw['limitMinutes'] = 0;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> toggleAppLimitEnabled(
    String packageName,
    bool enabled,
  ) async {
    toggleLimitEnabledCalls++;
    lastUpdatedPkg = packageName;
    lastToggleEnabledValue = enabled;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        final cur = (raw['limitMinutes'] as num?)?.toInt() ?? 0;
        final saved = (raw['savedLimitMinutes'] as num?)?.toInt() ?? 0;
        if (enabled) {
          final restored = cur > 0 ? cur : (saved > 0 ? saved : 45);
          raw['limitMinutes'] = restored;
          raw['savedLimitMinutes'] = restored;
        } else {
          if (cur > 0) {
            raw['savedLimitMinutes'] = cur;
          }
          raw['limitMinutes'] = 0;
        }
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> setAppAskBeforeOpen(
    String packageName,
    bool? askBeforeOpen,
  ) async {
    askBeforeOpenCalls++;
    lastUpdatedPkg = packageName;
    lastAskBeforeOpenValue = askBeforeOpen;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        raw['askBeforeOpen'] = askBeforeOpen ?? askBeforeOpenDefault;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> updateReGainConfig({
    bool? autoLimitsEnabled,
    bool? askBeforeOpenDefault,
    String? askBeforeOpenScope,
    String? topPillMode,
    bool? preLimitRemindersEnabled,
    int? maxEmergencyUsesPerDay,
    int? emergencyDurationMinutes,
  }) async {
    updateReGainCalls++;
    if (autoLimitsEnabled != null) this.autoLimitsEnabled = autoLimitsEnabled;
    if (askBeforeOpenDefault != null) {
      this.askBeforeOpenDefault = askBeforeOpenDefault;
    }
    if (topPillMode != null) this.topPillMode = topPillMode;
    if (preLimitRemindersEnabled != null) {
      this.preLimitRemindersEnabled = preLimitRemindersEnabled;
    }
    if (maxEmergencyUsesPerDay != null) {
      this.maxEmergencyUsesPerDay = maxEmergencyUsesPerDay;
    }
    if (emergencyDurationMinutes != null) {
      this.emergencyDurationMinutes = emergencyDurationMinutes;
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> applySmartAutoLimits({
    bool overwrite = false,
  }) async {
    autoLimitApplyCalls++;
    if (overwrite) lastAutoLimitOverwriteCount++;
    for (final raw in _apps) {
      final current = (raw['limitMinutes'] as num?)?.toInt() ?? 0;
      if (overwrite || current == 0) {
        raw['limitMinutes'] = 45;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, Uint8List>> loadAppIcons() async => const {};

  @override
  Future<void> openUsageStatsSettings() async {}

  @override
  Future<bool> openAccessibilitySettings() async => true;

  @override
  Future<void> requestOverlayPermission() async {}

  @override
  Future<void> requestIgnoreBatteryOptimizations() async {}

  @override
  Future<void> openOemBackgroundSettings() async {}
}

void main() {
  group('ReGain Screen Time & Auto-Limits Unit Tests', () {
    test('AppDailyLimitsNotifier adjustLimit, setAppAskBeforeOpen, updateReGainConfig and applySmartAutoLimits update state via gateway', () async {
      final fake = _FakeReGainGateway(
        initialApps: [
          {
            'packageName': 'com.whatsapp',
            'appName': 'WhatsApp',
            'usedSeconds': 13140, // 3h 39m
            'limitMinutes': 240,
            'askBeforeOpen': true,
            'emergencyUsesToday': 1,
          },
          {
            'packageName': 'com.game.puzzle',
            'appName': 'Puzzle Game',
            'usedSeconds': 3600, // 1h
            'limitMinutes': 60,
            'askBeforeOpen': true,
            'emergencyUsesToday': 0,
          },
          {
            'packageName': 'com.reddit.frontpage',
            'appName': 'Reddit',
            'usedSeconds': 600,
            'limitMinutes': 0,
            'askBeforeOpen': true,
            'emergencyUsesToday': 0,
          },
        ],
      );

      final container = ProviderContainer(
        overrides: [appDailyLimitsGatewayProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      await container.read(appDailyLimitsProvider.notifier).refresh();
      var state = container.read(appDailyLimitsProvider);

      expect(state.formattedTotalTime, '3h 39m');
      expect(state.deviceUnlockCount, 19);
      expect(state.activeLimitsCount, 2);
      expect(state.blockedCount, 1);

      // Adjust limit down by 5m on Puzzle Game (60 -> 55)
      await container
          .read(appDailyLimitsProvider.notifier)
          .adjustLimit('com.game.puzzle', -5);
      state = container.read(appDailyLimitsProvider);
      expect(fake.lastUpdatedPkg, 'com.game.puzzle');
      expect(fake.lastLimitMinutes, 55);
      expect(
        state.apps.firstWhere((a) => a.packageName == 'com.game.puzzle').limitMinutes,
        55,
      );

      // Toggle askBeforeOpen off for WhatsApp
      await container
          .read(appDailyLimitsProvider.notifier)
          .setAppAskBeforeOpen('com.whatsapp', false);
      state = container.read(appDailyLimitsProvider);
      expect(fake.askBeforeOpenCalls, 1);
      expect(fake.lastAskBeforeOpenValue, isFalse);
      expect(
        state.apps.firstWhere((a) => a.packageName == 'com.whatsapp').askBeforeOpen,
        isFalse,
      );

      // Update ReGain config
      await container.read(appDailyLimitsProvider.notifier).updateReGainConfig(
            topPillMode: 'limited',
            maxEmergencyUsesPerDay: 2,
            emergencyDurationMinutes: 3,
          );
      state = container.read(appDailyLimitsProvider);
      expect(state.topPillMode, 'limited');
      expect(state.maxEmergencyUsesPerDay, 2);
      expect(state.emergencyDurationMinutes, 3);

      // Apply smart auto limits to unset apps (Reddit 0 -> 45, others preserved)
      await container
          .read(appDailyLimitsProvider.notifier)
          .applySmartAutoLimits(overwrite: false);
      state = container.read(appDailyLimitsProvider);
      expect(fake.autoLimitApplyCalls, 1);
      expect(
        state.apps.firstWhere((a) => a.packageName == 'com.reddit.frontpage').limitMinutes,
        45,
      );
      expect(
        state.apps.firstWhere((a) => a.packageName == 'com.game.puzzle').limitMinutes,
        55,
      );
    });

    test('AppDailyLimitsNotifier toggleLimitEnabled pauses with savedLimitMinutes and restores on re-enable', () async {
      final fake = _FakeReGainGateway(
        initialApps: [
          {
            'packageName': 'com.whatsapp',
            'appName': 'WhatsApp',
            'usedSeconds': 1800,
            'limitMinutes': 90,
            'savedLimitMinutes': 0,
            'askBeforeOpen': true,
            'emergencyUsesToday': 0,
          },
          {
            'packageName': 'com.reddit.frontpage',
            'appName': 'Reddit',
            'usedSeconds': 300,
            'limitMinutes': 0,
            'savedLimitMinutes': 0,
            'askBeforeOpen': true,
            'emergencyUsesToday': 0,
          },
        ],
      );

      final container = ProviderContainer(
        overrides: [appDailyLimitsGatewayProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      await container.read(appDailyLimitsProvider.notifier).refresh();

      // Turn WhatsApp guard OFF -> limitMinutes becomes 0, savedLimitMinutes preserves 90
      await container
          .read(appDailyLimitsProvider.notifier)
          .toggleLimitEnabled('com.whatsapp', false);
      var state = container.read(appDailyLimitsProvider);
      var whatsapp =
          state.apps.firstWhere((a) => a.packageName == 'com.whatsapp');
      expect(fake.toggleLimitEnabledCalls, 1);
      expect(fake.lastToggleEnabledValue, isFalse);
      expect(whatsapp.limitMinutes, 0);
      expect(whatsapp.hasLimit, isFalse);
      expect(whatsapp.savedLimitMinutes, 90);

      // Turn WhatsApp guard back ON -> restores saved 90m
      await container
          .read(appDailyLimitsProvider.notifier)
          .toggleLimitEnabled('com.whatsapp', true);
      state = container.read(appDailyLimitsProvider);
      whatsapp = state.apps.firstWhere((a) => a.packageName == 'com.whatsapp');
      expect(fake.toggleLimitEnabledCalls, 2);
      expect(fake.lastToggleEnabledValue, isTrue);
      expect(whatsapp.limitMinutes, 90);
      expect(whatsapp.hasLimit, isTrue);

      // Turn an unconfigured app ON -> picks default smart limit (45m in fake)
      await container
          .read(appDailyLimitsProvider.notifier)
          .toggleLimitEnabled('com.reddit.frontpage', true);
      state = container.read(appDailyLimitsProvider);
      final reddit =
          state.apps.firstWhere((a) => a.packageName == 'com.reddit.frontpage');
      expect(reddit.limitMinutes, 45);
      expect(reddit.hasLimit, isTrue);
    });
  });

  group('LiveScreenTimeDashboardCard & ReGain Sheets Widget Tests', () {
    late _FakeReGainGateway fake;

    setUp(() {
      fake = _FakeReGainGateway(
        initialApps: [
          {
            'packageName': 'com.whatsapp',
            'appName': 'WhatsApp',
            'usedSeconds': 13140, // 3h 39m
            'limitMinutes': 240,
            'askBeforeOpen': true,
            'emergencyUsesToday': 0,
          },
          {
            'packageName': 'com.game.blocked',
            'appName': 'Space Game',
            'usedSeconds': 3600, // 1h
            'limitMinutes': 60, // reached/blocked
            'askBeforeOpen': true,
            'emergencyUsesToday': 1,
          },
        ],
      );
    });

    Future<void> pumpCard(
      WidgetTester tester, {
      Size size = const Size(412, 892),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDailyLimitsGatewayProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: LiveScreenTimeDashboardCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('renders live phone usage window, steppers adjust limits, and compact 360dp width has zero overflow', (tester) async {
      await pumpCard(tester, size: const Size(360, 780));
      expect(tester.takeException(), isNull);

      expect(find.text('LIVE SCREEN TIME'), findsOneWidget);
      expect(find.text('3h 39m'), findsOneWidget);
      expect(find.text('19 unlocks'), findsOneWidget);
      expect(find.text('2 limits • 1 blocked'), findsOneWidget);
      expect(find.text('1. WhatsApp'), findsOneWidget);
      expect(find.text('2. Space Game'), findsOneWidget);

      // Tap '+' stepper on WhatsApp (240 -> 245)
      final plusButtons = find.byTooltip('Increase limit by 5m');
      expect(plusButtons, findsNWidgets(2));
      await tester.tap(plusButtons.first);
      await tester.pump();

      expect(fake.setLimitCalls, 1);
      expect(fake.lastUpdatedPkg, 'com.whatsapp');
      expect(fake.lastLimitMinutes, 245);
      expect(tester.takeException(), isNull);
    });

    testWidgets('opens ReGain Settings Sheet and updates settings & auto-limits', (tester) async {
      await pumpCard(tester);

      await tester.tap(find.byKey(const ValueKey('home_regain_settings_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('ReGain Live Guard & App Limits'), findsOneWidget);
      expect(find.text('Limit Unset Apps'), findsOneWidget);
      expect(find.text('Universal Android Reliability Checklist'), findsOneWidget);

      await tester.tap(find.text('Limited Apps Only'));
      await tester.pump();
      expect(fake.updateReGainCalls, 1);
      expect(fake.topPillMode, 'limited');

      await tester.ensureVisible(find.text('Limit Unset Apps'));
      await tester.pump();
      await tester.tap(find.text('Limit Unset Apps'));
      await tester.pump();
      expect(fake.autoLimitApplyCalls, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('opens limit editor sheet with +/- steppers, 3h preset & Ask Before Open toggle, plus All Apps Blocked filter', (tester) async {
      await pumpCard(tester);

      // Tap Space Game row -> opens _SetAppDailyLimitSheet
      await tester.tap(find.text('2. Space Game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Daily Time Limit'), findsOneWidget);
      expect(find.text('-15m'), findsOneWidget);
      expect(find.text('+15m'), findsOneWidget);
      expect(find.text('3h'), findsOneWidget);

      await tester.ensureVisible(find.text('Ask "How long to use?" on open'));
      await tester.pump();
      await tester.tap(find.text('Ask "How long to use?" on open'));
      await tester.pump();
      expect(fake.askBeforeOpenCalls, 1);
      expect(fake.lastAskBeforeOpenValue, isFalse);

      await tester.ensureVisible(find.text('+15m'));
      await tester.pump();
      await tester.tap(find.text('+15m'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('apply_app_limit_button')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('apply_app_limit_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(fake.lastUpdatedPkg, 'com.game.blocked');
      expect(fake.lastLimitMinutes, 75); // 60 + 15

      // Open All Apps sheet and verify Blocked filter exists
      await tester.tap(find.byKey(const ValueKey('home_manage_all_limits_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('All Apps — Usage & Limits'), findsOneWidget);
      expect(find.text('Blocked (0)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('per-app ON/OFF guard switches work in limit sheet and All Apps sheet with zero overflow on 360dp and 412dp', (tester) async {
      for (final width in [360.0, 412.0]) {
        await pumpCard(tester, size: Size(width, 780));
        expect(tester.takeException(), isNull);

        // Toggle Space Game guard OFF then ON from _SetAppDailyLimitSheet
        await tester.tap(find.text('2. Space Game'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final sheetSwitch =
            find.byKey(const ValueKey('toggle_app_limit_active_switch'));
        expect(sheetSwitch, findsOneWidget);
        await tester.tap(sheetSwitch);
        await tester.pump();
        expect(fake.lastUpdatedPkg, 'com.game.blocked');
        expect(fake.lastToggleEnabledValue, isFalse);

        // Close sheet cleanly via top barrier / pop
        Navigator.of(tester.element(sheetSwitch)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Open All Apps sheet and toggle Space Game back ON inline
        await tester.tap(find.byKey(const ValueKey('home_manage_all_limits_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final rowToggle =
            find.byKey(const ValueKey('app_limit_toggle_com.game.blocked'));
        expect(rowToggle, findsOneWidget);
        await tester.tap(rowToggle);
        await tester.pump();
        expect(fake.lastUpdatedPkg, 'com.game.blocked');
        expect(fake.lastToggleEnabledValue, isTrue);
        expect(tester.takeException(), isNull);

        Navigator.of(tester.element(rowToggle)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }
    });

    testWidgets(
      'fresh open renders calm frosted shimmer and Syncing state (never raw Setup) and hydrates instantly from SharedPreferences cache',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        // 1. Simulate fresh cold start before native scan finishes
        final gateCompleter = Completer<void>();
        final delayedGateway = _FakeReGainGateway(
          loadDelayCompleter: gateCompleter,
          initialApps: [
            {
              'packageName': 'com.whatsapp',
              'appName': 'WhatsApp',
              'usedSeconds': 1800,
              'limitMinutes': 60,
            },
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDailyLimitsGatewayProvider.overrideWithValue(delayedGateway),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sakura_blossom', isDark: false),
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: LiveScreenTimeDashboardCard(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Syncing…'), findsOneWidget);
        expect(find.byType(AreteGlassShimmerList), findsOneWidget);
        expect(find.text('Setup'), findsNothing);
        expect(find.text('Complete Setup for Live Tracking & Auto-Blocking'), findsNothing);

        // Complete initial native scan
        gateCompleter.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('3h 39m'), findsOneWidget);
        expect(find.byType(AreteGlassShimmerList), findsNothing);
        expect(tester.takeException(), isNull);

        // 2. Subsequent cold-start notifier hydrates immediately from cache (0ms)
        final cachedNotifier = AppDailyLimitsNotifier(
          _FakeReGainGateway(
            loadDelayCompleter: Completer<void>(),
            initialApps: const [],
          ),
          prefs: prefs,
        );
        expect(cachedNotifier.state.isLoading, isFalse);
        expect(cachedNotifier.state.apps.length, 1);
        expect(cachedNotifier.state.formattedTotalTime, '3h 39m');
        expect(cachedNotifier.state.formattedAverageDailyTime, '3h 15m');
        expect(cachedNotifier.state.computedTotalLaunches, 42);
        cachedNotifier.dispose();
      },
    );

    testWidgets(
      'ScreenTimeStatsCard highlights Total Screen Time centerpiece, yesterday comparison, 2x2 Quick Statistics, and top 3 Most Used Apps across Home & Digital Wellbeing modes',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fake = _FakeReGainGateway(
          initialApps: [
            {
              'packageName': 'com.whatsapp',
              'appName': 'WhatsApp',
              'usedSeconds': 5460, // 1h 31m
              'limitMinutes': 0,
              'askBeforeOpen': false,
              'emergencyUsesToday': 0,
            },
            {
              'packageName': 'com.instagram.android',
              'appName': 'Instagram',
              'usedSeconds': 1860, // 31m
              'limitMinutes': 45,
              'askBeforeOpen': true,
              'emergencyUsesToday': 0,
            },
            {
              'packageName': 'com.google.android.youtube',
              'appName': 'YouTube',
              'usedSeconds': 1200, // 20m
              'limitMinutes': 60,
              'askBeforeOpen': true,
              'emergencyUsesToday': 0,
            },
            {
              'packageName': 'com.spotify.music',
              'appName': 'Spotify',
              'usedSeconds': 600, // 10m (#4 - must not appear initially)
              'limitMinutes': 0,
              'askBeforeOpen': false,
              'emergencyUsesToday': 0,
            },
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDailyLimitsGatewayProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 328,
                    height: 244,
                    child: ScreenTimeStatsCard(compactCarousel: true),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('stats_total_screen_time')), findsOneWidget);
        expect(find.byKey(const ValueKey('stats_total_unlocks')), findsOneWidget);
        expect(find.byKey(const ValueKey('stats_daily_average')), findsOneWidget);
        expect(find.byKey(const ValueKey('stats_most_used_app')), findsOneWidget);
        expect(find.byKey(const ValueKey('stats_apps_used')), findsOneWidget);

        // Hierarchy 1: Total Screen Time centerpiece + comparison with yesterday
        expect(find.text('TOTAL SCREEN TIME'), findsOneWidget);
        expect(find.text('3h 39m'), findsOneWidget);
        expect(find.text('24m more than yesterday'), findsOneWidget);

        // Hierarchy 2: 2x2 Quick Statistics grid
        expect(find.text('Total Unlocks'), findsOneWidget);
        expect(find.text('19'), findsOneWidget);
        expect(find.text('Daily Average'), findsOneWidget);
        expect(find.text('3h 15m'), findsOneWidget);
        expect(find.text('Most Used App'), findsOneWidget);
        expect(find.text('WhatsApp'), findsNWidgets(2)); // Grid + Top #1 row
        expect(find.text('Apps Used'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);

        // Hierarchy 3: Top 1 app on uniform 244px Home card + View All
        expect(find.text('MOST USED APPS'), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_view_all_apps_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.whatsapp')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.instagram.android')), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        // Expanded standalone card renders top 3 apps
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDailyLimitsGatewayProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sakura_blossom', isDark: false),
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: ScreenTimeStatsCard(compactCarousel: false),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('screentime_top_app_com.whatsapp')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.instagram.android')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.google.android.youtube')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.spotify.music')), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsNWidgets(3));

        // Tap View All opens All Apps Usage sheet showing Spotify
        await tester.tap(find.byKey(const ValueKey('screentime_view_all_apps_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('All Apps — Usage & Limits'), findsOneWidget);
        expect(find.text('Spotify'), findsOneWidget);
        Navigator.of(tester.element(find.text('All Apps — Usage & Limits'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Verify expanded Digital Wellbeing mode on Fifty Shades Darker dark mode
        const wbStats = DigitalWellbeingStats(
          totalScreenTimeMinutes: 219,
          yesterdayScreenTimeMinutes: 240,
          averageDailyMinutes: 195,
          totalLaunchesToday: 42,
          appsUsedCount: 4,
          productiveMinutes: 79,
          distractionMinutes: 85,
          neutralMinutes: 55,
          deviceUnlockCount: 19,
          notificationCount: 8,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDailyLimitsGatewayProvider.overrideWithValue(fake),
            ],
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'fifty_shades_darker', isDark: true),
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: ScreenTimeStatsCard(
                    compactCarousel: false,
                    wellbeingStats: wbStats,
                    showMostUsedApps: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(find.text('MOST USED APPS'), findsNothing);
        expect(find.textContaining('Productive'), findsOneWidget);
        expect(find.textContaining('Distraction'), findsOneWidget);
        expect(find.textContaining('Neutral'), findsOneWidget);
      },
    );
  });
}
