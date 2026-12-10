import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/utils/date_utils.dart';
import 'package:arete/features/screentime/data/app_daily_limits_provider.dart';
import 'package:arete/features/tasks/data/task_repository.dart';
import 'package:arete/features/tasks/domain/task_model.dart';
import 'package:arete/features/today/presentation/today_screen.dart';

class _FakeAppDailyLimitsGateway implements AppDailyLimitsGateway {
  _FakeAppDailyLimitsGateway({
    this.hasUsagePermission = true,
    this.isAccessibilityConnected = true,
    required List<Map<String, dynamic>> initialApps,
  }) : _apps = initialApps.map((m) => Map<String, dynamic>.from(m)).toList();

  final bool hasUsagePermission;
  final bool isAccessibilityConnected;
  final List<Map<String, dynamic>> _apps;

  int setCalls = 0;
  String? lastSetPkg;
  int? lastSetMinutes;
  int removeCalls = 0;
  String? lastRemovedPkg;

  Map<String, dynamic> _buildPayload() {
    var totalUsed = 0;
    var activeLimits = 0;
    var blocked = 0;
    final rows = <Map<String, dynamic>>[];

    for (final raw in _apps) {
      final usedSec = (raw['usedSeconds'] as num?)?.toInt() ?? 0;
      final limitMin = (raw['limitMinutes'] as num?)?.toInt() ?? 0;
      final reached = limitMin > 0 && usedSec >= limitMin * 60;
      totalUsed += usedSec;
      if (limitMin > 0) activeLimits++;
      if (reached) blocked++;
      rows.add({
        'packageName': raw['packageName'],
        'appName': raw['appName'],
        'usedSeconds': usedSec,
        'usedMinutes': (usedSec + 30) ~/ 60,
        'limitMinutes': limitMin,
        'isLimitReached': reached,
      });
    }

    return {
      'hasUsagePermission': hasUsagePermission,
      'isAccessibilityConnected': isAccessibilityConnected,
      'totalUsedSeconds': totalUsed,
      'totalPhoneScreenTimeSeconds': totalUsed,
      'yesterdayTotalScreenTimeSeconds': totalUsed + 1200, // 20m more yesterday
      'averageDailySeconds': totalUsed + 600,
      'deviceUnlockCount': 48,
      'appsUsedCount': rows.where((r) => (r['usedSeconds'] as int) > 0).length,
      'activeLimitsCount': activeLimits,
      'blockedCount': blocked,
      'apps': rows,
    };
  }

  @override
  Future<Map<String, dynamic>?> getAppUsageAndLimits() async =>
      _buildPayload();

  @override
  Future<Map<String, dynamic>?> setAppDailyLimit(
    String packageName,
    int limitMinutes,
  ) async {
    setCalls++;
    lastSetPkg = packageName;
    lastSetMinutes = limitMinutes;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        raw['limitMinutes'] = limitMinutes;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, dynamic>?> removeAppDailyLimit(String packageName) async {
    removeCalls++;
    lastRemovedPkg = packageName;
    for (final raw in _apps) {
      if (raw['packageName'] == packageName) {
        raw['limitMinutes'] = 0;
      }
    }
    return _buildPayload();
  }

  @override
  Future<Map<String, Uint8List>> loadAppIcons() async => const {};

  @override
  Future<bool> openAccessibilitySettings() async => true;

  @override
  Future<void> openUsageStatsSettings() async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('AppUsageLimitItem formatting & model tests', () {
    test('formats durations and limit progress accurately', () {
      expect(formatAppUsageDuration(0), '0m');
      expect(formatAppUsageDuration(45), '45s');
      expect(formatAppUsageDuration(15 * 60), '15m');
      expect(formatAppUsageDuration(90 * 60), '1h 30m');
      expect(formatAppUsageDuration(120 * 60), '2h');
      expect(formatLimitMinutes(0), 'No limit');
      expect(formatLimitMinutes(25), '25m');
      expect(formatLimitMinutes(90), '1h 30m');

      final item = AppUsageLimitItem.fromMap({
        'packageName': 'com.instagram.android',
        'appName': 'Instagram',
        'usedSeconds': 1500, // 25m
        'limitMinutes': 30,
      });
      expect(item.hasLimit, isTrue);
      expect(item.isLimitReached, isFalse);
      expect(item.remainingMinutes, 5);
      expect(item.usageRatio, closeTo(25 / 30, 0.001));

      final exceeded = item.copyWith(usedSeconds: 1800, isLimitReached: true);
      expect(exceeded.isLimitReached, isTrue);
      expect(exceeded.remainingMinutes, 0);
      expect(exceeded.usageRatio, 1.0);
    });
  });

  group('Today Carousel App Usage & Daily Limits Card Tests', () {
    late SharedPreferences prefs;
    late DatabaseService dbService;
    late _FakeAppDailyLimitsGateway fakeGateway;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);

      fakeGateway = _FakeAppDailyLimitsGateway(
        initialApps: [
          {
            'packageName': 'com.google.android.youtube',
            'appName': 'YouTube',
            'usedSeconds': 4500, // 1h 15m
            'limitMinutes': 0,
          },
          {
            'packageName': 'com.instagram.android',
            'appName': 'Instagram',
            'usedSeconds': 2520, // 42m
            'limitMinutes': 30, // already exceeded
          },
          {
            'packageName': 'com.spotify.music',
            'appName': 'Spotify',
            'usedSeconds': 1080, // 18m
            'limitMinutes': 0,
          },
          {
            'packageName': 'com.whatsapp',
            'appName': 'WhatsApp',
            'usedSeconds': 540, // 9m
            'limitMinutes': 0,
          },
          {
            'packageName': 'com.reddit.frontpage',
            'appName': 'Reddit',
            'usedSeconds': 300, // 5m
            'limitMinutes': 0,
          },
          {
            'packageName': 'com.example.chess',
            'appName': 'Chess',
            'usedSeconds': 0, // unused today, still can be limited!
            'limitMinutes': 0,
          },
        ],
      );
    });

    tearDown(() async {
      await dbService.close();
    });

    Future<void> pumpToday(
      WidgetTester tester, {
      Size surfaceSize = const Size(412, 892),
    }) async {
      tester.view.physicalSize = surfaceSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDailyLimitsGatewayProvider.overrideWithValue(fakeGateway),
            todayTasksProvider.overrideWithValue([
              Task(
                id: 't1',
                title: 'Deep Focus Session',
                dueDate: AppDateUtils.todayIso,
                isDailyTarget: true,
                createdAt: DateTime(2026, 11, 16, 8, 0),
                updatedAt: DateTime(2026, 11, 16, 8, 0),
              ),
            ]),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    testWidgets(
      'Screen Time card stays 244px with 3-tier hierarchy (Total Screen Time, 2x2 Quick Stats, top 1 Most Used App) and View All manages limits for any app',
      (WidgetTester tester) async {
        await pumpToday(tester);

        // Focus slide is 244px
        final pageViewFinder = find.byType(PageView);
        expect(tester.getSize(pageViewFinder).height, 244.0);

        // Switch carousel to Screen Time card
        expect(find.text('Screen Time'), findsOneWidget);
        await tester.ensureVisible(find.text('Screen Time'));
        await tester.tap(find.text('Screen Time'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        Scrollable.of(tester.element(find.byType(PageView))).position.jumpTo(0);
        await tester.pump();

        // Uniform 244px card height preserved on Screen Time slide
        expect(tester.getSize(pageViewFinder).height, 244.0);

        // A. Primary centerpiece: TOTAL SCREEN TIME + yesterday comparison
        expect(find.text('TOTAL SCREEN TIME'), findsOneWidget);
        expect(find.byKey(const ValueKey('stats_total_screen_time')), findsOneWidget);
        expect(find.text('2h 29m'), findsOneWidget);
        expect(find.text('20m less than yesterday'), findsOneWidget);

        // B. 2x2 Quick Statistics grid
        expect(find.text('Total Unlocks'), findsOneWidget);
        expect(find.text('48'), findsOneWidget);
        expect(find.text('Daily Average'), findsOneWidget);
        expect(find.text('2h 39m'), findsOneWidget);
        expect(find.text('Most Used App'), findsOneWidget);
        expect(find.text('Apps Used'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);

        // C. Bottom section: MOST USED APPS shows Top 1 app on compact 244px Home card + View All
        expect(find.text('MOST USED APPS'), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_view_all_apps_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.google.android.youtube')), findsOneWidget);
        expect(find.byKey(const ValueKey('screentime_top_app_com.instagram.android')), findsNothing);
        expect(find.byKey(const ValueKey('screentime_top_app_com.spotify.music')), findsNothing);
        expect(find.byKey(const ValueKey('screentime_top_app_com.whatsapp')), findsNothing);
        expect(find.byKey(const ValueKey('screentime_top_app_com.example.chess')), findsNothing);
        expect(find.text('1h 15m'), findsOneWidget);

        // Tap View All -> opens complete app-wise usage & limits bottom sheet
        await tester.tap(find.byKey(const ValueKey('screentime_view_all_apps_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final bottomSheetFinder = find.byType(BottomSheet);
        expect(bottomSheetFinder, findsOneWidget);
        expect(find.text('All Apps — Usage & Limits'), findsOneWidget);

        // Scroll sheet list to reach Chess (0m used) -> Set 20m limit -> Remove limit
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('app_limit_row_com.example.chess')),
          200,
          scrollable: find.descendant(
            of: bottomSheetFinder,
            matching: find.byType(Scrollable),
          ).first,
        );
        await tester.pump();
        expect(find.text('Chess'), findsOneWidget);
        expect(find.text('Used today: 0m'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('app_limit_row_com.example.chess')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Daily Time Limit'), findsOneWidget);
        await tester.tap(find.text('20m'));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('apply_app_limit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(fakeGateway.setCalls, 1);
        expect(fakeGateway.lastSetPkg, 'com.example.chess');
        expect(fakeGateway.lastSetMinutes, 20);
        expect(find.text('20m limit'), findsOneWidget);

        // Re-open Chess -> remove limit
        await tester.tap(find.byKey(const ValueKey('app_limit_row_com.example.chess')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.byKey(const ValueKey('remove_app_limit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(fakeGateway.removeCalls, 1);
        expect(fakeGateway.lastRemovedPkg, 'com.example.chess');

        // Search "Spot" -> apply 45m limit on Spotify
        await tester.enterText(
          find.byKey(const ValueKey('all_apps_search_field')),
          'Spot',
        );
        await tester.pump();

        expect(
          find.descendant(
            of: bottomSheetFinder,
            matching: find.text('Spotify'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bottomSheetFinder,
            matching: find.text('Reddit'),
          ),
          findsNothing,
        );

        await tester.tap(
          find.descendant(
            of: bottomSheetFinder,
            matching: find.byKey(
              const ValueKey('app_limit_row_com.spotify.music'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(
          find.byKey(const ValueKey('app_limit_minutes_input')),
          '45',
        );
        await tester.tap(find.byKey(const ValueKey('apply_app_limit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(fakeGateway.lastSetPkg, 'com.spotify.music');
        expect(fakeGateway.lastSetMinutes, 45);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets(
      'Renders without overflow on compact 360dp screen, showing Grant Stats & Accessibility warning when missing',
      (WidgetTester tester) async {
        fakeGateway = _FakeAppDailyLimitsGateway(
          hasUsagePermission: false,
          isAccessibilityConnected: false,
          initialApps: [
            {
              'packageName': 'com.instagram.android',
              'appName': 'Instagram',
              'usedSeconds': 600,
              'limitMinutes': 15,
            },
          ],
        );

        await pumpToday(tester, surfaceSize: const Size(360, 780));

        await tester.ensureVisible(find.text('Screen Time'));
        await tester.pump();
        await tester.tap(find.text('Screen Time'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();

        expect(
          find.byKey(const ValueKey('app_limits_grant_access_chip')),
          findsOneWidget,
        );
        expect(
          find.text('Enable Accessibility (1)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );
  });
}
