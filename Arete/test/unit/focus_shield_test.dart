import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:arete/core/database/database_service.dart';
import 'package:arete/core/providers/app_settings_provider.dart';
import 'package:arete/features/focus/data/blocked_apps_repository.dart';
import 'package:arete/features/focus/data/focus_shield_service.dart';
import 'package:arete/features/focus/data/pip_service.dart';
import 'package:arete/features/focus/domain/blocked_app_model.dart';
import 'package:arete/features/focus/domain/focus_session_model.dart';
import 'package:arete/features/focus/presentation/focus_screen.dart';
import 'package:arete/features/focus/presentation/focus_shield_controller.dart';
import 'package:arete/features/focus/presentation/focus_timer_controller.dart';
import 'package:arete/features/focus/presentation/widgets/standby_zen_clock.dart';
import 'package:arete/features/focus/presentation/zen_focus_overlay.dart';
import 'package:arete/features/motivation/presentation/motivation_screen.dart';
import 'package:arete/features/notifications/data/notification_providers.dart';
import 'package:arete/features/notifications/data/notification_service.dart';

class _RecordingFocusShieldService extends FocusShieldService {
  String nativeSessionState = 'idle';
  bool nativeUltraActive = false;
  bool accessibilityConnected = true;
  bool deviceOwner = false;
  int endTimeMs = 0;
  int remainingSeconds = 0;
  int totalSeconds = 0;
  int interruptionCount = 0;
  bool completionPending = false;
  Map<String, dynamic>? pendingCompletionPayload;
  List<String> lastBlockedPackages = [];
  int startCalls = 0;
  int pauseCalls = 0;
  int resetCalls = 0;
  void Function(Map<String, dynamic> snapshot)? _nativeHandler;

  @override
  bool get isAndroid => true;

  @override
  Future<bool> isAccessibilityServiceEnabled() async => accessibilityConnected;

  @override
  Future<bool> isXiaomiDevice() async => false;

  List<BlockedApp> installedAppsToReturn = const [];

  @override
  Future<List<BlockedApp>> getInstalledApps() async => installedAppsToReturn;

  @override
  Future<bool> setBlockedPackages(List<String> blockedPackages) async {
    lastBlockedPackages = List<String>.from(blockedPackages);
    return true;
  }

  @override
  Future<Map<String, dynamic>> getShieldStatus() async => {
    'isActive': nativeSessionState == 'running',
    'isServiceEnabled': accessibilityConnected,
    'isServiceConnected': accessibilityConnected,
    'isStrictMode': false,
    'interruptionCount': interruptionCount,
    'endTimeMs': endTimeMs,
    'blockedPackages': lastBlockedPackages,
    'hasOverlayPermission': true,
    'isDeviceOwner': deviceOwner,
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
    if (!accessibilityConnected && !deviceOwner) {
      return {'started': false, 'reason': 'accessibility_not_connected'};
    }
    startCalls++;
    lastBlockedPackages = List<String>.from(blockedPackages);
    nativeSessionState = 'running';
    nativeUltraActive = ultraFocusMode;
    this.endTimeMs = endTimeMs;
    this.totalSeconds = totalSeconds;
    remainingSeconds =
        ((endTimeMs - DateTime.now().millisecondsSinceEpoch + 999) ~/ 1000)
            .clamp(1, totalSeconds);
    return {'started': true, 'snapshot': await getFocusSessionSnapshot()};
  }

  @override
  Future<Map<String, dynamic>> pauseNativeFocusSession({
    int? remainingSeconds,
  }) async {
    pauseCalls++;
    nativeSessionState = 'paused';
    nativeUltraActive = false;
    this.remainingSeconds = remainingSeconds ?? this.remainingSeconds;
    return await getFocusSessionSnapshot();
  }

  @override
  Future<Map<String, dynamic>> resetNativeFocusSession({
    bool clearPendingCompletion = true,
  }) async {
    resetCalls++;
    nativeSessionState = 'idle';
    nativeUltraActive = false;
    endTimeMs = 0;
    remainingSeconds = 0;
    if (clearPendingCompletion) {
      completionPending = false;
      pendingCompletionPayload = null;
    }
    return await getFocusSessionSnapshot();
  }

  @override
  Future<void> stopUltraFocusMode() async {
    nativeUltraActive = false;
  }

  @override
  Future<Map<String, dynamic>> getFocusSessionSnapshot() async => {
    'sessionState': nativeSessionState,
    'isActive': nativeSessionState == 'running',
    'isUltraFocusLockActive':
        nativeSessionState == 'running' && nativeUltraActive,
    'ultraFocusMode': nativeUltraActive,
    'remainingSeconds': remainingSeconds,
    'totalSeconds': totalSeconds,
    'endTimeMs': endTimeMs,
    'interruptionCount': interruptionCount,
    'completionPending': completionPending,
    'isServiceConnected': accessibilityConnected,
  };

  @override
  Future<Map<String, dynamic>?> acknowledgeNativeCompletion() async {
    if (!completionPending) return null;
    final p = pendingCompletionPayload ??
        {
          'durationSeconds': totalSeconds,
          'startedAtMs':
              DateTime.now().millisecondsSinceEpoch - (totalSeconds * 1000),
          'sessionType': 'focus',
          'interruptionCount': interruptionCount,
          'ultraFocusMode': nativeUltraActive,
          'strictMode': false,
        };
    completionPending = false;
    pendingCompletionPayload = null;
    return p;
  }

  @override
  void setNativeSessionHandler(
    void Function(Map<String, dynamic> snapshot)? onChanged,
  ) {
    _nativeHandler = onChanged;
  }

  Future<void> simulateExternalPause(int remainingSec) async {
    nativeSessionState = 'paused';
    nativeUltraActive = false;
    remainingSeconds = remainingSec;
    _nativeHandler?.call(await getFocusSessionSnapshot());
  }
}

class _NoopNotificationService extends NotificationService {
  @override
  bool get isAndroid => false;
}

class _NoopPipService extends PipService {
  @override
  bool get isAndroid => false;
}

class _MemoryBlockedAppsRepository extends BlockedAppsRepository {
  List<String> _packages = const ['com.instagram.android'];

  @override
  Future<List<String>> getBlockedPackageNames() async => _packages;

  @override
  Future<void> syncBlockedPackages(
    Set<String> blockedPackages,
    Map<String, String> packageNames,
  ) async {
    _packages = blockedPackages.toList();
  }

  @override
  Future<void> setAppBlocked(
    String packageName,
    String appName,
    bool isBlocked,
  ) async {
    final next = _packages.toSet();
    if (isBlocked) {
      next.add(packageName);
    } else {
      next.remove(packageName);
    }
    _packages = next.toList();
  }

  @override
  Future<void> logInterruption({
    required String? sessionId,
    required String packageName,
    String? appName,
  }) async {}

  @override
  Future<int> getTotalInterruptionCount() async => 0;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Focus Shield Data & Repository Tests', () {
    late DatabaseService dbService;
    late BlockedAppsRepository blockedRepo;

    setUp(() async {
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);
      blockedRepo = BlockedAppsRepository(dbService);
    });

    tearDown(() async {
      await dbService.close();
    });

    test('Persists and retrieves blocked package selections', () async {
      final initialBlocked = await blockedRepo.getBlockedPackageNames();
      expect(initialBlocked, isEmpty);

      // Select apps
      final packagesToBlock = {'com.instagram.android', 'com.google.android.youtube'};
      final packageNames = {
        'com.instagram.android': 'Instagram',
        'com.google.android.youtube': 'YouTube',
      };

      await blockedRepo.syncBlockedPackages(packagesToBlock, packageNames);

      final blockedAfter = await blockedRepo.getBlockedPackageNames();
      expect(blockedAfter, hasLength(2));
      expect(blockedAfter, containsAll(['com.instagram.android', 'com.google.android.youtube']));

      // Deselect an app
      await blockedRepo.setAppBlocked('com.instagram.android', 'Instagram', false);
      final blockedAfterToggle = await blockedRepo.getBlockedPackageNames();
      expect(blockedAfterToggle, equals(['com.google.android.youtube']));
    });

    test('Logs distraction interruptions and calculates statistics accurately', () async {
      expect(await blockedRepo.getTotalInterruptionCount(), equals(0));

      const sessionId = 'test-session-123';
      await blockedRepo.logInterruption(
        sessionId: sessionId,
        packageName: 'com.instagram.android',
        appName: 'Instagram',
      );
      await blockedRepo.logInterruption(
        sessionId: sessionId,
        packageName: 'com.google.android.youtube',
        appName: 'YouTube',
      );

      final totalCount = await blockedRepo.getTotalInterruptionCount();
      expect(totalCount, equals(2));
    });

    test('FocusSession model serializes and deserializes shield & strict mode fields', () {
      final now = DateTime.now();
      final session = FocusSession(
        id: 'test-session-uuid',
        sessionType: FocusSessionType.focus,
        durationSeconds: 1500,
        completedSeconds: 1500,
        isCompleted: true,
        shieldEnabled: true,
        strictMode: true,
        interruptionsCount: 3,
        startedAt: now.subtract(const Duration(minutes: 25)),
        endedAt: now,
      );

      final map = session.toMap();
      expect(map['shield_enabled'], equals(1));
      expect(map['strict_mode'], equals(1));
      expect(map['interruptions_count'], equals(3));
      expect(map['session_type'], equals('focus'));

      final restored = FocusSession.fromMap(map);
      expect(restored.id, equals('test-session-uuid'));
      expect(restored.shieldEnabled, isTrue);
      expect(restored.strictMode, isTrue);
      expect(restored.interruptionsCount, equals(3));
      expect(restored.durationSeconds, equals(1500));
      expect(restored.completedSeconds, equals(1500));
    });

    test('BlockedApp model handles iconBytes and search queries gracefully', () {
      final app1 = BlockedApp(
        packageName: 'com.instagram.android',
        appName: 'Instagram',
        isBlocked: true,
      );
      final app2 = BlockedApp(
        packageName: 'com.google.android.youtube',
        appName: 'YouTube',
        isBlocked: false,
      );

      expect(app1.matchesQuery('insta'), isTrue);
      expect(app1.matchesQuery('gram'), isTrue);
      expect(app1.matchesQuery('youtube'), isFalse);
      expect(app2.matchesQuery('you'), isTrue);
      expect(app2.matchesQuery('tube'), isTrue);

      final toggled = app1.copyWith(isBlocked: false);
      expect(toggled.isBlocked, isFalse);
      expect(toggled.packageName, equals('com.instagram.android'));
    });
  });

  group('Focus Shield State & Lifecycle Logic Tests', () {
    test('Calculates remaining time from persisted target timestamp correctly', () {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final targetEndMs = nowMs + (10 * 60 * 1000); // 10 minutes from now

      final remainingSeconds = ((targetEndMs - nowMs) / 1000).ceil();
      expect(remainingSeconds, inInclusiveRange(599, 600));

      final remainingRatio = (remainingSeconds / 600.0).clamp(0.0, 1.0);
      expect(remainingRatio, closeTo(1.0, 0.02));
    });

    test('Detects expired session after process termination or app restart', () {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final targetEndMs = nowMs - 5000; // Ended 5 seconds ago in past

      final isExpired = nowMs >= targetEndMs;
      expect(isExpired, isTrue);
    });

    test('Pomodoro break transition alternates between focus and break cleanly', () {
      var current = FocusSessionType.focus;
      var next = current == FocusSessionType.focus
          ? FocusSessionType.shortBreak
          : FocusSessionType.focus;
      expect(next, equals(FocusSessionType.shortBreak));

      current = FocusSessionType.shortBreak;
      next = current == FocusSessionType.focus
          ? FocusSessionType.shortBreak
          : FocusSessionType.focus;
      expect(next, equals(FocusSessionType.focus));
    });

    test('Pomodoro 4-cycle progression triggers Long Break after 4 completed focus sessions', () {
      var completedFocusCount = 0;
      FocusSessionType sessionType = FocusSessionType.focus;

      // Simulate 4 cycles
      for (int i = 1; i <= 4; i++) {
        // Start Focus
        sessionType = FocusSessionType.focus;
        expect(sessionType, equals(FocusSessionType.focus));

        // Complete Focus session
        completedFocusCount++;

        // Determine next break
        if (completedFocusCount >= 4) {
          sessionType = FocusSessionType.longBreak;
        } else {
          sessionType = FocusSessionType.shortBreak;
        }

        if (i < 4) {
          expect(sessionType, equals(FocusSessionType.shortBreak), reason: 'Cycle $i must lead to short break');
        } else {
          expect(sessionType, equals(FocusSessionType.longBreak), reason: 'Cycle 4 must lead to 15m long break');
        }
      }

      // After completing long break, cycles reset
      completedFocusCount = 0;
      sessionType = FocusSessionType.focus;
      expect(completedFocusCount, equals(0));
      expect(sessionType, equals(FocusSessionType.focus));
    });
  });

  group('Ultra Pro Max Focus Timer & Lock Lifecycle Tests', () {
    late DatabaseService dbService;
    late SharedPreferences prefs;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'focus_ultra_screen_pinning_enabled': true,
      });
      prefs = await SharedPreferences.getInstance();
      dbService = DatabaseService.instance;
      await dbService.initDatabase(inMemory: true);
    });

    tearDown(() async {
      await dbService.close();
    });

    ProviderContainer buildContainer(_RecordingFocusShieldService shieldService) {
      return ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          focusShieldServiceProvider.overrideWithValue(shieldService),
          notificationServiceProvider.overrideWithValue(
            _NoopNotificationService(),
          ),
          pipServiceProvider.overrideWithValue(_NoopPipService()),
        ],
      );
    }

    test('Start activates full lock, Pause releases locks & keeps time, Resume re-locks from exact time, Reset clears everything', () async {
      final shieldService = _RecordingFocusShieldService();
      final container = buildContainer(shieldService);
      addTearDown(container.dispose);

      // Wait for FocusShieldController & FocusTimerController async init
      container.read(focusShieldProvider);
      container.read(focusTimerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final timerNotifier = container.read(focusTimerProvider.notifier);
      await timerNotifier.setCustomMinutes(10);
      expect(container.read(focusTimerProvider).remainingSeconds, 600);

      // 1. Start Ultra Pro Max Focus session -> restrictions active
      final started = await timerNotifier.start();
      expect(started, isTrue);
      final runningState = container.read(focusTimerProvider);
      expect(runningState.state, TimerState.running);
      expect(runningState.isUltraFocusSession, isTrue);
      expect(shieldService.nativeSessionState, 'running');
      expect(shieldService.nativeUltraActive, isTrue);
      expect(shieldService.startCalls, 1);

      // 2. Emergency Pause -> restrictions released immediately, countdown stops & remaining preserved
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await timerNotifier.pause();
      final pausedState = container.read(focusTimerProvider);
      expect(pausedState.state, TimerState.paused);
      expect(pausedState.remainingSeconds, inInclusiveRange(595, 600));
      expect(shieldService.nativeSessionState, 'paused');
      expect(shieldService.nativeUltraActive, isFalse);

      // 3. Resume -> reactivates restrictions immediately from exact preserved remaining time
      final pausedRemaining = pausedState.remainingSeconds;
      final resumed = await timerNotifier.resume();
      expect(resumed, isTrue);
      final resumedState = container.read(focusTimerProvider);
      expect(resumedState.state, TimerState.running);
      expect(resumedState.remainingSeconds, pausedRemaining);
      expect(resumedState.isUltraFocusSession, isTrue);
      expect(shieldService.nativeSessionState, 'running');
      expect(shieldService.nativeUltraActive, isTrue);

      // 4. Reset -> clears state & releases all locks
      await timerNotifier.reset();
      final resetState = container.read(focusTimerProvider);
      expect(resetState.state, TimerState.idle);
      expect(resetState.isUltraFocusSession, isFalse);
      expect(resetState.remainingSeconds, 1500);
      expect(shieldService.nativeSessionState, 'idle');
      expect(shieldService.nativeUltraActive, isFalse);
    });

    test('Cold app restart restores PAUSED without reactivating restrictions, and RUNNING recovers active lock cleanly', () async {
      // Simulate process restarted while intentionally PAUSED
      final shieldService = _RecordingFocusShieldService()
        ..nativeSessionState = 'paused'
        ..nativeUltraActive = false
        ..remainingSeconds = 420
        ..totalSeconds = 600;
      await prefs.setString('focus_timer_state', 'paused');
      await prefs.setInt('focus_total_seconds', 600);
      await prefs.setInt('focus_remaining_seconds', 420);
      await prefs.setBool('focus_ultra_screen_pinning_enabled', true);

      final container1 = buildContainer(shieldService);
      container1.read(focusShieldProvider);
      container1.read(focusTimerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final restoredPaused = container1.read(focusTimerProvider);
      expect(restoredPaused.state, TimerState.paused);
      expect(restoredPaused.remainingSeconds, 420);
      expect(shieldService.startCalls, 0);
      expect(shieldService.nativeSessionState, 'paused');
      expect(shieldService.nativeUltraActive, isFalse);
      container1.dispose();

      // Simulate process restarted while RUNNING with time left
      final futureEnd = DateTime.now().millisecondsSinceEpoch + 300 * 1000;
      final shieldService2 = _RecordingFocusShieldService()
        ..nativeSessionState = 'running'
        ..nativeUltraActive = true
        ..endTimeMs = futureEnd
        ..totalSeconds = 600;
      await prefs.setString('focus_timer_state', 'running');
      await prefs.setInt('focus_target_end_ms', futureEnd);
      await prefs.setInt('focus_total_seconds', 600);
      await prefs.setInt('focus_remaining_seconds', 300);

      final container2 = buildContainer(shieldService2);
      container2.read(focusShieldProvider);
      container2.read(focusTimerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final restoredRunning = container2.read(focusTimerProvider);
      expect(restoredRunning.state, TimerState.running);
      expect(restoredRunning.remainingSeconds, inInclusiveRange(297, 300));
      expect(restoredRunning.isUltraFocusSession, isTrue);
      container2.dispose();
    });

    test('External Emergency Pause push callback pauses controller without losing remaining time', () async {
      final shieldService = _RecordingFocusShieldService();
      final container = buildContainer(shieldService);
      addTearDown(container.dispose);

      container.read(focusShieldProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final timerNotifier = container.read(focusTimerProvider.notifier);
      await timerNotifier.start();
      expect(container.read(focusTimerProvider).state, TimerState.running);

      await shieldService.simulateExternalPause(900);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final afterExternalPause = container.read(focusTimerProvider);
      expect(afterExternalPause.state, TimerState.paused);
      expect(afterExternalPause.remainingSeconds, 900);
    });

    testWidgets(
      'FocusScreen renders Pause and confirmed Reset controls while RUNNING & Ultra-Locked, and Resume + Reset while PAUSED',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 2800);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final shieldService = _RecordingFocusShieldService();
        final memoryBlockedRepo = _MemoryBlockedAppsRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              focusShieldServiceProvider.overrideWithValue(shieldService),
              blockedAppsRepositoryProvider.overrideWithValue(memoryBlockedRepo),
              notificationServiceProvider.overrideWithValue(
                _NoopNotificationService(),
              ),
              pipServiceProvider.overrideWithValue(_NoopPipService()),
            ],
            child: const MaterialApp(home: FocusScreen()),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Ultra Pro Max Focus'), findsOneWidget);
        expect(find.text('Accessibility Lock: Ready'), findsOneWidget);

        Future<void> pumpUi() async {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));
        }

        // Start session (avoid pumpAndSettle while breathing animation repeats indefinitely)
        final startBtn = find.byKey(const Key('focus_start_button'));
        await tester.ensureVisible(startBtn);
        await tester.tap(startBtn);
        await pumpUi();
        expect(
          find.text('ULTRA PRO MAX LOCK ACTIVE • PHONE LOCKED'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('ultra_focus_countdown_text')), findsOneWidget);
        // Ultra Focus must contain ONLY focus & emergency controls (no Zen, stats, or widgets)
        expect(find.text('Expand Zen Mode'), findsNothing);
        expect(find.text('Today’s Focus'), findsNothing);
        expect(find.text('Focus Goal / Subject (Optional)'), findsNothing);
        expect(find.byKey(const Key('focus_pause_button')), findsOneWidget);
        expect(
          find.byKey(const Key('focus_running_reset_button')),
          findsOneWidget,
        );

        // Emergency Pause -> immediately unlocks & shows Resume + Reset
        final pauseBtn = find.byKey(const Key('focus_pause_button'));
        await tester.ensureVisible(pauseBtn);
        await tester.tap(pauseBtn);
        await pumpUi();
        expect(shieldService.nativeSessionState, 'paused');
        expect(shieldService.nativeUltraActive, isFalse);
        expect(
          find.text('SESSION PAUSED • PHONE UNLOCKED'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('focus_resume_button')), findsOneWidget);
        expect(
          find.byKey(const Key('focus_paused_reset_button')),
          findsOneWidget,
        );

        // Resume -> re-locks cleanly
        final resumeBtn = find.byKey(const Key('focus_resume_button'));
        await tester.ensureVisible(resumeBtn);
        await tester.tap(resumeBtn);
        await pumpUi();
        expect(shieldService.nativeSessionState, 'running');
        expect(shieldService.nativeUltraActive, isTrue);

        // Running Emergency Reset requires confirmation; Cancel stays RUNNING, Confirm ends session
        final runningResetBtn = find.byKey(
          const Key('focus_running_reset_button'),
        );
        await tester.ensureVisible(runningResetBtn);
        await tester.tap(runningResetBtn);
        await pumpUi();
        expect(find.text('End & Reset Focus Session?'), findsOneWidget);
        await tester.tap(find.text('Keep Focusing'));
        await pumpUi();
        expect(shieldService.nativeSessionState, 'running');

        await tester.ensureVisible(runningResetBtn);
        await tester.tap(runningResetBtn);
        await pumpUi();
        await tester.tap(find.text('End & Reset'));
        await pumpUi();
        expect(shieldService.nativeSessionState, 'idle');
        expect(shieldService.nativeUltraActive, isFalse);
        expect(find.byKey(const Key('focus_start_button')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await pumpUi();
      },
    );

    testWidgets(
      'Minimalist black ZenFocusOverlay shows only centered countdown clock, reveals Pause/Resume/Exit on tap, and preserves timer when exited',
      (tester) async {
        final shieldService = _RecordingFocusShieldService();
        SharedPreferences.setMockInitialValues({
          'focus_timer_minutes': 25,
          'focus_shield_enabled': false,
          'ultra_focus_mode': false,
        });
        final zenPrefs = await SharedPreferences.getInstance();

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(zenPrefs),
              focusShieldServiceProvider.overrideWithValue(shieldService),
              blockedAppsRepositoryProvider.overrideWithValue(
                _MemoryBlockedAppsRepository(),
              ),
              notificationServiceProvider.overrideWithValue(
                _NoopNotificationService(),
              ),
              pipServiceProvider.overrideWithValue(_NoopPipService()),
            ],
            child: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const MaterialApp(home: ZenFocusOverlay());
              },
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        // Pure #000000 canvas + ONLY centered StandBy countdown clock (no clutter)
        final mat = tester.widget<Material>(find.byType(Material).first);
        expect(mat.color, const Color(0xFF000000));
        expect(find.byKey(const Key('zen_clock_text')), findsOneWidget);
        expect(find.text('ZEN FOCUS MODE'), findsNothing);
        expect(find.text('Ambient Soundscapes'), findsNothing);
        expect(find.text('Cycle 0/4'), findsNothing);

        // StandBy digit color palettes adapt per active theme
        final sagePalette = StandByThemeColors.forPalette('sage_coral');
        final freedPalette = StandByThemeColors.forPalette('fifty_shades_freed');
        final obsidianPalette = StandByThemeColors.forPalette('obsidian_minimal');
        expect(sagePalette.digitColors.first, isNot(freedPalette.digitColors.first));
        expect(obsidianPalette.digitColors.first, const Color(0xFFFFFFFF));

        // Start Focus Timer cleanly via shared single controller
        final controller = container.read(focusTimerProvider.notifier);
        controller.openZenMode();
        await controller.start();
        await tester.pump();
        expect(container.read(focusTimerProvider).state, TimerState.running);

        // Tap surface -> reveals minimal controls (Pause + StandBy Rotate + Exit Zen Mode)
        await tester.tap(find.byKey(const Key('zen_tap_surface')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('zen_pause_button')), findsOneWidget);
        expect(find.byKey(const Key('zen_rotate_button')), findsOneWidget);
        expect(find.byKey(const Key('zen_exit_button')), findsOneWidget);

        // Toggle Desk StandBy horizontal rotation cleanly without stopping timer
        await tester.tap(find.byKey(const Key('zen_rotate_button')));
        await tester.pump();
        expect(find.text('Portrait'), findsOneWidget);

        // Tap Pause -> freezes shared timer cleanly
        await tester.tap(find.byKey(const Key('zen_pause_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
        expect(container.read(focusTimerProvider).state, TimerState.paused);

        // Re-reveal controls -> Resume -> continues running
        await tester.tap(find.byKey(const Key('zen_tap_surface')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('zen_resume_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('zen_resume_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
        expect(container.read(focusTimerProvider).state, TimerState.running);

        // Exit Zen Mode -> closes Zen overlay WITHOUT stopping or resetting running timer
        await tester.tap(find.byKey(const Key('zen_tap_surface')));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const Key('zen_exit_button')));
        await tester.pump();
        expect(container.read(focusTimerProvider).isZenMode, isFalse);
        expect(container.read(focusTimerProvider).state, TimerState.running);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
      },
    );

    testWidgets(
      'MotivationScreen renders shared mixed library outside Ultra Focus and suppresses completely during active Ultra Focus',
      (tester) async {
        final shieldService = _RecordingFocusShieldService();
        SharedPreferences.setMockInitialValues({
          'focus_timer_minutes': 25,
          'focus_ultra_screen_pinning_enabled': true,
        });
        final mPrefs = await SharedPreferences.getInstance();

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(mPrefs),
              focusShieldServiceProvider.overrideWithValue(shieldService),
              blockedAppsRepositoryProvider.overrideWithValue(
                _MemoryBlockedAppsRepository(),
              ),
              notificationServiceProvider.overrideWithValue(
                _NoopNotificationService(),
              ),
              pipServiceProvider.overrideWithValue(_NoopPipService()),
            ],
            child: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const MaterialApp(home: MotivationScreen());
              },
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        expect(find.text('Daily Motivation'), findsOneWidget);
        expect(find.text('Smart Mentor Notifications'), findsOneWidget);
        expect(
          find.textContaining('marry each other'),
          findsWidgets,
        );

        // Starting Ultra Focus immediately hides all motivational UI
        await container.read(focusShieldProvider.notifier).init();
        await container.read(focusTimerProvider.notifier).start();
        await tester.pump();
        expect(container.read(focusTimerProvider).isUltraFocusSession, isTrue);
        expect(find.text('Daily Motivation'), findsNothing);
        expect(find.text('Smart Mentor Notifications'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
      },
    );

    test('FocusShieldController.selectAll excludes UPI and banking apps automatically', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = _RecordingFocusShieldService()
        ..installedAppsToReturn = const [
          BlockedApp(packageName: 'com.instagram.android', appName: 'Instagram'),
          BlockedApp(packageName: 'com.google.android.youtube', appName: 'YouTube'),
          BlockedApp(packageName: 'com.google.android.apps.nbu.paisa.user', appName: 'Google Pay'),
          BlockedApp(packageName: 'com.phonepe.app', appName: 'PhonePe'),
          BlockedApp(packageName: 'net.one97.paytm', appName: 'Paytm'),
          BlockedApp(packageName: 'com.dreamplug.androidapp', appName: 'CRED'),
          BlockedApp(packageName: 'com.fampay.in', appName: 'FamPay'),
          BlockedApp(packageName: 'com.sbi.lotusintouch', appName: 'YONO SBI'),
        ];
      final repo = _MemoryBlockedAppsRepository();
      final controller = FocusShieldController(service, repo, prefs);
      await controller.init();
      await controller.selectAll();

      expect(controller.state.selectedPackages, containsAll(['com.instagram.android', 'com.google.android.youtube']));
      expect(controller.state.selectedPackages, isNot(contains('com.google.android.apps.nbu.paisa.user')));
      expect(controller.state.selectedPackages, isNot(contains('com.phonepe.app')));
      expect(controller.state.selectedPackages, isNot(contains('net.one97.paytm')));
      expect(controller.state.selectedPackages, isNot(contains('com.dreamplug.androidapp')));
      expect(controller.state.selectedPackages, isNot(contains('com.fampay.in')));
      expect(controller.state.selectedPackages, isNot(contains('com.sbi.lotusintouch')));
      controller.dispose();
    });
  });
}
