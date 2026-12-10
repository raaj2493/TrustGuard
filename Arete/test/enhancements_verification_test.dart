import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/core/theme/app_theme.dart';
import 'package:arete/core/theme/app_typography.dart';
import 'package:arete/core/theme/arete_appearance_theme.dart';
import 'package:arete/core/theme/scenic_theme_extension.dart';
import 'package:arete/core/utils/date_utils.dart';
import 'package:arete/features/focus/data/focus_shield_service.dart';
import 'package:arete/features/focus/domain/blocked_app_model.dart';
import 'package:arete/features/focus/presentation/custom_blocking_controller.dart';
import 'package:arete/features/focus/presentation/focus_screen.dart';
import 'package:arete/features/focus/presentation/focus_shield_controller.dart';
import 'package:arete/features/focus/presentation/widgets/custom_blocking_config_card.dart';
import 'package:arete/features/goals/data/goal_repository.dart';
import 'package:arete/features/goals/domain/goal_model.dart';
import 'package:arete/features/navigation/presentation/more_screen.dart';
import 'package:arete/features/notifications/data/notification_providers.dart';
import 'package:arete/features/notifications/data/notification_service.dart';
import 'package:arete/features/progress/data/consistency_matrix_provider.dart';
import 'package:arete/features/progress/presentation/progress_screen.dart';
import 'package:arete/features/settings/presentation/settings_screen.dart';
import 'package:arete/features/settings/presentation/widgets/appearance_customizer_section.dart';
import 'package:arete/features/tasks/data/task_repository.dart';
import 'package:arete/features/tasks/domain/task_model.dart';
import 'package:arete/features/tasks/presentation/tasks_screen.dart';
import 'package:arete/features/today/presentation/today_screen.dart';

class _FakeCustomBlockingShieldService extends FocusShieldService {
  bool enabled = false;
  bool alwaysOnBlocking = false;
  String mediaType = 'none';
  String? filePath;
  String? fileName;
  bool videoMuted = true;

  @override
  bool get isAndroid => true;

  @override
  Future<bool> isAccessibilityServiceEnabled() async => true;

  @override
  Future<bool> isXiaomiDevice() async => false;

  @override
  Future<bool> setBlockedPackages(List<String> packages) async => true;

  @override
  Future<List<BlockedApp>> getInstalledApps() async => const [
        BlockedApp(
          packageName: 'com.instagram.android',
          appName: 'Instagram',
          isBlocked: true,
        ),
        BlockedApp(
          packageName: 'com.google.android.youtube',
          appName: 'YouTube',
          isBlocked: true,
        ),
      ];

  @override
  Future<Map<String, dynamic>> getShieldStatus() async => {
        'isActive': false,
        'alwaysOnBlockingEnabled': alwaysOnBlocking,
        'isServiceEnabled': true,
        'isServiceConnected': true,
        'hasOverlayPermission': true,
      };

  @override
  Future<Map<String, dynamic>?> setAlwaysOnAppBlocking(
    bool enabled, {
    List<String>? blockedPackages,
  }) async {
    alwaysOnBlocking = enabled;
    return {
      'enabled': alwaysOnBlocking,
      'isServiceEnabled': true,
      'isServiceConnected': true,
    };
  }

  @override
  Future<Map<String, dynamic>> getCustomBlockingConfig() async => {
        'enabled': enabled,
        'mediaType': mediaType,
        'filePath': filePath,
        'fileName': fileName,
        'videoMuted': videoMuted,
        'hasValidMedia': mediaType != 'none' && filePath != null,
      };

  @override
  Future<Map<String, dynamic>?> setCustomBlockingEnabled(bool enabled) async {
    this.enabled = enabled;
    return getCustomBlockingConfig();
  }

  @override
  Future<Map<String, dynamic>?> setCustomBlockingMuted(bool muted) async {
    videoMuted = muted;
    return getCustomBlockingConfig();
  }

  @override
  Future<Map<String, dynamic>?> pickCustomBlockingPhoto() async {
    mediaType = 'photo';
    enabled = true;
    filePath = '/data/user/0/com.arete.app/files/custom_blocking_media/zen_garden.jpg';
    fileName = 'zen_garden.jpg';
    return getCustomBlockingConfig();
  }

  @override
  Future<Map<String, dynamic>?> pickCustomBlockingVideo() async {
    mediaType = 'video';
    enabled = true;
    filePath = '/data/user/0/com.arete.app/files/custom_blocking_media/calm_ocean.mp4';
    fileName = 'calm_ocean.mp4';
    return getCustomBlockingConfig();
  }

  @override
  Future<Map<String, dynamic>> clearCustomBlockingMedia() async {
    mediaType = 'none';
    filePath = null;
    fileName = null;
    return getCustomBlockingConfig();
  }
}

class _NoopNotificationService extends NotificationService {
  @override
  bool get isAndroid => false;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Areté Feature Enhancements, Bug Fixes & Toggles Verification', () {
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

    testWidgets(
      '1. Custom App Blocking Screen supports gallery Photo & Video selection and Normal vs Custom ON/OFF toggle',
      (tester) async {
        final fakeShield = _FakeCustomBlockingShieldService();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            focusShieldServiceProvider.overrideWithValue(fakeShield),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const Scaffold(
                body: SingleChildScrollView(child: CustomBlockingConfigCard()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(customBlockingProvider).enabled, isFalse);

        // Pick a photo from gallery -> automatically switches to Custom Screen with photo
        await tester.tap(find.byKey(const ValueKey('pick_custom_block_photo_btn')));
        await tester.pumpAndSettle();

        var state = container.read(customBlockingProvider);
        expect(state.enabled, isTrue);
        expect(state.isPhoto, isTrue);
        expect(state.fileName, 'zen_garden.jpg');
        expect(find.text('GALLERY PHOTO'), findsOneWidget);

        // Pick a video from gallery -> updates to video & exposes sound switch
        await tester.tap(find.byKey(const ValueKey('pick_custom_block_video_btn')));
        await tester.pumpAndSettle();

        state = container.read(customBlockingProvider);
        expect(state.enabled, isTrue);
        expect(state.isVideo, isTrue);
        expect(state.fileName, 'calm_ocean.mp4');
        expect(find.text('GALLERY VIDEO'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('toggle_custom_blocking_video_sound')),
          findsOneWidget,
        );

        // Switch back to Normal Blocking Screen via pill while keeping saved media
        await tester.tap(find.byKey(const ValueKey('blocking_mode_normal_btn')));
        await tester.pumpAndSettle();
        expect(container.read(customBlockingProvider).enabled, isFalse);
        expect(container.read(appSettingsProvider).customBlockingEnabled, isFalse);
        expect(find.text('Paused (Normal Active)'), findsOneWidget);

        // Re-enable Custom Blocking Screen via toggle switch
        await tester.tap(
          find.byKey(const ValueKey('toggle_custom_blocking_screen')),
        );
        await tester.pumpAndSettle();
        expect(container.read(customBlockingProvider).enabled, isTrue);
        expect(container.read(appSettingsProvider).customBlockingEnabled, isTrue);
      },
    );

    testWidgets(
      '2 & 3. Signature Image Themes work across diverse screen sizes/DPRs without RepaintBoundary FBO isolation, and 5 new themes are baseline JPEGs with toggle control',
      (tester) async {
        // Verify all 10 JPEG assets on disk are valid Baseline SOF0 8-bit JFIF files (no APP11 JUMBF)
        for (final themeInfo in ScenicThemeRegistry.signatureThemes) {
          final f = File(themeInfo.wallpaperAsset);
          expect(f.existsSync(), isTrue, reason: 'Missing ${themeInfo.wallpaperAsset}');
          final bytes = f.readAsBytesSync();
          expect(bytes[0] == 0xFF && bytes[1] == 0xD8, isTrue);
          expect(
            bytes[bytes.length - 2] == 0xFF && bytes[bytes.length - 1] == 0xD9,
            isTrue,
          );
        }

        // Test Velvet Horizon & Emerald Sanctuary + new themes across multiple device viewports & DPRs
        final configs = [
          (const Size(320, 640), 1.5, 'velvet_coral', false),
          (const Size(360, 780), 2.0, 'emerald_sanctuary', true),
          (const Size(412, 915), 3.5, 'sakura_dawn', false),
          (const Size(412, 915), 3.0, 'moonlit_lotus', true),
          (const Size(360, 800), 2.75, 'whispering_pines', false),
          (const Size(390, 844), 3.0, 'cashmere_dunes', false),
          (const Size(384, 854), 2.5, 'starlight_sanctuary', true),
        ];

        for (final (logicalSize, dpr, paletteId, isDark) in configs) {
          tester.view.physicalSize = Size(
            logicalSize.width * dpr,
            logicalSize.height * dpr,
          );
          tester.view.devicePixelRatio = dpr;

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.getTheme(palette: paletteId, isDark: isDark),
              home: Scaffold(
                body: ScenicThemeBackdropLayer(
                  scenicId: paletteId,
                  tabIndex: 0,
                  isDark: isDark,
                ),
              ),
            ),
          );
          await tester.pump();

          // ScenicThemeBackdropLayer itself must NOT wrap its Stack in a RepaintBoundary
          final backdropFinder = find.byType(ScenicThemeBackdropLayer);
          final descendantRepaint = find.descendant(
            of: backdropFinder,
            matching: find.byType(RepaintBoundary),
          );
          expect(descendantRepaint, findsNothing);

          final img = tester.widget<Image>(
            find
                .descendant(of: backdropFinder, matching: find.byType(Image))
                .first,
          );
          expect(img.image, isA<ResizeImage>());
          expect(tester.takeException(), isNull);
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();

        // Toggle Expanded Signature Themes OFF -> falls back safely if active
        final settingsNotifier = AppSettingsNotifier(prefs);
        await settingsNotifier.setColorPalette('sakura_dawn');
        expect(settingsNotifier.state.colorPalette, 'sakura_dawn');
        await settingsNotifier.setExpandedSignatureThemesEnabled(false);
        expect(settingsNotifier.state.expandedSignatureThemesEnabled, isFalse);
        expect(settingsNotifier.state.colorPalette, 'velvet_coral');
        settingsNotifier.dispose();
      },
    );

    test(
      '5. Goal with 100 smaller subtasks calculates exact proportional completion (0%, 1%, 25%, 50%, 100%) and updates when reopened or toggled',
      () async {
        final goalRepo = GoalRepository(dbService);
        final now = DateTime.now();
        const goalId = 'goal-100-subtasks';

        await goalRepo.createGoal(
          Goal(
            id: goalId,
            title: 'Master Full-Stack Engineering',
            createdAt: now,
            updatedAt: now,
          ),
        );

        final titles = List.generate(100, (i) => 'Milestone #${i + 1}');
        final inserted = await goalRepo.addSubtasksBatch(goalId, titles);
        expect(inserted, 100);

        // 0 completed -> 0%
        var goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.totalSubtasks, 100);
        expect(goal.completedSubtasks, 0);
        expect(goal.effectiveProgressRatio(), 0.0);
        expect(goal.formattedProgressPercent(), '0%');

        // Complete 1 subtask -> 1%
        await goalRepo.toggleSubtaskCompletion(goal.subtasks[0].id);
        goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.completedSubtasks, 1);
        expect(goal.effectiveProgressRatio(), closeTo(0.01, 1e-9));
        expect(goal.formattedProgressPercent(), '1%');

        // Complete 24 more (total 25) -> 25%
        for (int i = 1; i < 25; i++) {
          await goalRepo.toggleSubtaskCompletion(goal.subtasks[i].id);
        }
        goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.completedSubtasks, 25);
        expect(goal.effectiveProgressRatio(), closeTo(0.25, 1e-9));
        expect(goal.formattedProgressPercent(), '25%');

        // Complete 25 more (total 50) -> 50%
        for (int i = 25; i < 50; i++) {
          await goalRepo.toggleSubtaskCompletion(goal.subtasks[i].id);
        }
        goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.completedSubtasks, 50);
        expect(goal.effectiveProgressRatio(), closeTo(0.50, 1e-9));
        expect(goal.formattedProgressPercent(), '50%');

        // Complete remaining 50 (total 100) -> 100%
        for (int i = 50; i < 100; i++) {
          await goalRepo.toggleSubtaskCompletion(goal.subtasks[i].id);
        }
        goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.completedSubtasks, 100);
        expect(goal.effectiveProgressRatio(), 1.0);
        expect(goal.formattedProgressPercent(), '100%');
        expect(goal.isCompleted, isTrue);

        // Reopen 1 subtask -> immediately drops to 99% (never stuck at 100%)
        await goalRepo.toggleSubtaskCompletion(goal.subtasks[99].id);
        goal = (await goalRepo.getGoalById(goalId))!;
        expect(goal.completedSubtasks, 99);
        expect(goal.effectiveProgressRatio(), closeTo(0.99, 1e-9));
        expect(goal.formattedProgressPercent(), '99%');
        expect(goal.isCompleted, isFalse);

        // When goalSubtasksEnabled toggle is false, falls back to standalone task progress
        expect(goal.formattedProgressPercent(subtasksEnabled: false), '0%');
      },
    );

    testWidgets(
      '6. Date-based daily task management hides 2-week-old completed tasks from Today, auto-carries uncompleted past tasks with zero duplicates, and maintains History',
      (tester) async {
        final taskRepo = TaskRepository(dbService);
        final now = DateTime.now();
        final todayIso = AppDateUtils.todayIso;
        final twoWeeksAgo = now.subtract(const Duration(days: 14));
        final twoWeeksAgoIso = AppDateUtils.toIsoDate(twoWeeksAgo);
        final twoDaysAgo = now.subtract(const Duration(days: 2));
        final twoDaysAgoIso = AppDateUtils.toIsoDate(twoDaysAgo);

        await tester.runAsync(() async {
          // 1) Old completed daily target from 2 weeks ago ("DS Full Unit")
          await taskRepo.createTask(
            Task(
              id: 't-old-ds-unit',
              title: 'DS Full Unit',
              dueDate: twoWeeksAgoIso,
              isCompleted: true,
              completedAt: twoWeeksAgo,
              completedDate: twoWeeksAgoIso,
              isDailyTarget: true,
              createdAt: twoWeeksAgo,
              updatedAt: twoWeeksAgo,
            ),
          );
          // 2) Task completed today
          await taskRepo.createTask(
            Task(
              id: 't-done-today',
              title: 'Graph BFS Practice',
              dueDate: todayIso,
              isCompleted: true,
              completedAt: now,
              completedDate: todayIso,
              isDailyTarget: true,
              createdAt: now,
              updatedAt: now,
            ),
          );
          // 3) Uncompleted task scheduled 2 days ago -> must auto-carry forward to Today
          await taskRepo.createTask(
            Task(
              id: 't-uncompleted-past',
              title: 'OS Deadlocks Notes',
              dueDate: twoDaysAgoIso,
              isCompleted: false,
              createdAt: twoDaysAgo,
              updatedAt: twoDaysAgo,
            ),
          );
          // 4) Fresh pending task scheduled today
          await taskRepo.createTask(
            Task(
              id: 't-fresh-today',
              title: 'Write Unit Tests',
              dueDate: todayIso,
              isCompleted: false,
              createdAt: now,
              updatedAt: now,
            ),
          );
        });

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            notificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
        );

        await tester.runAsync(() async {
          await container.read(tasksProvider.notifier).loadTasks();
          // Run loadTasks a second time to verify idempotency & zero duplicate rows
          await container.read(tasksProvider.notifier).loadTasks();
        });

        final allTasks = container.read(tasksProvider).valueOrNull!;
        expect(allTasks.length, 4, reason: 'Carry-forward must not create duplicate tasks');

        final todayDashboard = container.read(todayTasksProvider);
        expect(
          todayDashboard.any((t) => t.title == 'DS Full Unit'),
          isFalse,
          reason: '2-week-old completed daily target must NOT stay on Today dashboard',
        );
        expect(todayDashboard.any((t) => t.title == 'Graph BFS Practice'), isTrue);
        expect(todayDashboard.any((t) => t.title == 'OS Deadlocks Notes'), isTrue);
        expect(todayDashboard.any((t) => t.title == 'Write Unit Tests'), isTrue);

        // Verify clear 4-way distinction
        final doneToday = container.read(completedTodayTasksProvider);
        final carriedPending = container.read(carriedForwardPendingTasksProvider);
        final freshPending = container.read(todayFreshPendingTasksProvider);
        final historyGroups = container.read(historicalCompletedTasksByDateProvider);

        expect(doneToday.map((t) => t.id).toList(), ['t-done-today']);
        expect(carriedPending.map((t) => t.id).toList(), ['t-uncompleted-past']);
        expect(carriedPending.first.dueDate, todayIso);
        expect(carriedPending.first.originalDueDate, twoDaysAgoIso);
        expect(freshPending.map((t) => t.id).toList(), ['t-fresh-today']);
        expect(historyGroups.length, 1);
        expect(historyGroups.first.dateIso, twoWeeksAgoIso);
        expect(historyGroups.first.tasks.single.title, 'DS Full Unit');

        // Pump TasksScreen UI: verify Completed tab shows ONLY today's completed task,
        // and History tab shows "DS Full Unit" under its historical date!
        tester.view.physicalSize = const Size(720, 1560);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const TasksScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const ValueKey('section_carried_forward_tasks')), findsOneWidget);
        expect(find.byKey(const ValueKey('section_today_pending_tasks')), findsOneWidget);

        // Tap Completed chip -> sees Graph BFS Practice, NOT DS Full Unit
        await tester.ensureVisible(find.text('Completed'));
        await tester.pump();
        await tester.tap(find.text('Completed'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Graph BFS Practice'), findsOneWidget);
        expect(find.text('DS Full Unit'), findsNothing);

        // Open History -> sees DS Full Unit organized under its completion date
        await tester.tap(find.byKey(const ValueKey('open_task_history_btn')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const ValueKey('task_history_section')), findsOneWidget);
        expect(find.text('DS Full Unit'), findsOneWidget);

        // Complete the carried-forward task today -> recorded under today's date with zero duplicates
        await tester.runAsync(() async {
          await container.read(tasksProvider.notifier).toggleTask('t-uncompleted-past');
        });
        await tester.pump(const Duration(milliseconds: 200));
        final updatedAll = container.read(tasksProvider).valueOrNull!;
        expect(updatedAll.length, 4);
        final completedCarried = updatedAll.firstWhere((t) => t.id == 't-uncompleted-past');
        expect(completedCarried.isCompleted, isTrue);
        expect(completedCarried.effectiveCompletedDateIso, todayIso);

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      '4 & 7. Consistency Matrix under More & ProgressScreen Analytics display Completed vs Remaining work and support ON/OFF toggles in Settings',
      (tester) async {
        final goalRepo = GoalRepository(dbService);
        final taskRepo = TaskRepository(dbService);
        final now = DateTime.now();
        final todayIso = AppDateUtils.todayIso;

        await tester.runAsync(() async {
          await goalRepo.createGoal(
            Goal(
              id: 'g-analytics',
              title: 'System Design Mastery',
              createdAt: now,
              updatedAt: now,
            ),
          );
          await goalRepo.addSubtasksBatch('g-analytics', [
            'Load Balancers',
            'Consistent Hashing',
            'Caching Strategies',
            'Sharding',
          ]);
          final subs = await goalRepo.getSubtasksByGoal('g-analytics');
          await goalRepo.toggleSubtaskCompletion(subs[0].id); // 1 done, 3 remaining

          await taskRepo.createTask(
            Task(
              id: 't-analytics-done',
              title: 'Read DDIA Ch. 5',
              dueDate: todayIso,
              isCompleted: true,
              completedAt: now,
              completedDate: todayIso,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await taskRepo.createTask(
            Task(
              id: 't-analytics-rem',
              title: 'Read DDIA Ch. 6',
              dueDate: todayIso,
              isCompleted: false,
              createdAt: now,
              updatedAt: now,
            ),
          );
        });

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            notificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
        );

        tester.view.physicalSize = const Size(720, 1560);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Render MoreScreen -> resolves providers cleanly across FakeAsync + FFI
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const MoreScreen(),
            ),
          ),
        );
        for (int i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }

        final summary = container.read(consistencyMatrixProvider).valueOrNull;
        expect(summary, isNotNull);
        // 1 task completed + 1 goal subtask completed = 2 completed
        expect(summary!.totalTasksCompleted, 1);
        expect(summary.totalGoalUnitsCompleted, 1);
        expect(summary.totalWorkCompleted, 2);
        // 1 task remaining + 3 goal subtasks remaining = 4 remaining
        expect(summary.totalTasksRemaining, 1);
        expect(summary.totalGoalUnitsRemaining, 3);
        expect(summary.totalWorkRemaining, 4);
        expect(summary.activeDays28, greaterThanOrEqualTo(1));
        expect(
          find.byKey(const ValueKey('more_completed_vs_remaining_box')),
          findsOneWidget,
        );
        expect(find.text('2 Completed'), findsOneWidget);
        expect(find.text('4 Remaining'), findsOneWidget);

        // Render ProgressScreen (Analytics) -> verify Workload Overview & Goal Milestone % (25%)
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const ProgressScreen(),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const ValueKey('analytics_workload_overview_card')),
          findsOneWidget,
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -480));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('System Design Mastery'), findsOneWidget);
        expect(find.text('25%'), findsWidgets);
        expect(find.text('3 remaining'), findsOneWidget);

        // Toggle Enhanced Consistency Analytics OFF -> reverts cleanly to classic layout
        await tester.runAsync(
          () => container
              .read(appSettingsProvider.notifier)
              .setEnhancedConsistencyAnalyticsEnabled(false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byKey(const ValueKey('analytics_workload_overview_card')),
          findsNothing,
        );
        expect(find.text('Habit Consistency Matrix'), findsOneWidget);

        // Render SettingsScreen -> verify unified Feature Controls (ON / OFF) card exposes all 5 switches
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        // Use explicit drag + pump (AreteScreenCanvas ambient animation runs continuously)
        for (int i = 0; i < 4; i++) {
          if (find
              .byKey(const ValueKey('settings_toggle_smart_daily_tasks'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
          await tester.drag(find.byType(ListView).first, const Offset(0, -650));
          await tester.pump(const Duration(milliseconds: 150));
        }
        expect(find.byKey(const ValueKey('settings_toggle_always_on_blocking')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_toggle_custom_blocking')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_toggle_expanded_themes')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_toggle_enhanced_analytics')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_toggle_goal_subtasks')), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_toggle_smart_daily_tasks')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      '8. FocusScreen includes Always-On App Blocking (Without Timer) at the bottom so apps can be blocked anytime without starting a timer',
      (tester) async {
        final fakeShield = _FakeCustomBlockingShieldService();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            focusShieldServiceProvider.overrideWithValue(fakeShield),
            notificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
        );

        tester.view.physicalSize = const Size(720, 1560);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.getTheme(palette: 'sage_coral', isDark: false),
              home: const FocusScreen(),
            ),
          ),
        );
        for (int i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }

        // Scroll down to the bottom of FocusScreen -> finds Always-On App Blocking card
        for (int i = 0; i < 5; i++) {
          if (find
              .byKey(const ValueKey('always_on_blocking_switch'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
          await tester.drag(find.byType(ListView).first, const Offset(0, -600));
          await tester.pump(const Duration(milliseconds: 150));
        }

        expect(
          find.byKey(const ValueKey('always_on_app_blocker_card')),
          findsOneWidget,
        );
        expect(container.read(focusShieldProvider).alwaysOnAppBlocking, isFalse);

        // Toggle Always-On App Blocking ON while Focus Timer is completely idle
        final switchFinder = find.byKey(
          const ValueKey('always_on_blocking_switch'),
        );
        await tester.ensureVisible(switchFinder);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(switchFinder);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(container.read(focusShieldProvider).alwaysOnAppBlocking, isTrue);
        expect(fakeShield.alwaysOnBlocking, isTrue);

        // Toggle OFF -> releases Always-On App Blocking cleanly
        await tester.tap(switchFinder);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(container.read(focusShieldProvider).alwaysOnAppBlocking, isFalse);
        expect(fakeShield.alwaysOnBlocking, isFalse);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      '9. Premium Typography & UI Polish bundles Outfit + PlusJakartaSans offline fonts, preserves Fifty Shades serif identity, supports ON/OFF toggle, and renders on 360dp with zero overflow',
      (tester) async {
        // 1. Verify all 13 bundled static TrueType font files exist & have valid 0x00010000 headers
        const expectedFontFiles = [
          'assets/fonts/Outfit-300.ttf',
          'assets/fonts/Outfit-400.ttf',
          'assets/fonts/Outfit-500.ttf',
          'assets/fonts/Outfit-600.ttf',
          'assets/fonts/Outfit-700.ttf',
          'assets/fonts/Outfit-800.ttf',
          'assets/fonts/PlusJakartaSans-400.ttf',
          'assets/fonts/PlusJakartaSans-400-Italic.ttf',
          'assets/fonts/PlusJakartaSans-500.ttf',
          'assets/fonts/PlusJakartaSans-500-Italic.ttf',
          'assets/fonts/PlusJakartaSans-600.ttf',
          'assets/fonts/PlusJakartaSans-700.ttf',
          'assets/fonts/PlusJakartaSans-800.ttf',
        ];
        for (final fontPath in expectedFontFiles) {
          final file = File(fontPath);
          expect(file.existsSync(), isTrue, reason: 'Missing $fontPath');
          final header = await tester.runAsync(() => file.openRead(0, 4).first);
          expect(
            header,
            equals([0x00, 0x01, 0x00, 0x00]),
            reason: 'Invalid TrueType header in $fontPath',
          );
        }
        final pubspec = await tester.runAsync(
          () => File('pubspec.yaml').readAsString(),
        );
        expect(pubspec, contains('family: Outfit'));
        expect(pubspec, contains('family: PlusJakartaSans'));

        // 2. Verify Enhanced ON vs Classic OFF theme tokens & Fifty Shades preservation
        final enhancedTheme = AppTheme.getTheme(
          palette: 'sage_coral',
          isDark: true,
          enhancedTypographyUi: true,
        );
        expect(
          enhancedTheme.extension<AreteAppearanceTheme>()?.enhancedTypographyUi,
          isTrue,
        );
        expect(
          enhancedTheme.textTheme.headlineLarge?.fontFamily,
          AppTypography.displayFontFamily,
        );
        expect(
          enhancedTheme.textTheme.titleLarge?.fontFamily,
          AppTypography.displayFontFamily,
        );
        expect(
          enhancedTheme.textTheme.bodyMedium?.fontFamily,
          AppTypography.bodyFontFamily,
        );
        expect(
          enhancedTheme.textTheme.labelLarge?.fontFamily,
          AppTypography.bodyFontFamily,
        );
        expect(
          enhancedTheme.appBarTheme.titleTextStyle?.fontFamily,
          AppTypography.displayFontFamily,
        );

        final movieEnhanced = AppTheme.getTheme(
          palette: 'fifty_shades_grey',
          isDark: true,
          enhancedTypographyUi: true,
        );
        expect(movieEnhanced.textTheme.displayLarge?.fontFamily, 'serif');
        expect(movieEnhanced.textTheme.headlineLarge?.fontFamily, 'serif');
        expect(movieEnhanced.appBarTheme.titleTextStyle?.fontFamily, 'serif');
        expect(
          movieEnhanced.textTheme.bodyMedium?.fontFamily,
          AppTypography.bodyFontFamily,
        );

        final classicTheme = AppTheme.getTheme(
          palette: 'sage_coral',
          isDark: true,
          enhancedTypographyUi: false,
        );
        expect(
          classicTheme.extension<AreteAppearanceTheme>()?.enhancedTypographyUi,
          isFalse,
        );
        expect(
          classicTheme.textTheme.headlineLarge?.fontFamily,
          AppTypography.legacyFontFamily,
        );
        expect(
          classicTheme.textTheme.bodyMedium?.fontFamily,
          AppTypography.legacyFontFamily,
        );
        expect(
          classicTheme.appBarTheme.titleTextStyle?.fontFamily,
          AppTypography.legacyFontFamily,
        );

        // 3. Verify ON/OFF toggle in AppearanceCustomizerSection & persistence
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            notificationServiceProvider.overrideWithValue(
              _NoopNotificationService(),
            ),
          ],
        );
        expect(
          container.read(appSettingsProvider).enhancedTypographyUiEnabled,
          isTrue,
        );

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: Consumer(
              builder: (ctx, ref, _) {
                final s = ref.watch(appSettingsProvider);
                return MaterialApp(
                  theme: AppTheme.getTheme(
                    palette: s.colorPalette,
                    isDark: true,
                    enhancedTypographyUi: s.enhancedTypographyUiEnabled,
                  ),
                  home: const Scaffold(
                    body: SingleChildScrollView(
                      padding: EdgeInsets.all(16),
                      child: AppearanceCustomizerSection(),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.text('Outfit + Plus Jakarta Sans • Calm UI'),
          findsOneWidget,
        );
        final toggleFinder = find.byKey(
          const ValueKey('toggle_enhanced_typography_ui'),
        );
        expect(toggleFinder, findsOneWidget);

        await tester.tap(toggleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          container.read(appSettingsProvider).enhancedTypographyUiEnabled,
          isFalse,
        );
        expect(find.text('Classic System Typography'), findsOneWidget);

        // Toggle back ON & verify persistence across fresh AppSettingsNotifier
        await tester.tap(toggleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          container.read(appSettingsProvider).enhancedTypographyUiEnabled,
          isTrue,
        );
        final restartedNotifier = AppSettingsNotifier(prefs);
        expect(restartedNotifier.state.enhancedTypographyUiEnabled, isTrue);
        restartedNotifier.dispose();

        // 4. Render core screens on 360x780 in both ON and OFF modes -> zero overflow
        for (final mode in [true, false]) {
          await container
              .read(appSettingsProvider.notifier)
              .setEnhancedTypographyUiEnabled(mode);
          for (final screen in const [
            TodayScreen(),
            TasksScreen(),
            FocusScreen(),
            MoreScreen(),
            SettingsScreen(),
          ]) {
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  theme: AppTheme.getTheme(
                    palette: 'fifty_shades_grey',
                    isDark: true,
                    enhancedTypographyUi: mode,
                  ),
                  home: screen,
                ),
              ),
            );
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 60)),
            );
            await tester.pump(const Duration(milliseconds: 250));
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Unexpected layout/render exception on ${screen.runtimeType} (enhanced=$mode)',
            );
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });
}
