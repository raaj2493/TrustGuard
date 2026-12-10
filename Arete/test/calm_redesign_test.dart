import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/theme/movie_edition_theme.dart';
import 'package:arete/core/utils/date_utils.dart';
import 'package:arete/features/focus/data/blocked_apps_repository.dart';
import 'package:arete/features/focus/data/focus_shield_service.dart';
import 'package:arete/features/focus/data/pip_service.dart';
import 'package:arete/features/focus/domain/blocked_app_model.dart';
import 'package:arete/features/focus/presentation/focus_shield_controller.dart';
import 'package:arete/features/focus/presentation/focus_timer_controller.dart';
import 'package:arete/features/focus/presentation/widgets/standby_zen_clock.dart';
import 'package:arete/features/focus/presentation/zen_focus_overlay.dart';
import 'package:arete/features/goals/data/goal_effort_repository.dart';
import 'package:arete/features/goals/data/goal_repository.dart';
import 'package:arete/features/goals/domain/goal_model.dart';
import 'package:arete/features/habits/presentation/habits_screen.dart';
import 'package:arete/features/learn/presentation/learn_screen.dart';
import 'package:arete/features/navigation/presentation/more_screen.dart';
import 'package:arete/features/notifications/data/notification_providers.dart';
import 'package:arete/features/notifications/data/notification_service.dart';
import 'package:arete/features/screentime/presentation/screen_time_stats_card.dart';
import 'package:arete/features/settings/presentation/theme_studio_sheet.dart';
import 'package:arete/features/tasks/data/task_repository.dart';
import 'package:arete/features/tasks/domain/task_model.dart';
import 'package:arete/features/tasks/presentation/tasks_screen.dart';
import 'package:arete/features/today/presentation/today_screen.dart';
import 'package:arete/features/today/presentation/widgets/consistency_matrix_card.dart';

class _UltraZenShieldFake extends FocusShieldService {
  bool running = false;
  bool ultra = false;

  @override
  bool get isAndroid => true;

  @override
  Future<bool> isAccessibilityServiceEnabled() async => true;

  @override
  Future<List<BlockedApp>> getInstalledApps() async => const [];

  @override
  Future<Map<String, dynamic>> getShieldStatus() async => {
    'isActive': running,
    'isServiceEnabled': true,
    'isServiceConnected': true,
    'hasOverlayPermission': true,
  };

  @override
  Future<Map<String, dynamic>> startNativeFocusSession({
    required List<String> blockedPackages,
    required int endTimeMs,
    required bool strictMode,
    required bool ultraFocusMode,
    required int totalSeconds,
    required String sessionType,
    String? sessionLabel,
    String? sessionId,
    int? startedAtMs,
  }) async {
    running = true;
    ultra = ultraFocusMode;
    return {'started': true, 'snapshot': await getFocusSessionSnapshot()};
  }

  @override
  Future<Map<String, dynamic>> pauseNativeFocusSession({
    int? remainingSeconds,
  }) async {
    running = false;
    ultra = false;
    return await getFocusSessionSnapshot();
  }

  @override
  Future<Map<String, dynamic>> resetNativeFocusSession({
    bool clearPendingCompletion = true,
  }) async {
    running = false;
    ultra = false;
    return await getFocusSessionSnapshot();
  }

  @override
  Future<void> stopUltraFocusMode() async {
    ultra = false;
  }

  @override
  Future<Map<String, dynamic>> getFocusSessionSnapshot() async => {
    'sessionState': running ? 'running' : 'idle',
    'isActive': running,
    'isUltraFocusLockActive': running && ultra,
    'ultraFocusMode': ultra,
    'remainingSeconds': 1500,
    'totalSeconds': 1500,
    'endTimeMs': DateTime.now().millisecondsSinceEpoch + 1500000,
    'interruptionCount': 0,
    'completionPending': false,
    'isServiceConnected': true,
  };
}

class _FakeBlockedAppsRepo extends BlockedAppsRepository {
  @override
  Future<List<String>> getBlockedPackageNames() async => const [
    'com.instagram.android',
  ];
}

class _FakePipService extends PipService {
  @override
  bool get isAndroid => false;
}

class _FakeNotifService extends NotificationService {
  @override
  bool get isAndroid => false;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Calming Modern Redesign & Fifty Shades Polish Tests', () {
    late SharedPreferences prefs;
    late DatabaseService dbService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);
      await dbService.seedStarterData();
    });

    tearDown(() async {
      await dbService.close();
    });

    Future<void> pumpInViewport(
      WidgetTester tester, {
      required Widget child,
      required String palette,
      required bool isDark,
      Size size = const Size(360, 780),
    }) async {
      tester.view.physicalSize = Size(size.width * 2, size.height * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final isMovie = MovieEditionTheme.isMovieEdition(palette);
      final theme = AppTheme.getTheme(palette: palette, isDark: isDark);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: theme,
            home: MovieEditionBackdropScope(
              hasBackdrop: isMovie,
              child: Stack(
                children: [
                  if (isMovie)
                    Positioned.fill(
                      child: MovieEditionBackdropLayer(
                        colorPalette: palette,
                        chapter: MovieTrilogyRegistry.forId(palette).id,
                        tabIndex: 0,
                        isDark: isDark,
                      ),
                    ),
                  child,
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 10));
    }

    testWidgets(
      'TodayScreen follows exact Summary Cards -> Tasks -> GitHub Graph order with uniform 244px carousel height and theme-blended header across natural & Fifty Shades themes',
      (tester) async {
        for (final pair in [
          ('sage_coral', false),
          ('sunset_terracotta', false),
          ('sakura_blossom', false),
          ('nordic_frost', false),
          ('cyberpunk_neon', false),
          ('midnight_orchid', true),
          ('fifty_shades_darker', true),
        ]) {
          await pumpInViewport(
            tester,
            child: const TodayScreen(),
            palette: pair.$1,
            isDark: pair.$2,
          );
          expect(tester.takeException(), isNull, reason: 'Overflow on ${pair.$1}');
          expect(find.text('Keep your word. One step at a time.'), findsOneWidget);
          expect(find.text('Daily Focus Target'), findsOneWidget);
          expect(tester.getSize(find.byType(PageView)).height, 244.0);

          // Unwanted Home cards must NOT appear on Home
          expect(find.byKey(const ValueKey('live_screen_time_home_window')), findsNothing);
          expect(find.text('Calm'), findsNothing);
          expect(find.text('Daily Inquiry'), findsNothing);
          expect(find.text('Design Your Day'), findsNothing);

          // Verify exact top-to-bottom component order: Summary Cards -> Tasks -> GitHub Graph
          final carouselTop = tester.getTopLeft(find.byType(PageView)).dy;
          final tasksTop = tester.getTopLeft(find.text('Today’s Action Items')).dy;
          expect(carouselTop, lessThan(tasksTop));

          await tester.scrollUntilVisible(
            find.byType(ConsistencyMatrixCard),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pump();
          final graphTop = tester.getTopLeft(find.byType(ConsistencyMatrixCard)).dy;
          final tasksTopAfterScroll = tester.getTopLeft(find.text('Today’s Action Items')).dy;
          expect(tasksTopAfterScroll, lessThan(graphTop));

          // Jump back to top and switch Summary Carousel to redesigned Screen Time card
          Scrollable.of(tester.element(find.byType(PageView))).position.jumpTo(0);
          await tester.pump();
          await tester.tap(find.text('Screen Time'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          expect(tester.takeException(), isNull, reason: 'Screen Time overflow on ${pair.$1}');
          expect(tester.getSize(find.byType(PageView)).height, 244.0);
          expect(find.byType(ScreenTimeStatsCard), findsOneWidget);
          expect(find.text('TOTAL SCREEN TIME'), findsOneWidget);
          expect(find.text('Total Unlocks'), findsOneWidget);
          expect(find.text('Daily Average'), findsOneWidget);
          expect(find.text('Most Used App'), findsOneWidget);
          expect(find.text('Apps Used'), findsOneWidget);
          expect(find.text('MOST USED APPS'), findsOneWidget);
          expect(find.text('View All'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 10));
        }
      },
    );

    testWidgets(
      'TasksScreen includes Digital Wellbeing tab right next to Tasks and Goals with zero overflow on 360dp',
      (tester) async {
        await pumpInViewport(
          tester,
          child: const TasksScreen(),
          palette: 'sakura_blossom',
          isDark: false,
        );
        expect(find.text('Tasks'), findsOneWidget);
        expect(find.text('Goals'), findsOneWidget);
        expect(find.text('Wellbeing'), findsOneWidget);

        await tester.tap(find.text('Wellbeing'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('tasks_wellbeing_tab')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets(
      'TasksScreen, HabitsScreen, LearnScreen, and MoreScreen render cleanly with zero overflow on 360dp across Fifty Shades chapters and Sage Coral',
      (tester) async {
        final cases = <(Widget, String, bool, Finder, bool)>[
          (const TasksScreen(), 'fifty_shades_grey', true, find.text('Tasks & Goals'), false),
          (const HabitsScreen(), 'fifty_shades_freed', false, find.text('Habits & Streaks'), false),
          (const LearnScreen(), 'sage_coral', false, find.text('Learning Hub'), false),
          (const MoreScreen(), 'fifty_shades_darker', true, find.text('SANCTUARY & ROUTINES'), true),
        ];

        for (final (screen, palette, isDark, expectedFinder, needsScroll) in cases) {
          await pumpInViewport(
            tester,
            child: screen,
            palette: palette,
            isDark: isDark,
          );
          if (needsScroll) {
            await tester.scrollUntilVisible(
              expectedFinder,
              250,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pump();
          }
          expect(tester.takeException(), isNull, reason: 'Overflow on ${screen.runtimeType}');
          expect(expectedFinder, findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 10));
        }
      },
    );

    testWidgets(
      'ThemeStudioSheet showcases all Fifty Shades chapters and minimal palettes cleanly on 360dp',
      (tester) async {
        await pumpInViewport(
          tester,
          child: const Scaffold(body: ThemeStudioSheet()),
          palette: 'fifty_shades_grey',
          isDark: true,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('THEME STUDIO'), findsOneWidget);
        expect(find.text('Fifty Shades of Grey'), findsOneWidget);
        expect(find.text('Fifty Shades Darker'), findsOneWidget);
        expect(find.text('Fifty Shades Freed'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets(
      'TasksScreen tracks Done Today / Yest. Done / Pending Past, carries yesterday tasks to Today, and persists optional Goal Effort Journal logs on 360dp',
      (tester) async {
        final goalRepo = GoalRepository(dbService);
        final taskRepo = TaskRepository(dbService);
        final effortRepo = GoalEffortRepository(dbService);
        final now = DateTime.now();
        final yesterday = now.subtract(const Duration(days: 1));
        final todayIso = AppDateUtils.todayIso;
        final yesterdayIso = AppDateUtils.toIsoDate(yesterday);

        const dsaGoalId = 'goal-dsa-faang';
        await tester.runAsync(() async {
          await goalRepo.createGoal(
            Goal(
              id: dsaGoalId,
              title: 'DSA',
              description: 'Crack FAANG Interviews',
              createdAt: yesterday,
              updatedAt: yesterday,
            ),
          );

          await taskRepo.createTask(
            Task(
              id: 't-done-today',
              goalId: dsaGoalId,
              title: 'DS Part 5',
              dueDate: todayIso,
              isCompleted: true,
              completedAt: now,
              isDailyTarget: true,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await taskRepo.createTask(
            Task(
              id: 't-done-yest',
              goalId: dsaGoalId,
              title: 'Recursion Sheet',
              dueDate: yesterdayIso,
              isCompleted: true,
              completedAt: yesterday,
              isDailyTarget: false,
              createdAt: yesterday,
              updatedAt: yesterday,
            ),
          );
          await taskRepo.createTask(
            Task(
              id: 't-missed-yest',
              goalId: dsaGoalId,
              title: 'Binary Trees Revision',
              dueDate: yesterdayIso,
              isCompleted: false,
              isDailyTarget: false,
              createdAt: yesterday,
              updatedAt: yesterday,
            ),
          );
        });

        await pumpInViewport(
          tester,
          child: const TasksScreen(),
          palette: 'sakura_blossom',
          isDark: false,
        );

        expect(tester.takeException(), isNull);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Missed task from yesterday is automatically carried forward to Today
        expect(find.text('Binary Trees Revision'), findsWidgets);
        expect(find.text('Carried to Today'), findsOneWidget);

        // Switch to Yesterday filter -> sees completed yesterday item
        await tester.tap(find.text('Yesterday'));
        await tester.pump();
        expect(find.text('Completed Yesterday (1)'), findsOneWidget);
        expect(find.text('Recursion Sheet'), findsOneWidget);

        // Switch to Goals tab & log today's effort note for DSA
        await tester.tap(find.text('Goals'));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 400));

        final logEffortBtn = find.byKey(const ValueKey('goal_log_effort_btn_goal-dsa-faang'));
        final verticalScroll = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        if (verticalScroll.evaluate().isNotEmpty) {
          await tester.scrollUntilVisible(
            logEffortBtn,
            250,
            scrollable: verticalScroll.last,
          );
        } else {
          await tester.ensureVisible(logEffortBtn);
        }
        await tester.tap(logEffortBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.tap(find.byKey(const ValueKey('effort_tag_Practiced')));
        await tester.enterText(
          find.byKey(const ValueKey('goal_effort_note_input')),
          'Solved 5 DP problems cleanly for FAANG prep',
        );
        await tester.tap(find.byKey(const ValueKey('save_goal_effort_button')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 200));

        final savedLogs = await tester.runAsync(() => effortRepo.getAllLogs());
        expect(
          savedLogs != null &&
              savedLogs.any(
                (l) =>
                    l.effortNote.contains('Solved 5 DP problems') &&
                    l.goalId == dsaGoalId,
              ),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        Navigator.of(tester.element(find.byKey(const ValueKey('save_goal_effort_button')))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets(
      'Ultra Pro Max Focus starts inside ZenFocusOverlay with StandByZenClock and strict Pause/Reset controls',
      (tester) async {
        final shieldService = _UltraZenShieldFake();
        SharedPreferences.setMockInitialValues({
          'focus_timer_minutes': 25,
          'focus_ultra_screen_pinning_enabled': true,
        });
        final fPrefs = await SharedPreferences.getInstance();

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(fPrefs),
              focusShieldServiceProvider.overrideWithValue(shieldService),
              blockedAppsRepositoryProvider.overrideWithValue(_FakeBlockedAppsRepo()),
              notificationServiceProvider.overrideWithValue(_FakeNotifService()),
              pipServiceProvider.overrideWithValue(_FakePipService()),
            ],
            child: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return MaterialApp(
                  theme: AppTheme.getTheme(
                    palette: 'fifty_shades_grey',
                    isDark: true,
                  ),
                  home: const ZenFocusOverlay(),
                );
              },
            ),
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await tester.pump();

        await tester.runAsync(() async {
          await container.read(focusShieldProvider.notifier).init();
          await container.read(focusTimerProvider.notifier).start();
        });
        await tester.pump();

        final timerState = container.read(focusTimerProvider);
        expect(timerState.isUltraFocusSession, isTrue);
        expect(timerState.isZenMode, isTrue);
        expect(find.byType(StandByZenClock), findsOneWidget);
        expect(find.text('ULTRA PRO MAX LOCK • ZEN'), findsOneWidget);

        // Tap Zen surface -> reveals Pause, StandBy, and Reset (never Exit Zen Mode while ultra locked)
        await tester.tap(find.byKey(const Key('zen_tap_surface')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('zen_pause_button')), findsOneWidget);
        expect(find.byKey(const Key('zen_rotate_button')), findsOneWidget);
        expect(find.byKey(const Key('zen_reset_button')), findsOneWidget);
        expect(find.byKey(const Key('zen_exit_button')), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump();
      },
    );
  });
}
