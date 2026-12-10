import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../focus/data/focus_shield_service.dart';
import '../domain/app_category_model.dart';
import '../domain/digital_wellbeing_model.dart';
import '../domain/reel_analytics_model.dart';
import '../domain/screen_time_status_model.dart';
import 'screen_time_repository.dart';

final screenTimeRepositoryProvider = Provider<ScreenTimeRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ScreenTimeRepository(
    prefs: prefs,
    shieldService: FocusShieldService(),
  );
});

final screenTimeStatusProvider =
    StateNotifierProvider<ScreenTimeStatusNotifier, ScreenTimeStatus>((ref) {
      final repo = ref.watch(screenTimeRepositoryProvider);
      return ScreenTimeStatusNotifier(repo);
    });

class ScreenTimeStatusNotifier extends StateNotifier<ScreenTimeStatus> {
  final ScreenTimeRepository _repo;
  Timer? _pollTimer;

  ScreenTimeStatusNotifier(this._repo) : super(const ScreenTimeStatus()) {
    refresh();
    _startPeriodicPolling();
  }

  void _startPeriodicPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      refresh();
    });
  }

  Future<void> refresh() async {
    final status = await _repo.getScreenTimeStatus();
    if (mounted) {
      state = status;
    }
  }

  Future<void> startMonitoring() async {
    await _repo.startScreenTimeMonitoring();
    await refresh();
  }

  Future<void> stopMonitoring() async {
    await _repo.stopScreenTimeMonitoring();
    await refresh();
  }

  Future<bool> checkUsagePermission() async {
    final granted = await _repo.isUsageStatsPermissionGranted();
    if (mounted) {
      state = state.copyWith(hasUsagePermission: granted);
    }
    return granted;
  }

  Future<void> openSettings() async {
    await _repo.openUsageStatsSettings();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}

final monitoredAppsProvider =
    StateNotifierProvider<
      MonitoredAppsNotifier,
      AsyncValue<List<MonitoredApp>>
    >((ref) {
      final repo = ref.watch(screenTimeRepositoryProvider);
      return MonitoredAppsNotifier(repo);
    });

class MonitoredAppsNotifier
    extends StateNotifier<AsyncValue<List<MonitoredApp>>> {
  final ScreenTimeRepository _repo;

  MonitoredAppsNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadApps();
  }

  Future<void> loadApps() async {
    state = const AsyncValue.loading();
    try {
      final apps = await _repo.getMonitoredApps();
      state = AsyncValue.data(apps);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> setCategory(String packageName, AppCategory newCategory) async {
    final currentList = state.valueOrNull;
    if (currentList == null) return;

    // Optimistically update
    final updated = currentList.map((app) {
      if (app.packageName == packageName) {
        return app.copyWith(category: newCategory);
      }
      return app;
    }).toList();

    state = AsyncValue.data(updated);
    await _repo.setAppCategory(packageName, newCategory);
  }
}

final digitalWellbeingProvider =
    StateNotifierProvider<
      DigitalWellbeingNotifier,
      AsyncValue<DigitalWellbeingStats>
    >((ref) {
      final repo = ref.watch(screenTimeRepositoryProvider);
      return DigitalWellbeingNotifier(repo);
    });

final instagramReelStatsProvider =
    FutureProvider.autoDispose<Map<String, Object?>>((ref) {
      final timer = Timer.periodic(const Duration(seconds: 3), (_) {
        ref.invalidateSelf();
      });
      ref.onDispose(timer.cancel);
      return ref.watch(screenTimeRepositoryProvider).getInstagramReelStats();
    });

final reelAnalyticsProvider =
    StateNotifierProvider<ReelAnalyticsNotifier, AsyncValue<ReelAnalyticsData>>(
      (ref) {
        final repo = ref.watch(screenTimeRepositoryProvider);
        return ReelAnalyticsNotifier(repo);
      },
    );

class ReelAnalyticsNotifier
    extends StateNotifier<AsyncValue<ReelAnalyticsData>> {
  final ScreenTimeRepository _repo;
  Timer? _pollTimer;

  ReelAnalyticsNotifier(this._repo) : super(const AsyncValue.loading()) {
    refresh();
    _startPeriodicPolling();
  }

  void _startPeriodicPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      refresh(silent: true);
    });
  }

  Future<void> refresh({bool silent = false}) async {
    if (!silent && state is! AsyncData) {
      state = const AsyncValue.loading();
    }
    try {
      final analytics = await _repo.getReelAnalytics();
      if (mounted) {
        state = AsyncValue.data(analytics);
      }
    } catch (e, st) {
      if (mounted && !silent) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> setReelsLimitConfig({
    required bool enabled,
    required int dailyLimit,
  }) async {
    final current = state.valueOrNull;
    final clampedLimit = dailyLimit.clamp(1, 500).toInt();
    if (current != null) {
      state = AsyncValue.data(
        current.copyWith(
          limitEnabled: enabled,
          dailyLimit: clampedLimit,
        ),
      );
    }
    try {
      final updated = await _repo.setReelsLimitConfig(
        enabled: enabled,
        dailyLimit: clampedLimit,
      );
      state = AsyncValue.data(updated);
    } catch (e, st) {
      if (current != null) {
        state = AsyncValue.data(current);
      } else {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> setCustomReelGoal(int target) async {
    final current = state.valueOrNull;
    final clamped = target
        .clamp(
          ReelAnalyticsData.minCustomReelGoal,
          ReelAnalyticsData.maxCustomReelGoal,
        )
        .toInt();
    if (current != null) {
      state = AsyncValue.data(current.copyWith(customReelGoal: clamped));
    }
    try {
      final updated = await _repo.setCustomReelGoal(clamped);
      if (mounted) {
        state = AsyncValue.data(updated);
      }
    } catch (e, st) {
      if (current != null) {
        state = AsyncValue.data(current);
      } else {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<bool> openAccessibilitySettings() =>
      _repo.openReelCounterAccessibilitySettings();

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}

class DigitalWellbeingNotifier
    extends StateNotifier<AsyncValue<DigitalWellbeingStats>> {
  final ScreenTimeRepository _repo;
  Timer? _pollTimer;

  DigitalWellbeingNotifier(this._repo) : super(const AsyncValue.loading()) {
    refresh();
    _startPeriodicPolling();
  }

  void _startPeriodicPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      refresh(silent: true);
    });
  }

  Future<void> refresh({bool silent = false}) async {
    if (!silent && state is! AsyncData) {
      state = const AsyncValue.loading();
    }
    try {
      final stats = await _repo.getDigitalWellbeingStats();
      if (mounted) {
        state = AsyncValue.data(stats);
      }
    } catch (e, st) {
      if (mounted && !silent) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> grantQuickPass(int minutes) async {
    await _repo.grantQuickPass(minutes);
    await refresh(silent: true);
  }

  Future<void> clearQuickPass() async {
    await _repo.clearQuickPass();
    await refresh(silent: true);
  }

  Future<void> toggleShortFormBlocking(bool enabled) async {
    await _repo.setShortFormBlocking(enabled);
    await refresh(silent: true);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}
