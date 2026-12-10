import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../data/blocked_apps_repository.dart';
import '../data/focus_repository.dart';
import '../data/focus_shield_service.dart';
import '../data/pip_service.dart';
import '../domain/focus_session_model.dart';
import 'focus_shield_controller.dart';
import '../../notifications/data/notification_providers.dart';

enum TimerState { idle, running, paused, completed }

class FocusTimerState {
  final TimerState state;
  final FocusSessionType sessionType;
  final int totalSeconds;
  final int remainingSeconds;
  final String? linkedTaskId;
  final String? linkedGoalId;
  final DateTime? startedAt;
  final int completedCycles; // 0 to 4 completed focus sessions in current block
  final bool isZenMode; // Fullscreen immersive Zen overlay active
  final bool autoStartNextPhase;
  final bool isUltraFocusSession;

  const FocusTimerState({
    this.state = TimerState.idle,
    this.sessionType = FocusSessionType.focus,
    this.totalSeconds = 25 * 60,
    this.remainingSeconds = 25 * 60,
    this.linkedTaskId,
    this.linkedGoalId,
    this.startedAt,
    this.completedCycles = 0,
    this.isZenMode = false,
    this.autoStartNextPhase = false,
    this.isUltraFocusSession = false,
  });

  /// Remaining ratio for countdown ring (starts at 1.0, depletes to 0.0 as timer gets over)
  double get remainingRatio => totalSeconds > 0
      ? (remainingSeconds / totalSeconds).clamp(0.0, 1.0)
      : 0.0;

  /// Elapsed ratio (starts at 0.0, reaches 1.0 at completion)
  double get elapsedRatio => totalSeconds > 0
      ? ((totalSeconds - remainingSeconds) / totalSeconds).clamp(0.0, 1.0)
      : 0.0;

  double get progressRatio => remainingRatio;

  FocusTimerState copyWith({
    TimerState? state,
    FocusSessionType? sessionType,
    int? totalSeconds,
    int? remainingSeconds,
    String? linkedTaskId,
    bool clearLinkedTask = false,
    String? linkedGoalId,
    bool clearLinkedGoal = false,
    DateTime? startedAt,
    int? completedCycles,
    bool? isZenMode,
    bool? autoStartNextPhase,
    bool? isUltraFocusSession,
  }) {
    return FocusTimerState(
      state: state ?? this.state,
      sessionType: sessionType ?? this.sessionType,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      linkedTaskId: clearLinkedTask ? null : (linkedTaskId ?? this.linkedTaskId),
      linkedGoalId: clearLinkedGoal ? null : (linkedGoalId ?? this.linkedGoalId),
      startedAt: startedAt ?? this.startedAt,
      completedCycles: completedCycles ?? this.completedCycles,
      isZenMode: isZenMode ?? this.isZenMode,
      autoStartNextPhase: autoStartNextPhase ?? this.autoStartNextPhase,
      isUltraFocusSession: isUltraFocusSession ?? this.isUltraFocusSession,
    );
  }
}

class FocusTimerController extends StateNotifier<FocusTimerState>
    with WidgetsBindingObserver {
  static const _keyTimerState = 'focus_timer_state';
  static const _keySessionType = 'focus_session_type';
  static const _keyTargetEndMs = 'focus_target_end_ms';
  static const _keyRemainingSeconds = 'focus_remaining_seconds';
  static const _keyTotalSeconds = 'focus_total_seconds';
  static const _keyLinkedTaskId = 'focus_linked_task_id';
  static const _keyLinkedGoalId = 'focus_linked_goal_id';
  static const _keyStartedAt = 'focus_started_at';
  static const _keyCompletedCycles = 'focus_completed_cycles';
  static const _keyAutoStart = 'focus_auto_start_next_phase';
  static const _keyUltraFocusMode = 'focus_ultra_screen_pinning_enabled';

  final Ref _ref;
  Timer? _ticker;
  int? _runningTargetEndMs;
  bool _isStarting = false;
  bool _isResyncing = false;
  bool _hasUserOrExternalMutation = false;

  FocusTimerController(this._ref) : super(const FocusTimerState()) {
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
    _initFromPreferences();
    try {
      _ref.read(pipServiceProvider).setPipModeHandler((_) {}, (action) {
        if (action == 'pause') {
          pause();
        } else if (action == 'resume') {
          resume();
        }
      });
    } catch (_) {}
    try {
      _ref.read(focusShieldServiceProvider).setNativeSessionHandler(
            _handleNativeSnapshot,
          );
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncWithNativeState());
    }
  }

  SharedPreferences? get _prefs => _ref.read(sharedPreferencesProvider);
  AppSettings get _settings => _ref.read(appSettingsProvider);

  int _getDurationForType(FocusSessionType type) {
    switch (type) {
      case FocusSessionType.focus:
        return _settings.defaultFocusMinutes * 60;
      case FocusSessionType.shortBreak:
        return _settings.defaultShortBreakMinutes * 60;
      case FocusSessionType.longBreak:
        return _settings.defaultLongBreakMinutes * 60;
    }
  }

  Future<void> _initFromPreferences() async {
    final prefs = _prefs;
    final defaultSec = _getDurationForType(FocusSessionType.focus);

    if (prefs == null) {
      state = state.copyWith(
        totalSeconds: defaultSec,
        remainingSeconds: defaultSec,
      );
      return;
    }

    final savedStateStr = prefs.getString(_keyTimerState);
    final savedTypeStr = prefs.getString(_keySessionType);
    final sessionType = savedTypeStr != null
        ? FocusSessionType.fromString(savedTypeStr)
        : FocusSessionType.focus;

    final totalSeconds =
        prefs.getInt(_keyTotalSeconds) ?? _getDurationForType(sessionType);
    final taskId = prefs.getString(_keyLinkedTaskId);
    final goalId = prefs.getString(_keyLinkedGoalId);
    final startedAtStr = prefs.getString(_keyStartedAt);
    final startedAt = startedAtStr != null
        ? DateTime.tryParse(startedAtStr)
        : null;
    final completedCycles = prefs.getInt(_keyCompletedCycles) ?? 0;
    final autoStart = prefs.getBool(_keyAutoStart) ?? false;
    final ultraFocusMode = prefs.getBool(_keyUltraFocusMode) ?? false;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final prefEndMs = prefs.getInt(_keyTargetEndMs) ?? 0;

    // Emit initial persisted state synchronously BEFORE async channel calls so Frame 0
    // (and existing headless widget tests) reflect persisted timer state without flicker.
    if (savedStateStr == 'running' && prefEndMs > nowMs) {
      final initialRem = ((prefEndMs - nowMs + 999) ~/ 1000).clamp(1, totalSeconds);
      _runningTargetEndMs = prefEndMs;
      state = FocusTimerState(
        state: TimerState.running,
        sessionType: sessionType,
        totalSeconds: totalSeconds,
        remainingSeconds: initialRem,
        linkedTaskId: taskId,
        linkedGoalId: goalId,
        startedAt: startedAt,
        completedCycles: completedCycles,
        autoStartNextPhase: autoStart,
        isUltraFocusSession:
            ultraFocusMode && sessionType == FocusSessionType.focus,
      );
    } else if (savedStateStr == 'paused') {
      final initialRem =
          (prefs.getInt(_keyRemainingSeconds) ?? totalSeconds).clamp(
            1,
            totalSeconds,
          );
      state = FocusTimerState(
        state: TimerState.paused,
        sessionType: sessionType,
        totalSeconds: totalSeconds,
        remainingSeconds: initialRem,
        linkedTaskId: taskId,
        linkedGoalId: goalId,
        startedAt: startedAt,
        completedCycles: completedCycles,
        autoStartNextPhase: autoStart,
        isUltraFocusSession:
            ultraFocusMode && sessionType == FocusSessionType.focus,
      );
    } else if (savedStateStr != 'running') {
      state = FocusTimerState(
        state: TimerState.idle,
        sessionType: sessionType,
        totalSeconds: totalSeconds,
        remainingSeconds: totalSeconds,
        linkedTaskId: taskId,
        linkedGoalId: goalId,
        completedCycles: completedCycles,
        autoStartNextPhase: autoStart,
      );
    }

    final shieldService = _ref.read(focusShieldServiceProvider);
    final nativeSnap = shieldService.isAndroid
        ? await shieldService.getFocusSessionSnapshot()
        : const <String, dynamic>{};

    if (!mounted || _hasUserOrExternalMutation) {
      if (state.state == TimerState.running && _runningTargetEndMs != null) {
        _startTicker();
      }
      return;
    }

    // 1. Handle session that completed natively while Flutter was suspended/killed
    if (nativeSnap['completionPending'] == true) {
      await _applyNativeCompletion(
        nativeSnap: nativeSnap,
        fallbackType: sessionType,
        fallbackTotalSeconds: totalSeconds,
        fallbackStartedAt: startedAt,
        taskId: taskId,
        goalId: goalId,
        completedCycles: completedCycles,
        autoStart: autoStart,
      );
      return;
    }

    final nativeAvailable = nativeSnap.isNotEmpty;
    final nativeStateStr = nativeSnap['sessionState'] as String?;
    final effectiveStateStr =
        (nativeStateStr == 'paused' || nativeStateStr == 'running')
            ? nativeStateStr!
            : (savedStateStr ?? 'idle');

    if (effectiveStateStr == 'running') {
      final nativeEndMs = (nativeSnap['endTimeMs'] as num?)?.toInt() ?? 0;
      final targetEndMs = nativeEndMs > 0 ? nativeEndMs : prefEndMs;
      final currentMs = DateTime.now().millisecondsSinceEpoch;

      if (targetEndMs <= 0 || currentMs >= targetEndMs) {
        final duration = totalSeconds;
        await shieldService.resetNativeFocusSession(clearPendingCompletion: true);
        await shieldService.stopUltraFocusMode();
        await _logCompletedSession(
          sessionType: sessionType,
          durationSeconds: duration,
          completedSeconds: duration,
          startedAt:
              startedAt ?? DateTime.now().subtract(Duration(seconds: duration)),
          taskId: taskId,
          goalId: goalId,
        );

        final nextType = sessionType == FocusSessionType.focus
            ? (completedCycles + 1 >= 4
                  ? FocusSessionType.longBreak
                  : FocusSessionType.shortBreak)
            : FocusSessionType.focus;
        final nextSec = _getDurationForType(nextType);
        final newCycles = sessionType == FocusSessionType.focus
            ? (completedCycles + 1 >= 4 ? 0 : completedCycles + 1)
            : completedCycles;

        if (!mounted || _hasUserOrExternalMutation) return;
        _runningTargetEndMs = null;
        state = FocusTimerState(
          state: TimerState.completed,
          sessionType: nextType,
          totalSeconds: nextSec,
          remainingSeconds: nextSec,
          completedCycles: newCycles,
          autoStartNextPhase: autoStart,
        );
        await prefs.setInt(_keyCompletedCycles, newCycles);
        await _clearPersistedState();
      } else {
        // Resume seamlessly from exact remaining seconds
        final remaining = ((targetEndMs - currentMs + 999) ~/ 1000).clamp(1, totalSeconds);
        final effectiveUltra =
            (ultraFocusMode || nativeSnap['ultraFocusMode'] == true) &&
                sessionType == FocusSessionType.focus;
        if (!mounted || _hasUserOrExternalMutation) return;
        if (nativeAvailable &&
            sessionType == FocusSessionType.focus &&
            shieldService.isAndroid) {
          var alreadyNativeRunning = nativeSnap['sessionState'] == 'running';
          if (!alreadyNativeRunning) {
            final res = await _activateFocusShield(
              targetEndMs,
              ultraFocusOverride: effectiveUltra,
              totalSecondsOverride: totalSeconds,
              startedAtMsOverride: startedAt?.millisecondsSinceEpoch,
            );
            alreadyNativeRunning = res;
          }
          if (!alreadyNativeRunning) {
            // Wait briefly in case AccessibilityService is rebinding right after process start
            await Future<void>.delayed(const Duration(milliseconds: 500));
            if (!mounted || _hasUserOrExternalMutation) return;
            final retryOk = await _activateFocusShield(
              targetEndMs,
              ultraFocusOverride: effectiveUltra,
              totalSecondsOverride: totalSeconds,
              startedAtMsOverride: startedAt?.millisecondsSinceEpoch,
            );
            if (!retryOk) {
              _runningTargetEndMs = null;
              state = state.copyWith(
                state: TimerState.paused,
                remainingSeconds: remaining,
                isUltraFocusSession: effectiveUltra,
              );
              await shieldService.pauseNativeFocusSession(
                remainingSeconds: remaining,
              );
              await shieldService.stopUltraFocusMode();
              await prefs.setString(_keyTimerState, 'paused');
              await prefs.setInt(_keyRemainingSeconds, remaining);
              await prefs.setBool(_keyUltraFocusMode, effectiveUltra);
              return;
            }
          }
        }
        if (!mounted || _hasUserOrExternalMutation) return;
        _runningTargetEndMs = targetEndMs;
        state = FocusTimerState(
          state: TimerState.running,
          sessionType: sessionType,
          totalSeconds: totalSeconds,
          remainingSeconds: remaining,
          linkedTaskId: taskId,
          linkedGoalId: goalId,
          startedAt: startedAt,
          completedCycles: completedCycles,
          autoStartNextPhase: autoStart,
          isUltraFocusSession: effectiveUltra,
          isZenMode: effectiveUltra ? true : false,
        );
        _startTicker();
        _syncNotification(isRunning: true);
        _ref.read(pipServiceProvider).setAutoEnterEnabled(true);
      }
    } else if (effectiveStateStr == 'paused') {
      final nativeRem = (nativeSnap['remainingSeconds'] as num?)?.toInt() ?? 0;
      final remaining = nativeRem > 0
          ? nativeRem
          : (prefs.getInt(_keyRemainingSeconds) ?? totalSeconds);
      final effectiveUltra =
          (ultraFocusMode || nativeSnap['ultraFocusMode'] == true) &&
              sessionType == FocusSessionType.focus;
      if (!mounted || _hasUserOrExternalMutation) return;
      state = FocusTimerState(
        state: TimerState.paused,
        sessionType: sessionType,
        totalSeconds: totalSeconds,
        remainingSeconds: remaining.clamp(1, totalSeconds),
        linkedTaskId: taskId,
        linkedGoalId: goalId,
        startedAt: startedAt,
        completedCycles: completedCycles,
        autoStartNextPhase: autoStart,
        isUltraFocusSession: effectiveUltra,
      );
      // Critical invariant: guarantee no locks re-engage on startup when PAUSED
      if (nativeAvailable && shieldService.isAndroid) {
        await shieldService.stopUltraFocusMode();
      }
    } else {
      if (!mounted || _hasUserOrExternalMutation) return;
      state = FocusTimerState(
        state: TimerState.idle,
        sessionType: sessionType,
        totalSeconds: totalSeconds,
        remainingSeconds: totalSeconds,
        linkedTaskId: taskId,
        linkedGoalId: goalId,
        completedCycles: completedCycles,
        autoStartNextPhase: autoStart,
      );
    }
  }

  void openZenMode() => toggleZenMode(true);
  void closeZenMode() => toggleZenMode(false);

  void toggleZenMode([bool? forceState]) {
    final target = forceState ?? !state.isZenMode;
    if (target &&
        state.isUltraFocusSession &&
        state.state == TimerState.running) {
      // Ultra Focus Mode stays isolated from Zen Mode elements
      return;
    }
    state = state.copyWith(isZenMode: target);
  }

  void toggleAutoStart([bool? value]) {
    final next = value ?? !state.autoStartNextPhase;
    state = state.copyWith(autoStartNextPhase: next);
    _prefs?.setBool(_keyAutoStart, next);
  }

  Future<void> selectSessionType(FocusSessionType type) async {
    if (state.state == TimerState.running) return;
    _hasUserOrExternalMutation = true;
    _ticker?.cancel();

    // If changing away from a focus session that had accumulated time, log it
    if (state.sessionType == FocusSessionType.focus &&
        type != FocusSessionType.focus) {
      final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
      if (elapsedSeconds >= 60) {
        await _logCompletedSession(
          sessionType: FocusSessionType.focus,
          durationSeconds: state.totalSeconds,
          completedSeconds: elapsedSeconds,
          isCompleted: elapsedSeconds >= state.totalSeconds,
          startedAt:
              state.startedAt ??
              DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
          taskId: state.linkedTaskId,
          goalId: state.linkedGoalId,
        );
      }
    }

    final sec = _getDurationForType(type);
    state = state.copyWith(
      state: TimerState.idle,
      sessionType: type,
      totalSeconds: sec,
      remainingSeconds: sec,
      startedAt: null,
      isUltraFocusSession: false,
    );
    await _persistState();
  }

  /// Sets a custom duration in minutes for the active session (1 to 240 mins)
  Future<void> setCustomMinutes(int minutes) async {
    if (state.state == TimerState.running) return;
    _hasUserOrExternalMutation = true;
    _ticker?.cancel();

    // If reconfiguring a focus session that had accumulated time, log it
    if (state.sessionType == FocusSessionType.focus) {
      final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
      if (elapsedSeconds >= 60) {
        await _logCompletedSession(
          sessionType: FocusSessionType.focus,
          durationSeconds: state.totalSeconds,
          completedSeconds: elapsedSeconds,
          isCompleted: elapsedSeconds >= state.totalSeconds,
          startedAt:
              state.startedAt ??
              DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
          taskId: state.linkedTaskId,
          goalId: state.linkedGoalId,
        );
      }
    }

    final clamped = minutes.clamp(1, 240);
    final sec = clamped * 60;
    state = state.copyWith(
      state: TimerState.idle,
      totalSeconds: sec,
      remainingSeconds: sec,
      startedAt: null,
      isUltraFocusSession: false,
    );
    await _persistState();
  }

  /// Nudge duration up or down by delta minutes
  void adjustMinutes(int deltaMinutes) {
    if (state.state == TimerState.running) return;
    final currentMinutes = (state.totalSeconds / 60).round();
    final newMinutes = (currentMinutes + deltaMinutes).clamp(1, 240);
    setCustomMinutes(newMinutes);
  }

  void linkTask({String? taskId, String? goalId}) {
    _hasUserOrExternalMutation = true;
    state = state.copyWith(
      linkedTaskId: taskId,
      clearLinkedTask: taskId == null,
      linkedGoalId: goalId,
      clearLinkedGoal: goalId == null,
    );
    _persistState();
  }

  void _syncNotification({required bool isRunning}) {
    if (!mounted) return;
    try {
      final notifService = _ref.read(notificationServiceProvider);
      notifService.showFocusTimerNotification(
        remainingSeconds: state.remainingSeconds,
        totalSeconds: state.totalSeconds,
        isRunning: isRunning,
        sessionType: state.sessionType.name,
        sessionLabel: state.isUltraFocusSession
            ? 'Ultra Pro Max Focus Lock'
            : (state.linkedTaskId != null ? 'Deep Focus Session' : null),
      );
      _ref
          .read(pipServiceProvider)
          .updateOverlay(
            remainingSeconds: state.remainingSeconds,
            totalSeconds: state.totalSeconds,
            isRunning: isRunning,
            isBreak: state.sessionType != FocusSessionType.focus,
          );
    } catch (_) {}
  }

  Future<bool> start() async {
    _hasUserOrExternalMutation = true;
    if (state.state == TimerState.running) return true;
    if (_isStarting) return false;
    _isStarting = true;

    try {
      final now = DateTime.now();
      final remainingSec = state.remainingSeconds.clamp(1, 240 * 60);
      final targetEndMs = now.millisecondsSinceEpoch + (remainingSec * 1000);
      final shieldService = _ref.read(focusShieldServiceProvider);
      final shieldState = _ref.read(focusShieldProvider);
      final pipService = _ref.read(pipServiceProvider);
      final isFocusPhase = state.sessionType == FocusSessionType.focus;
      final preserveUltraOnResume =
          state.state == TimerState.paused && state.isUltraFocusSession;
      final useUltraFocus =
          isFocusPhase &&
          (shieldState.ultraFocusMode || preserveUltraOnResume) &&
          shieldService.isAndroid;
      final blockedPackages =
          isFocusPhase ? await _resolveBlockedPackages() : const <String>[];
      if (!mounted) return false;
      final needsNativeSession =
          isFocusPhase &&
          shieldService.isAndroid &&
          (useUltraFocus ||
              (shieldState.isShieldEnabled && blockedPackages.isNotEmpty));

      if (needsNativeSession) {
        final startedAt = state.startedAt ?? now;
        final res = await shieldService.startNativeFocusSession(
          blockedPackages: blockedPackages,
          endTimeMs: targetEndMs,
          strictMode: shieldState.strictMode,
          ultraFocusMode: useUltraFocus,
          totalSeconds: state.totalSeconds,
          sessionType: state.sessionType.name,
          sessionLabel: useUltraFocus
              ? 'Ultra Pro Max Focus'
              : 'Deep Focus Session',
          sessionId: const Uuid().v4(),
          startedAtMs: startedAt.millisecondsSinceEpoch,
        );
        if (res['started'] != true) {
          return false;
        }
      } else if (shieldService.isAndroid) {
        await shieldService.resetNativeFocusSession(
          clearPendingCompletion: true,
        );
      }

      if (!mounted) return true;
      _runningTargetEndMs = targetEndMs;
      state = state.copyWith(
        state: TimerState.running,
        remainingSeconds: remainingSec,
        startedAt: state.startedAt ?? now,
        isUltraFocusSession: useUltraFocus,
        isZenMode: isFocusPhase ? true : state.isZenMode,
      );

      _syncNotification(isRunning: true);
      pipService.setAutoEnterEnabled(true);
      await _persistState(targetEndMs: targetEndMs);
      if (!mounted) return true;
      _startTicker();

      return true;
    } finally {
      _isStarting = false;
    }
  }

  Future<List<String>> _resolveBlockedPackages() async {
    final shieldState = _ref.read(focusShieldProvider);
    final repo = _ref.read(blockedAppsRepositoryProvider);
    var pkgs = shieldState.selectedPackages.toList();
    if (pkgs.isEmpty) {
      try {
        pkgs = await repo.getBlockedPackageNames();
      } catch (_) {}
    }
    if (pkgs.isEmpty) {
      pkgs = const [
        'com.instagram.android',
        'com.instagram.lite',
        'com.google.android.youtube',
        'app.revanced.android.youtube',
        'com.vanced.android.youtube',
        'com.reddit.frontpage',
        'com.twitter.android',
        'com.twitter.android.lite',
        'com.facebook.katana',
        'com.facebook.lite',
        'com.snapchat.android',
        'com.dts.freefiremax',
        'com.dts.freefireth',
        'com.pubg.imobile',
        'com.tencent.ig',
        'com.zhiliaoapp.musically',
        'com.ss.android.ugc.trill',
        'tv.twitch.android.app',
      ];
    }
    return pkgs;
  }

  Future<bool> _activateFocusShield(
    int targetEndMs, {
    bool? ultraFocusOverride,
    int? totalSecondsOverride,
    int? startedAtMsOverride,
  }) async {
    try {
      final shieldService = _ref.read(focusShieldServiceProvider);
      if (!shieldService.isAndroid) return true;
      final statusBefore = await shieldService.getShieldStatus();
      if (statusBefore.isEmpty) return true;
      final shieldState = _ref.read(focusShieldProvider);
      final useUltraFocus = ultraFocusOverride ??
          (shieldState.ultraFocusMode || state.isUltraFocusSession);
      final pkgs = await _resolveBlockedPackages();

      if (!useUltraFocus && (!shieldState.isShieldEnabled || pkgs.isEmpty)) {
        return true;
      }

      final res = await shieldService.startNativeFocusSession(
        blockedPackages: pkgs,
        endTimeMs: targetEndMs,
        strictMode: shieldState.strictMode,
        ultraFocusMode: useUltraFocus,
        totalSeconds: totalSecondsOverride ?? state.totalSeconds,
        sessionType: state.sessionType.name,
        sessionLabel:
            useUltraFocus ? 'Ultra Pro Max Focus' : 'Deep Focus Session',
        sessionId: const Uuid().v4(),
        startedAtMs: startedAtMsOverride ??
            state.startedAt?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      );
      return res['started'] == true;
    } catch (e) {
      debugPrint('Error activating Focus Shield: $e');
      return false;
    }
  }

  Future<void> addMinutes(int minutes) async {
    if (state.state == TimerState.completed || state.state == TimerState.idle) {
      return;
    }
    _hasUserOrExternalMutation = true;
    final addedSeconds = minutes * 60;
    final newRemaining = state.remainingSeconds + addedSeconds;
    final newTotal = state.totalSeconds + addedSeconds;
    final targetEndMs = state.state == TimerState.running
        ? DateTime.now().millisecondsSinceEpoch + (newRemaining * 1000)
        : null;
    if (targetEndMs != null) {
      _runningTargetEndMs = targetEndMs;
    }
    state = state.copyWith(
      remainingSeconds: newRemaining,
      totalSeconds: newTotal,
    );
    if (state.state == TimerState.running) {
      _syncNotification(isRunning: true);
    }
    await _persistState(targetEndMs: targetEndMs);
    if (!mounted) return;
    if (state.state == TimerState.running) {
      if (state.sessionType == FocusSessionType.focus && targetEndMs != null) {
        if (!await _activateFocusShield(targetEndMs)) {
          if (!mounted) return;
          await pause();
        }
      }
    }
  }

  Future<void> pause() async {
    if (state.state != TimerState.running) return;
    _hasUserOrExternalMutation = true;
    _ticker?.cancel();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final targetRemaining = _runningTargetEndMs != null
        ? ((_runningTargetEndMs! - nowMs + 999) ~/ 1000)
            .clamp(1, state.totalSeconds)
        : state.remainingSeconds;
    final exactRemaining = targetRemaining < state.remainingSeconds
        ? targetRemaining
        : state.remainingSeconds;
    _runningTargetEndMs = null;

    final shieldService = _ref.read(focusShieldServiceProvider);
    final pipService = _ref.read(pipServiceProvider);
    final isPipActive = _ref.read(pipModeProvider);

    state = state.copyWith(
      state: TimerState.paused,
      remainingSeconds: exactRemaining,
    );
    _syncNotification(isRunning: false);
    if (isPipActive) {
      pipService.exitPip();
    }

    await _persistState();
    await shieldService.pauseNativeFocusSession(
      remainingSeconds: exactRemaining,
    );
    await shieldService.stopUltraFocusMode();
  }

  Future<bool> resume() async {
    if (state.state != TimerState.paused) return false;
    return start();
  }

  Future<void> reset() async {
    _hasUserOrExternalMutation = true;
    _ticker?.cancel();
    _runningTargetEndMs = null;

    final prevSessionType = state.sessionType;
    final prevTotalSeconds = state.totalSeconds;
    final prevRemainingSeconds = state.remainingSeconds;
    final prevStartedAt = state.startedAt;
    final prevTaskId = state.linkedTaskId;
    final prevGoalId = state.linkedGoalId;
    final wasUltra = state.isUltraFocusSession;

    // Immediately reset UI state so the Reset button always responds instantaneously
    final sec = _getDurationForType(prevSessionType);
    state = state.copyWith(
      state: TimerState.idle,
      totalSeconds: sec,
      remainingSeconds: sec,
      startedAt: null,
      isUltraFocusSession: false,
      isZenMode: wasUltra ? false : state.isZenMode,
    );

    final shieldService = _ref.read(focusShieldServiceProvider);
    final pipService = _ref.read(pipServiceProvider);
    final notifService = _ref.read(notificationServiceProvider);
    final isPipActive = _ref.read(pipModeProvider);

    try {
      pipService.setAutoEnterEnabled(false);
      notifService.cancelFocusTimerNotification();
      if (isPipActive) {
        pipService.exitPip();
      }
    } catch (_) {}

    try {
      await shieldService.resetNativeFocusSession(clearPendingCompletion: true);
    } catch (_) {}
    try {
      await shieldService.stopUltraFocusMode();
    } catch (_) {}
    try {
      await _clearPersistedState();
    } catch (_) {}

    if (!mounted) return;

    if (prevSessionType == FocusSessionType.focus) {
      final elapsedSeconds = prevTotalSeconds - prevRemainingSeconds;
      if (elapsedSeconds >= 60) {
        try {
          await _logCompletedSession(
            sessionType: FocusSessionType.focus,
            durationSeconds: prevTotalSeconds,
            completedSeconds: elapsedSeconds,
            isCompleted: elapsedSeconds >= prevTotalSeconds,
            startedAt:
                prevStartedAt ??
                DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
            taskId: prevTaskId,
            goalId: prevGoalId,
          );
        } catch (_) {}
      }
    }
  }

  Future<void> skip() async {
    _hasUserOrExternalMutation = true;
    _ticker?.cancel();
    _runningTargetEndMs = null;
    final shieldService = _ref.read(focusShieldServiceProvider);
    final pipService = _ref.read(pipServiceProvider);
    final notifService = _ref.read(notificationServiceProvider);

    pipService.setAutoEnterEnabled(false);
    notifService.cancelFocusTimerNotification();

    await shieldService.resetNativeFocusSession(clearPendingCompletion: true);
    await shieldService.stopUltraFocusMode();
    if (!mounted) return;

    if (state.sessionType == FocusSessionType.focus) {
      final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
      if (elapsedSeconds >= 60) {
        await _logCompletedSession(
          sessionType: FocusSessionType.focus,
          durationSeconds: state.totalSeconds,
          completedSeconds: elapsedSeconds,
          isCompleted: elapsedSeconds >= state.totalSeconds,
          startedAt:
              state.startedAt ??
              DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
          taskId: state.linkedTaskId,
          goalId: state.linkedGoalId,
        );
        if (!mounted) return;
      }
    }

    FocusSessionType nextType;
    int newCycles = state.completedCycles;

    if (state.sessionType == FocusSessionType.focus) {
      newCycles = state.completedCycles + 1;
      if (newCycles >= 4) {
        nextType = FocusSessionType.longBreak;
        newCycles = 0;
      } else {
        nextType = FocusSessionType.shortBreak;
      }
    } else {
      nextType = FocusSessionType.focus;
    }

    final nextSec = _getDurationForType(nextType);

    state = FocusTimerState(
      state: TimerState.idle,
      sessionType: nextType,
      totalSeconds: nextSec,
      remainingSeconds: nextSec,
      completedCycles: newCycles,
      isZenMode: state.isZenMode,
      autoStartNextPhase: state.autoStartNextPhase,
      linkedTaskId: state.linkedTaskId,
      linkedGoalId: state.linkedGoalId,
    );
    await _prefs?.setInt(_keyCompletedCycles, newCycles);
    await _clearPersistedState();
  }

  void _startTicker() {
    _ticker?.cancel();
    _runningTargetEndMs ??=
        DateTime.now().millisecondsSinceEpoch + (state.remainingSeconds * 1000);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      final targetMs = _runningTargetEndMs;
      if (targetMs == null) {
        timer.cancel();
        return;
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final remaining = ((targetMs - nowMs + 999) ~/ 1000);
      if (remaining <= 0) {
        timer.cancel();
        _runningTargetEndMs = null;
        _onSessionComplete();
      } else if (remaining != state.remainingSeconds) {
        state = state.copyWith(remainingSeconds: remaining.clamp(1, state.totalSeconds));
        _syncNotification(isRunning: true);
      }
    });
  }

  Future<void> _onSessionComplete() async {
    final sessionType = state.sessionType;
    final duration = state.totalSeconds;
    final started =
        state.startedAt ?? DateTime.now().subtract(Duration(seconds: duration));

    final shieldService = _ref.read(focusShieldServiceProvider);
    final shieldState = _ref.read(focusShieldProvider);
    final pipService = _ref.read(pipServiceProvider);
    final notifService = _ref.read(notificationServiceProvider);
    final isPipActiveBefore = _ref.read(pipModeProvider);
    final status = await shieldService.getShieldStatus();
    final interruptions = (status['interruptionCount'] as num? ?? 0).toInt();

    // Check if native background service already completed & posted notification
    final alreadyCompletedNatively =
        shieldService.isAndroid &&
        (await shieldService.acknowledgeNativeCompletion()) != null;

    await shieldService.resetNativeFocusSession(clearPendingCompletion: true);
    await shieldService.stopUltraFocusMode();
    pipService.setAutoEnterEnabled(false);
    notifService.cancelFocusTimerNotification();
    if (!alreadyCompletedNatively) {
      notifService.showFocusCompletionNotification(
        durationMinutes: (duration / 60).round().clamp(1, 480),
        sessionType: sessionType.name,
      );
    }
    if (!mounted) return;

    await _logCompletedSession(
      sessionType: sessionType,
      durationSeconds: duration,
      completedSeconds: duration,
      startedAt: started,
      taskId: state.linkedTaskId,
      goalId: state.linkedGoalId,
      shieldEnabled: shieldState.isShieldEnabled,
      strictMode: shieldState.strictMode,
      interruptionsCount: interruptions,
    );

    try {
      HapticFeedback.heavyImpact();
      HapticFeedback.vibrate();
    } catch (_) {}

    FocusSessionType nextType;
    int newCycles = state.completedCycles;

    if (sessionType == FocusSessionType.focus) {
      newCycles = state.completedCycles + 1;
      if (newCycles >= 4) {
        nextType = FocusSessionType.longBreak;
        newCycles = 0;
      } else {
        nextType = FocusSessionType.shortBreak;
      }
    } else {
      nextType = FocusSessionType.focus;
    }

    final nextSec = _getDurationForType(nextType);
    var willAutoStart = state.autoStartNextPhase;
    var nextUltraFocus = false;
    int? autoStartTargetEndMs;
    if (willAutoStart && nextType == FocusSessionType.focus) {
      autoStartTargetEndMs =
          DateTime.now().millisecondsSinceEpoch + nextSec * 1000;
      nextUltraFocus = shieldState.ultraFocusMode && shieldService.isAndroid;
      if (!await _activateFocusShield(
        autoStartTargetEndMs,
        ultraFocusOverride: nextUltraFocus,
        totalSecondsOverride: nextSec,
        startedAtMsOverride: DateTime.now().millisecondsSinceEpoch,
      )) {
        await shieldService.resetNativeFocusSession(clearPendingCompletion: true);
        await shieldService.stopUltraFocusMode();
        willAutoStart = false;
        nextUltraFocus = false;
        autoStartTargetEndMs = null;
      }
    }

    if (!mounted) return;
    _runningTargetEndMs = autoStartTargetEndMs;
    state = FocusTimerState(
      state: willAutoStart ? TimerState.running : TimerState.completed,
      sessionType: nextType,
      totalSeconds: nextSec,
      remainingSeconds: nextSec,
      completedCycles: newCycles,
      isZenMode: state.isZenMode,
      autoStartNextPhase: state.autoStartNextPhase,
      linkedTaskId: state.linkedTaskId,
      linkedGoalId: state.linkedGoalId,
      isUltraFocusSession: willAutoStart && nextUltraFocus,
    );

    await _prefs?.setInt(_keyCompletedCycles, newCycles);
    if (!mounted) return;

    if (!willAutoStart && isPipActiveBefore) {
      pipService.exitPip();
    }
    await _clearPersistedState();
    if (!mounted) return;

    if (willAutoStart) {
      if (autoStartTargetEndMs != null) {
        await _persistState(targetEndMs: autoStartTargetEndMs);
      }
      if (!mounted) return;
      _startTicker();
    }
  }

  /// Synchronizes Flutter timer state immediately when returning to foreground or when
  /// Emergency Pause / Reset / Background Completion occurs natively.
  Future<void> syncWithNativeState() async {
    if (_isResyncing || !mounted) return;
    final shieldService = _ref.read(focusShieldServiceProvider);
    if (!shieldService.isAndroid) return;
    _isResyncing = true;
    try {
      final snap = await shieldService.getFocusSessionSnapshot();
      await _handleNativeSnapshot(snap);
    } catch (_) {
    } finally {
      _isResyncing = false;
    }
  }

  Future<void> _handleNativeSnapshot(Map<String, dynamic> snap) async {
    if (!mounted || snap.isEmpty) return;
    _hasUserOrExternalMutation = true;

    if (snap['completionPending'] == true) {
      await _applyNativeCompletion(
        nativeSnap: snap,
        fallbackType: state.sessionType,
        fallbackTotalSeconds: state.totalSeconds,
        fallbackStartedAt: state.startedAt,
        taskId: state.linkedTaskId,
        goalId: state.linkedGoalId,
        completedCycles: state.completedCycles,
        autoStart: state.autoStartNextPhase,
      );
      return;
    }

    final nativeState = snap['sessionState'] as String?;
    if (nativeState == 'paused') {
      final nativeRem = (snap['remainingSeconds'] as num?)?.toInt() ?? state.remainingSeconds;
      _ticker?.cancel();
      _runningTargetEndMs = null;
      if (state.state != TimerState.paused || state.remainingSeconds != nativeRem) {
        state = state.copyWith(
          state: TimerState.paused,
          remainingSeconds: nativeRem.clamp(1, state.totalSeconds),
        );
        await _persistState();
      }
    } else if (nativeState == 'running') {
      final endTimeMs = (snap['endTimeMs'] as num?)?.toInt() ?? 0;
      if (endTimeMs > 0) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs >= endTimeMs) {
          _ticker?.cancel();
          _runningTargetEndMs = null;
          await _onSessionComplete();
        } else {
          final rem = ((endTimeMs - nowMs + 999) ~/ 1000).clamp(1, state.totalSeconds);
          _runningTargetEndMs = endTimeMs;
          state = state.copyWith(
            state: TimerState.running,
            remainingSeconds: rem,
            isUltraFocusSession: snap['ultraFocusMode'] == true,
          );
          _startTicker();
        }
      }
    } else if (nativeState == 'idle' &&
        state.sessionType == FocusSessionType.focus &&
        (state.state == TimerState.running || state.state == TimerState.paused)) {
      final shieldState = _ref.read(focusShieldProvider);
      if (state.isUltraFocusSession || shieldState.isShieldEnabled) {
        // User ended/reset session externally (notification stop or native lock overlay reset)
        _ticker?.cancel();
        _runningTargetEndMs = null;
        await shieldServiceStopCleanupOnly();
        if (!mounted) return;
        final elapsedSeconds = state.totalSeconds - state.remainingSeconds;
        if (elapsedSeconds >= 60) {
          await _logCompletedSession(
            sessionType: FocusSessionType.focus,
            durationSeconds: state.totalSeconds,
            completedSeconds: elapsedSeconds,
            isCompleted: elapsedSeconds >= state.totalSeconds,
            startedAt: state.startedAt ??
                DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
            taskId: state.linkedTaskId,
            goalId: state.linkedGoalId,
          );
          if (!mounted) return;
        }
        final sec = _getDurationForType(state.sessionType);
        state = state.copyWith(
          state: TimerState.idle,
          totalSeconds: sec,
          remainingSeconds: sec,
          startedAt: null,
          isUltraFocusSession: false,
        );
        await _clearPersistedState();
      }
    }
  }

  Future<void> shieldServiceStopCleanupOnly() async {
    final shieldService = _ref.read(focusShieldServiceProvider);
    final pipService = _ref.read(pipServiceProvider);
    final notifService = _ref.read(notificationServiceProvider);
    final isPipActive = _ref.read(pipModeProvider);
    pipService.setAutoEnterEnabled(false);
    notifService.cancelFocusTimerNotification();
    if (isPipActive) {
      pipService.exitPip();
    }
    await shieldService.stopUltraFocusMode();
  }

  Future<void> _applyNativeCompletion({
    required Map<String, dynamic> nativeSnap,
    required FocusSessionType fallbackType,
    required int fallbackTotalSeconds,
    required DateTime? fallbackStartedAt,
    required String? taskId,
    required String? goalId,
    required int completedCycles,
    required bool autoStart,
  }) async {
    _ticker?.cancel();
    _runningTargetEndMs = null;
    final shieldService = _ref.read(focusShieldServiceProvider);
    final pipService = _ref.read(pipServiceProvider);
    final notifService = _ref.read(notificationServiceProvider);
    pipService.setAutoEnterEnabled(false);
    notifService.cancelFocusTimerNotification();
    final consumed = await shieldService.acknowledgeNativeCompletion();
    await shieldService.stopUltraFocusMode();
    if (!mounted) return;

    if (consumed != null) {
      final durationSec = (consumed['durationSeconds'] as num?)?.toInt() ??
          fallbackTotalSeconds;
      final startedAtMs = (consumed['startedAtMs'] as num?)?.toInt() ?? 0;
      final typeStr = consumed['sessionType'] as String? ?? fallbackType.name;
      final completedType = typeStr == 'shortBreak'
          ? FocusSessionType.shortBreak
          : (typeStr == 'longBreak'
              ? FocusSessionType.longBreak
              : FocusSessionType.focus);
      final interruptions = (consumed['interruptionCount'] as num?)?.toInt() ?? 0;
      final strictMode = consumed['strictMode'] == true;
      final ultraMode = consumed['ultraFocusMode'] == true;

      await _logCompletedSession(
        sessionType: completedType,
        durationSeconds: durationSec > 0 ? durationSec : fallbackTotalSeconds,
        completedSeconds: durationSec > 0 ? durationSec : fallbackTotalSeconds,
        startedAt: startedAtMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(startedAtMs)
            : (fallbackStartedAt ??
                DateTime.now().subtract(Duration(seconds: fallbackTotalSeconds))),
        taskId: taskId,
        goalId: goalId,
        shieldEnabled: ultraMode || true,
        strictMode: strictMode,
        interruptionsCount: interruptions,
      );
      if (!mounted) return;
    }

    final nextType = fallbackType == FocusSessionType.focus
        ? (completedCycles + 1 >= 4
            ? FocusSessionType.longBreak
            : FocusSessionType.shortBreak)
        : FocusSessionType.focus;
    final nextSec = _getDurationForType(nextType);
    final newCycles = fallbackType == FocusSessionType.focus
        ? (completedCycles + 1 >= 4 ? 0 : completedCycles + 1)
        : completedCycles;

    state = FocusTimerState(
      state: TimerState.completed,
      sessionType: nextType,
      totalSeconds: nextSec,
      remainingSeconds: nextSec,
      completedCycles: newCycles,
      autoStartNextPhase: autoStart,
      isUltraFocusSession: false,
    );
    await _prefs?.setInt(_keyCompletedCycles, newCycles);
    await _clearPersistedState();
  }

  Future<void> _logCompletedSession({
    required FocusSessionType sessionType,
    required int durationSeconds,
    required int completedSeconds,
    required DateTime startedAt,
    String? taskId,
    String? goalId,
    bool isCompleted = true,
    bool shieldEnabled = false,
    bool strictMode = false,
    int interruptionsCount = 0,
  }) async {
    final repo = _ref.read(focusRepositoryProvider);
    final session = FocusSession(
      id: const Uuid().v4(),
      taskId: taskId,
      goalId: goalId,
      sessionType: sessionType,
      durationSeconds: durationSeconds,
      completedSeconds: completedSeconds,
      isCompleted: isCompleted,
      shieldEnabled: shieldEnabled,
      strictMode: strictMode,
      interruptionsCount: interruptionsCount,
      startedAt: startedAt,
      endedAt: DateTime.now(),
    );

    try {
      await repo.logSession(session);
    } catch (_) {
      // Fallback if stale linked taskId/goalId fails SQLite foreign-key check
      try {
        await repo.logSession(
          FocusSession(
            id: session.id,
            taskId: null,
            goalId: null,
            sessionType: session.sessionType,
            durationSeconds: session.durationSeconds,
            completedSeconds: session.completedSeconds,
            isCompleted: session.isCompleted,
            shieldEnabled: session.shieldEnabled,
            strictMode: session.strictMode,
            interruptionsCount: session.interruptionsCount,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
          ),
        );
      } catch (_) {}
    }
    if (!mounted) return;
    _ref.invalidate(todayFocusSecondsProvider);
    _ref.invalidate(todayCompletedFocusSessionsProvider);
    _ref.invalidate(recentFocusSessionsProvider);
    try {
      await _ref.read(todayFocusSecondsProvider.future);
    } catch (_) {}
  }

  Future<void> _persistState({int? targetEndMs}) async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (!mounted) return;

    final currentState = state;

    String stateStr = 'idle';
    if (currentState.state == TimerState.running) stateStr = 'running';
    if (currentState.state == TimerState.paused) stateStr = 'paused';

    await prefs.setString(_keyTimerState, stateStr);
    await prefs.setString(_keySessionType, currentState.sessionType.dbValue);
    await prefs.setInt(_keyTotalSeconds, currentState.totalSeconds);
    await prefs.setInt(_keyRemainingSeconds, currentState.remainingSeconds);

    if (targetEndMs != null) {
      await prefs.setInt(_keyTargetEndMs, targetEndMs);
    }
    if (currentState.linkedTaskId != null) {
      await prefs.setString(_keyLinkedTaskId, currentState.linkedTaskId!);
    } else {
      await prefs.remove(_keyLinkedTaskId);
    }
    if (currentState.linkedGoalId != null) {
      await prefs.setString(_keyLinkedGoalId, currentState.linkedGoalId!);
    } else {
      await prefs.remove(_keyLinkedGoalId);
    }
    await prefs.setBool(_keyUltraFocusMode, currentState.isUltraFocusSession);
    if (currentState.startedAt != null) {
      await prefs.setString(
        _keyStartedAt,
        currentState.startedAt!.toIso8601String(),
      );
    }
  }

  Future<void> _clearPersistedState() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_keyTimerState);
    await prefs.remove(_keyTargetEndMs);
    await prefs.remove(_keyRemainingSeconds);
    await prefs.remove(_keyStartedAt);
    await prefs.remove(_keyUltraFocusMode);
  }

  @override
  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _ticker?.cancel();
    super.dispose();
  }
}

final focusTimerProvider =
    StateNotifierProvider<FocusTimerController, FocusTimerState>((ref) {
      return FocusTimerController(ref);
    });

/// Combines logged database focus seconds for today with in-memory live focus seconds
/// from an active or paused focus session so that the Daily Focus Target and Focus timer
/// stay in 100% sync second-by-second and minute-by-minute.
final liveTodayFocusSecondsProvider = Provider<int>((ref) {
  final dbSeconds = ref.watch(todayFocusSecondsProvider).valueOrNull ?? 0;
  final timerState = ref.watch(focusTimerProvider);

  final liveElapsedSeconds =
      (timerState.sessionType == FocusSessionType.focus &&
          (timerState.state == TimerState.running ||
              timerState.state == TimerState.paused))
      ? (timerState.totalSeconds - timerState.remainingSeconds).clamp(
          0,
          timerState.totalSeconds,
        )
      : 0;

  return dbSeconds + liveElapsedSeconds;
});
