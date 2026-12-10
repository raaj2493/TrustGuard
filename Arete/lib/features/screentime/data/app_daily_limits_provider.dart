import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../focus/data/focus_shield_service.dart';

/// Represents one installed/tracked Android app with its today usage and
/// optional daily time limit (0 = no limit set).
class AppUsageLimitItem {
  const AppUsageLimitItem({
    required this.packageName,
    required this.appName,
    required this.usedSeconds,
    required this.usedMinutes,
    required this.limitMinutes,
    required this.isLimitReached,
    this.savedLimitMinutes = 0,
    this.askBeforeOpen = true,
    this.emergencyUsesToday = 0,
    this.emergencyUsesRemaining = 3,
    this.category = 'neutral',
    this.launches = 0,
  });

  final String packageName;
  final String appName;
  final int usedSeconds;
  final int usedMinutes;
  final int limitMinutes;
  final bool isLimitReached;
  final int savedLimitMinutes;
  final bool askBeforeOpen;
  final int emergencyUsesToday;
  final int emergencyUsesRemaining;
  final String category;
  final int launches;

  bool get hasLimit => limitMinutes > 0;

  double get usageRatio {
    if (limitMinutes <= 0) return 0.0;
    return (usedSeconds / (limitMinutes * 60)).clamp(0.0, 1.0);
  }

  int get remainingMinutes {
    if (limitMinutes <= 0) return 0;
    final remainingSeconds = (limitMinutes * 60) - usedSeconds;
    if (remainingSeconds <= 0) return 0;
    return (remainingSeconds / 60).ceil();
  }

  int get remainingSeconds {
    if (limitMinutes <= 0) return 0;
    return ((limitMinutes * 60) - usedSeconds).clamp(0, limitMinutes * 60);
  }

  String get formattedUsedTime => formatAppUsageDuration(usedSeconds);

  String get formattedLimitTime => formatLimitMinutes(limitMinutes);

  factory AppUsageLimitItem.fromMap(Map<dynamic, dynamic> map) {
    final pkg = (map['packageName'] as String? ?? '').trim();
    final name = (map['appName'] as String? ?? pkg).trim();
    final sec = (map['usedSeconds'] as num?)?.toInt() ?? 0;
    final min = (map['usedMinutes'] as num?)?.toInt() ?? (sec ~/ 60);
    final limit = (map['limitMinutes'] as num?)?.toInt() ?? 0;
    final reached =
        map['isLimitReached'] as bool? ?? (limit > 0 && sec >= limit * 60);
    return AppUsageLimitItem(
      packageName: pkg,
      appName: name.isEmpty ? pkg : name,
      usedSeconds: sec < 0 ? 0 : sec,
      usedMinutes: min < 0 ? 0 : min,
      limitMinutes: limit < 0 ? 0 : limit,
      isLimitReached: reached,
      savedLimitMinutes: (map['savedLimitMinutes'] as num?)?.toInt() ??
          (limit > 0 ? limit : 0),
      askBeforeOpen: map['askBeforeOpen'] as bool? ?? true,
      emergencyUsesToday: (map['emergencyUsesToday'] as num?)?.toInt() ?? 0,
      emergencyUsesRemaining:
          (map['emergencyUsesRemaining'] as num?)?.toInt() ?? 3,
      category: (map['category'] as String? ?? 'neutral').trim(),
      launches: (map['launches'] as num?)?.toInt() ?? 0,
    );
  }

  AppUsageLimitItem copyWith({
    String? packageName,
    String? appName,
    int? usedSeconds,
    int? usedMinutes,
    int? limitMinutes,
    bool? isLimitReached,
    int? savedLimitMinutes,
    bool? askBeforeOpen,
    int? emergencyUsesToday,
    int? emergencyUsesRemaining,
    String? category,
    int? launches,
  }) {
    return AppUsageLimitItem(
      packageName: packageName ?? this.packageName,
      appName: appName ?? this.appName,
      usedSeconds: usedSeconds ?? this.usedSeconds,
      usedMinutes: usedMinutes ?? this.usedMinutes,
      limitMinutes: limitMinutes ?? this.limitMinutes,
      isLimitReached: isLimitReached ?? this.isLimitReached,
      savedLimitMinutes: savedLimitMinutes ?? this.savedLimitMinutes,
      askBeforeOpen: askBeforeOpen ?? this.askBeforeOpen,
      emergencyUsesToday: emergencyUsesToday ?? this.emergencyUsesToday,
      emergencyUsesRemaining:
          emergencyUsesRemaining ?? this.emergencyUsesRemaining,
      category: category ?? this.category,
      launches: launches ?? this.launches,
    );
  }
}

String formatAppUsageDuration(int totalSeconds) {
  if (totalSeconds <= 0) return '0m';
  if (totalSeconds < 60) return '${totalSeconds}s';
  final hours = totalSeconds ~/ 3600;
  final mins = (totalSeconds % 3600) ~/ 60;
  if (hours > 0) {
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }
  return '${mins}m';
}

String formatLimitMinutes(int limitMinutes) {
  if (limitMinutes <= 0) return 'No limit';
  if (limitMinutes >= 60) {
    final hours = limitMinutes ~/ 60;
    final rem = limitMinutes % 60;
    return rem > 0 ? '${hours}h ${rem}m' : '${hours}h';
  }
  return '${limitMinutes}m';
}

class AppDailyLimitsState {
  const AppDailyLimitsState({
    this.isLoading = false,
    this.isUpdating = false,
    this.hasUsagePermission = false,
    this.isAccessibilityConnected = false,
    this.isAccessibilityBinding = false,
    this.hasOverlayPermission = false,
    this.isIgnoringBatteryOptimizations = true,
    this.totalUsedSeconds = 0,
    this.totalPhoneScreenTimeSeconds = 0,
    this.yesterdayTotalScreenTimeSeconds = 0,
    this.averageDailySeconds = 0,
    this.totalLaunchesToday = 0,
    this.appsUsedCount = 0,
    this.deviceUnlockCount = 0,
    this.notificationCount = 0,
    this.currentPackage = '',
    this.currentAppName = '',
    this.currentAppUsedSeconds = 0,
    this.activeLimitsCount = 0,
    this.blockedCount = 0,
    this.autoLimitsEnabled = true,
    this.askBeforeOpenDefault = true,
    this.askBeforeOpenScope = 'distraction',
    this.topPillMode = 'all',
    this.preLimitRemindersEnabled = true,
    this.maxEmergencyUsesPerDay = 3,
    this.emergencyDurationMinutes = 2,
    this.apps = const [],
    this.iconsByPackage = const {},
    this.errorMessage,
  });

  final bool isLoading;
  final bool isUpdating;
  final bool hasUsagePermission;
  final bool isAccessibilityConnected;
  final bool isAccessibilityBinding;
  final bool hasOverlayPermission;
  final bool isIgnoringBatteryOptimizations;
  final int totalUsedSeconds;
  final int totalPhoneScreenTimeSeconds;
  final int yesterdayTotalScreenTimeSeconds;
  final int averageDailySeconds;
  final int totalLaunchesToday;
  final int appsUsedCount;
  final int deviceUnlockCount;
  final int notificationCount;
  final String currentPackage;
  final String currentAppName;
  final int currentAppUsedSeconds;
  final int activeLimitsCount;
  final int blockedCount;
  final bool autoLimitsEnabled;
  final bool askBeforeOpenDefault;
  final String askBeforeOpenScope;
  final String topPillMode;
  final bool preLimitRemindersEnabled;
  final int maxEmergencyUsesPerDay;
  final int emergencyDurationMinutes;
  final List<AppUsageLimitItem> apps;
  final Map<String, Uint8List> iconsByPackage;
  final String? errorMessage;

  int get effectiveTotalSeconds =>
      totalPhoneScreenTimeSeconds > 0 ? totalPhoneScreenTimeSeconds : totalUsedSeconds;

  String get formattedTotalTime => formatAppUsageDuration(effectiveTotalSeconds);

  int get effectiveAverageDailySeconds =>
      averageDailySeconds > 0 ? averageDailySeconds : effectiveTotalSeconds;

  String get formattedAverageDailyTime =>
      formatAppUsageDuration(effectiveAverageDailySeconds);

  AppUsageLimitItem? get topUsedApp {
    AppUsageLimitItem? best;
    for (final app in apps) {
      if (app.usedSeconds > (best?.usedSeconds ?? 0)) {
        best = app;
      }
    }
    return best;
  }

  int get effectiveAppsUsedCount => appsUsedCount > 0
      ? appsUsedCount
      : apps.where((a) => a.usedSeconds > 0).length;

  List<AppUsageLimitItem> topUsedApps([int count = 3]) {
    final used = apps.where((a) => a.usedSeconds > 0).toList()
      ..sort((a, b) => b.usedSeconds.compareTo(a.usedSeconds));
    if (used.isNotEmpty) {
      return used.take(count).toList();
    }
    return apps.take(count).toList();
  }

  bool get hasYesterdayComparison =>
      yesterdayTotalScreenTimeSeconds > 0 && effectiveTotalSeconds > 0;

  int get yesterdayDeltaSeconds =>
      effectiveTotalSeconds - yesterdayTotalScreenTimeSeconds;

  String? get yesterdayComparisonText {
    if (!hasYesterdayComparison) return null;
    final diff = yesterdayDeltaSeconds;
    if (diff.abs() < 60) return 'Same as yesterday';
    final dur = formatAppUsageDuration(diff.abs());
    return diff > 0 ? '$dur more than yesterday' : '$dur less than yesterday';
  }

  int get computedTotalLaunches => totalLaunchesToday > 0
      ? totalLaunchesToday
      : apps.fold<int>(0, (sum, a) => sum + a.launches);

  bool get needsSetupAttention =>
      !hasUsagePermission ||
      !isAccessibilityConnected ||
      !isIgnoringBatteryOptimizations;

  AppDailyLimitsState copyWith({
    bool? isLoading,
    bool? isUpdating,
    bool? hasUsagePermission,
    bool? isAccessibilityConnected,
    bool? isAccessibilityBinding,
    bool? hasOverlayPermission,
    bool? isIgnoringBatteryOptimizations,
    int? totalUsedSeconds,
    int? totalPhoneScreenTimeSeconds,
    int? yesterdayTotalScreenTimeSeconds,
    int? averageDailySeconds,
    int? totalLaunchesToday,
    int? appsUsedCount,
    int? deviceUnlockCount,
    int? notificationCount,
    String? currentPackage,
    String? currentAppName,
    int? currentAppUsedSeconds,
    int? activeLimitsCount,
    int? blockedCount,
    bool? autoLimitsEnabled,
    bool? askBeforeOpenDefault,
    String? askBeforeOpenScope,
    String? topPillMode,
    bool? preLimitRemindersEnabled,
    int? maxEmergencyUsesPerDay,
    int? emergencyDurationMinutes,
    List<AppUsageLimitItem>? apps,
    Map<String, Uint8List>? iconsByPackage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AppDailyLimitsState(
      isLoading: isLoading ?? this.isLoading,
      isUpdating: isUpdating ?? this.isUpdating,
      hasUsagePermission: hasUsagePermission ?? this.hasUsagePermission,
      isAccessibilityConnected:
          isAccessibilityConnected ?? this.isAccessibilityConnected,
      isAccessibilityBinding:
          isAccessibilityBinding ?? this.isAccessibilityBinding,
      hasOverlayPermission: hasOverlayPermission ?? this.hasOverlayPermission,
      isIgnoringBatteryOptimizations:
          isIgnoringBatteryOptimizations ?? this.isIgnoringBatteryOptimizations,
      totalUsedSeconds: totalUsedSeconds ?? this.totalUsedSeconds,
      totalPhoneScreenTimeSeconds:
          totalPhoneScreenTimeSeconds ?? this.totalPhoneScreenTimeSeconds,
      yesterdayTotalScreenTimeSeconds:
          yesterdayTotalScreenTimeSeconds ??
              this.yesterdayTotalScreenTimeSeconds,
      averageDailySeconds: averageDailySeconds ?? this.averageDailySeconds,
      totalLaunchesToday: totalLaunchesToday ?? this.totalLaunchesToday,
      appsUsedCount: appsUsedCount ?? this.appsUsedCount,
      deviceUnlockCount: deviceUnlockCount ?? this.deviceUnlockCount,
      notificationCount: notificationCount ?? this.notificationCount,
      currentPackage: currentPackage ?? this.currentPackage,
      currentAppName: currentAppName ?? this.currentAppName,
      currentAppUsedSeconds:
          currentAppUsedSeconds ?? this.currentAppUsedSeconds,
      activeLimitsCount: activeLimitsCount ?? this.activeLimitsCount,
      blockedCount: blockedCount ?? this.blockedCount,
      autoLimitsEnabled: autoLimitsEnabled ?? this.autoLimitsEnabled,
      askBeforeOpenDefault: askBeforeOpenDefault ?? this.askBeforeOpenDefault,
      askBeforeOpenScope: askBeforeOpenScope ?? this.askBeforeOpenScope,
      topPillMode: topPillMode ?? this.topPillMode,
      preLimitRemindersEnabled:
          preLimitRemindersEnabled ?? this.preLimitRemindersEnabled,
      maxEmergencyUsesPerDay:
          maxEmergencyUsesPerDay ?? this.maxEmergencyUsesPerDay,
      emergencyDurationMinutes:
          emergencyDurationMinutes ?? this.emergencyDurationMinutes,
      apps: apps ?? this.apps,
      iconsByPackage: iconsByPackage ?? this.iconsByPackage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Core gateway abstraction preserved for unit/widget test compatibility.
abstract class AppDailyLimitsGateway {
  Future<Map<String, dynamic>?> getAppUsageAndLimits();
  Future<Map<String, dynamic>?> setAppDailyLimit(
    String packageName,
    int limitMinutes,
  );
  Future<Map<String, dynamic>?> removeAppDailyLimit(String packageName);
  Future<Map<String, Uint8List>> loadAppIcons();
  Future<void> openUsageStatsSettings();
  Future<bool> openAccessibilitySettings();
}

/// Extended ReGain controls implemented by the real Android gateway.
abstract class ReGainControlGateway implements AppDailyLimitsGateway {
  Future<Map<String, dynamic>?> setAppAskBeforeOpen(
    String packageName,
    bool? askBeforeOpen,
  );
  Future<Map<String, dynamic>?> toggleAppLimitEnabled(
    String packageName,
    bool enabled,
  );
  Future<Map<String, dynamic>?> updateReGainConfig({
    bool? autoLimitsEnabled,
    bool? askBeforeOpenDefault,
    String? askBeforeOpenScope,
    String? topPillMode,
    bool? preLimitRemindersEnabled,
    int? maxEmergencyUsesPerDay,
    int? emergencyDurationMinutes,
  });
  Future<Map<String, dynamic>?> applySmartAutoLimits({bool overwrite = false});
  Future<void> requestOverlayPermission();
  Future<void> requestIgnoreBatteryOptimizations();
  Future<void> openOemBackgroundSettings();
}

class MethodChannelAppDailyLimitsGateway
    implements AppDailyLimitsGateway, ReGainControlGateway {
  MethodChannelAppDailyLimitsGateway(this._focusShieldService);

  static const MethodChannel _channel = MethodChannel(
    'com.arete.app/notifications_and_screentime',
  );
  static const MethodChannel _pipChannel = MethodChannel(
    'com.arete.app/pip',
  );

  final FocusShieldService _focusShieldService;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<Map<String, dynamic>?> getAppUsageAndLimits() async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('getAppUsageAndLimits');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('AppDailyLimits: getAppUsageAndLimits error: $e');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> setAppDailyLimit(
    String packageName,
    int limitMinutes,
  ) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('setAppDailyLimit', {
        'packageName': packageName,
        'limitMinutes': limitMinutes,
      });
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('AppDailyLimits: setAppDailyLimit error: $e');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> removeAppDailyLimit(String packageName) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('removeAppDailyLimit', {
        'packageName': packageName,
      });
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('AppDailyLimits: removeAppDailyLimit error: $e');
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>?> setAppAskBeforeOpen(
    String packageName,
    bool? askBeforeOpen,
  ) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('setAppAskBeforeOpen', {
        'packageName': packageName,
        'askBeforeOpen': askBeforeOpen,
      });
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (e) {
      debugPrint('AppDailyLimits: setAppAskBeforeOpen error: $e');
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> toggleAppLimitEnabled(
    String packageName,
    bool enabled,
  ) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('toggleAppLimitEnabled', {
        'packageName': packageName,
        'enabled': enabled,
      });
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (e) {
      debugPrint('AppDailyLimits: toggleAppLimitEnabled error: $e');
    }
    return null;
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
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('updateReGainConfig', {
        if (autoLimitsEnabled != null) 'autoLimitsEnabled': autoLimitsEnabled,
        if (askBeforeOpenDefault != null)
          'askBeforeOpenDefault': askBeforeOpenDefault,
        if (askBeforeOpenScope != null)
          'askBeforeOpenScope': askBeforeOpenScope,
        if (topPillMode != null) 'topPillMode': topPillMode,
        if (preLimitRemindersEnabled != null)
          'preLimitRemindersEnabled': preLimitRemindersEnabled,
        if (maxEmergencyUsesPerDay != null)
          'maxEmergencyUsesPerDay': maxEmergencyUsesPerDay,
        if (emergencyDurationMinutes != null)
          'emergencyDurationMinutes': emergencyDurationMinutes,
      });
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (e) {
      debugPrint('AppDailyLimits: updateReGainConfig error: $e');
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>?> applySmartAutoLimits({
    bool overwrite = false,
  }) async {
    if (!_isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'applySmartAutoLimits',
        {'overwrite': overwrite},
      );
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (e) {
      debugPrint('AppDailyLimits: applySmartAutoLimits error: $e');
    }
    return null;
  }

  @override
  Future<Map<String, Uint8List>> loadAppIcons() async {
    if (!_isAndroid) return const {};
    try {
      final apps = await _focusShieldService.getInstalledApps();
      final map = <String, Uint8List>{};
      for (final app in apps) {
        if (app.iconBytes != null && app.iconBytes!.isNotEmpty) {
          map[app.packageName] = app.iconBytes!;
        }
      }
      return map;
    } catch (e) {
      debugPrint('AppDailyLimits: loadAppIcons error: $e');
      return const {};
    }
  }

  @override
  Future<void> openUsageStatsSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('openUsageStatsSettings');
    } catch (e) {
      debugPrint('AppDailyLimits: openUsageStatsSettings error: $e');
    }
  }

  @override
  Future<bool> openAccessibilitySettings() {
    return _focusShieldService.openAccessibilitySettings();
  }

  @override
  Future<void> requestOverlayPermission() async {
    if (!_isAndroid) return;
    try {
      await _pipChannel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint('AppDailyLimits: requestOverlayPermission error: $e');
    }
  }

  @override
  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (e) {
      debugPrint('AppDailyLimits: requestIgnoreBatteryOptimizations error: $e');
    }
  }

  @override
  Future<void> openOemBackgroundSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('openOemBackgroundSettings');
    } catch (e) {
      debugPrint('AppDailyLimits: openOemBackgroundSettings error: $e');
    }
  }
}

class AppDailyLimitsNotifier extends StateNotifier<AppDailyLimitsState> {
  static const _cachePrefsKey = 'arete_cached_app_limits_v1';

  AppDailyLimitsNotifier(
    this._gateway, {
    bool autoLoad = true,
    SharedPreferences? prefs,
  })  : _prefs = prefs,
        super(AppDailyLimitsState(isLoading: autoLoad)) {
    final hydrated = _hydrateFromCache();
    if (autoLoad) {
      refresh(silent: hydrated);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        _liveTimer = Timer.periodic(const Duration(seconds: 4), (_) {
          refresh(silent: true);
        });
      }
    }
  }

  final AppDailyLimitsGateway _gateway;
  final SharedPreferences? _prefs;
  bool _iconsRequested = false;
  Timer? _liveTimer;
  Timer? _rebindRetryTimer;

  @override
  void dispose() {
    _liveTimer?.cancel();
    _rebindRetryTimer?.cancel();
    super.dispose();
  }

  bool _hydrateFromCache() {
    final prefs = _prefs;
    if (prefs == null) return false;
    final raw = prefs.getString(_cachePrefsKey);
    if (raw == null || raw.isEmpty) return false;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        _applyPayload(
          Map<String, dynamic>.from(decoded),
          persistCache: false,
        );
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _saveCache(Map<String, dynamic> payload) {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      prefs.setString(_cachePrefsKey, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> refresh({bool silent = false}) async {
    if (!mounted) return;
    if (!silent && state.apps.isEmpty) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final payload = await _gateway.getAppUsageAndLimits();
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
      } else {
        state = state.copyWith(isLoading: false);
      }
      if (!_iconsRequested && state.iconsByPackage.isEmpty) {
        _iconsRequested = true;
        _loadIconsAsync();
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> _loadIconsAsync() async {
    try {
      final icons = await _gateway.loadAppIcons();
      if (!mounted || icons.isEmpty) return;
      state = state.copyWith(iconsByPackage: icons);
    } catch (_) {}
  }

  Future<void> setLimit(String packageName, int limitMinutes) async {
    if (!mounted || packageName.trim().isEmpty) return;
    state = state.copyWith(isUpdating: true, clearError: true);
    try {
      final payload = await _gateway.setAppDailyLimit(
        packageName,
        limitMinutes,
      );
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
      } else {
        final updatedApps = [
          for (final item in state.apps)
            if (item.packageName == packageName)
              item.copyWith(
                limitMinutes: limitMinutes,
                isLimitReached:
                    limitMinutes > 0 && item.usedSeconds >= limitMinutes * 60,
              )
            else
              item,
        ];
        _applyLocalAppsUpdate(updatedApps);
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isUpdating: false, errorMessage: e.toString());
    }
  }

  Future<void> adjustLimit(String packageName, int deltaMinutes) async {
    final existing = state.apps.where((a) => a.packageName == packageName).firstOrNull;
    final base = existing?.hasLimit == true ? existing!.limitMinutes : 30;
    final next = (base + deltaMinutes).clamp(1, 720);
    await setLimit(packageName, next);
  }

  Future<void> removeLimit(String packageName) async {
    if (!mounted || packageName.trim().isEmpty) return;
    state = state.copyWith(isUpdating: true, clearError: true);
    try {
      final payload = await _gateway.removeAppDailyLimit(packageName);
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
      } else {
        final updatedApps = [
          for (final item in state.apps)
            if (item.packageName == packageName)
              item.copyWith(limitMinutes: 0, isLimitReached: false)
            else
              item,
        ];
        _applyLocalAppsUpdate(updatedApps);
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isUpdating: false, errorMessage: e.toString());
    }
  }

  Future<void> setAppAskBeforeOpen(
    String packageName,
    bool? askBeforeOpen,
  ) async {
    if (!mounted || packageName.trim().isEmpty) return;
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      state = state.copyWith(isUpdating: true, clearError: true);
      final payload = await gw.setAppAskBeforeOpen(packageName, askBeforeOpen);
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
        return;
      }
    }
    final updatedApps = [
      for (final item in state.apps)
        if (item.packageName == packageName)
          item.copyWith(askBeforeOpen: askBeforeOpen ?? state.askBeforeOpenDefault)
        else
          item,
    ];
    _applyLocalAppsUpdate(updatedApps);
  }

  Future<void> toggleLimitEnabled(String packageName, bool enabled) async {
    if (!mounted || packageName.trim().isEmpty) return;
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      state = state.copyWith(isUpdating: true, clearError: true);
      final payload = await gw.toggleAppLimitEnabled(packageName, enabled);
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
        return;
      }
    }
    final existing =
        state.apps.where((a) => a.packageName == packageName).firstOrNull;
    if (enabled) {
      final restore = (existing?.savedLimitMinutes ?? 0) > 0
          ? existing!.savedLimitMinutes
          : 60;
      await setLimit(packageName, restore);
    } else {
      final prev = existing?.limitMinutes ?? 0;
      final updatedApps = [
        for (final item in state.apps)
          if (item.packageName == packageName)
            item.copyWith(
              limitMinutes: 0,
              savedLimitMinutes: prev > 0 ? prev : item.savedLimitMinutes,
              isLimitReached: false,
            )
          else
            item,
      ];
      _applyLocalAppsUpdate(updatedApps);
    }
  }

  Future<void> updateReGainConfig({
    bool? autoLimitsEnabled,
    bool? askBeforeOpenDefault,
    String? askBeforeOpenScope,
    String? topPillMode,
    bool? preLimitRemindersEnabled,
    int? maxEmergencyUsesPerDay,
    int? emergencyDurationMinutes,
  }) async {
    if (!mounted) return;
    state = state.copyWith(
      isUpdating: true,
      autoLimitsEnabled: autoLimitsEnabled,
      askBeforeOpenDefault: askBeforeOpenDefault,
      askBeforeOpenScope: askBeforeOpenScope,
      topPillMode: topPillMode,
      preLimitRemindersEnabled: preLimitRemindersEnabled,
      maxEmergencyUsesPerDay: maxEmergencyUsesPerDay,
      emergencyDurationMinutes: emergencyDurationMinutes,
      clearError: true,
    );
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      final payload = await gw.updateReGainConfig(
        autoLimitsEnabled: autoLimitsEnabled,
        askBeforeOpenDefault: askBeforeOpenDefault,
        askBeforeOpenScope: askBeforeOpenScope,
        topPillMode: topPillMode,
        preLimitRemindersEnabled: preLimitRemindersEnabled,
        maxEmergencyUsesPerDay: maxEmergencyUsesPerDay,
        emergencyDurationMinutes: emergencyDurationMinutes,
      );
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
        return;
      }
    }
    state = state.copyWith(isUpdating: false);
  }

  Future<void> applySmartAutoLimits({bool overwrite = false}) async {
    if (!mounted) return;
    state = state.copyWith(isUpdating: true, clearError: true);
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      final payload = await gw.applySmartAutoLimits(overwrite: overwrite);
      if (!mounted) return;
      if (payload != null) {
        _applyPayload(payload);
        return;
      }
    }
    state = state.copyWith(isUpdating: false);
  }

  Future<void> openUsageStatsSettings() => _gateway.openUsageStatsSettings();

  Future<bool> openAccessibilitySettings() =>
      _gateway.openAccessibilitySettings();

  Future<void> requestOverlayPermission() async {
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      await gw.requestOverlayPermission();
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      await gw.requestIgnoreBatteryOptimizations();
    }
  }

  Future<void> openOemBackgroundSettings() async {
    final gw = _gateway;
    if (gw is ReGainControlGateway) {
      await gw.openOemBackgroundSettings();
    }
  }

  void _applyPayload(
    Map<String, dynamic> payload, {
    bool persistCache = true,
  }) {
    final rawApps = payload['apps'] as List<dynamic>? ?? const [];
    final apps = rawApps
        .whereType<Map>()
        .map((m) => AppUsageLimitItem.fromMap(m))
        .where((item) => item.packageName.isNotEmpty)
        .toList();

    final totalUsed = (payload['totalUsedSeconds'] as num?)?.toInt() ?? 0;
    final totalPhone =
        (payload['totalPhoneScreenTimeSeconds'] as num?)?.toInt() ?? totalUsed;
    final accConnected = payload['isAccessibilityConnected'] as bool? ?? false;
    final accEnabledInSettings =
        payload['isAccessibilityEnabledInSettings'] as bool? ?? accConnected;
    final accBinding = !accConnected && accEnabledInSettings;

    state = state.copyWith(
      isLoading: false,
      isUpdating: false,
      hasUsagePermission: payload['hasUsagePermission'] as bool? ?? false,
      isAccessibilityConnected: accConnected,
      isAccessibilityBinding: accBinding,
      hasOverlayPermission: payload['hasOverlayPermission'] as bool? ?? false,
      isIgnoringBatteryOptimizations:
          payload['isIgnoringBatteryOptimizations'] as bool? ?? true,
      totalUsedSeconds: totalUsed,
      totalPhoneScreenTimeSeconds: totalPhone,
      yesterdayTotalScreenTimeSeconds:
          (payload['yesterdayTotalScreenTimeSeconds'] as num?)?.toInt() ?? 0,
      averageDailySeconds:
          (payload['averageDailySeconds'] as num?)?.toInt() ?? 0,
      totalLaunchesToday:
          (payload['totalLaunchesToday'] as num?)?.toInt() ?? 0,
      appsUsedCount: (payload['appsUsedCount'] as num?)?.toInt() ?? 0,
      deviceUnlockCount: (payload['deviceUnlockCount'] as num?)?.toInt() ?? 0,
      notificationCount: (payload['notificationCount'] as num?)?.toInt() ?? 0,
      currentPackage: payload['currentPackage'] as String? ?? '',
      currentAppName: payload['currentAppName'] as String? ?? '',
      currentAppUsedSeconds:
          (payload['currentAppUsedSeconds'] as num?)?.toInt() ?? 0,
      activeLimitsCount: (payload['activeLimitsCount'] as num?)?.toInt() ??
          apps.where((a) => a.hasLimit).length,
      blockedCount: (payload['blockedCount'] as num?)?.toInt() ??
          apps.where((a) => a.isLimitReached).length,
      autoLimitsEnabled: payload['autoLimitsEnabled'] as bool? ?? true,
      askBeforeOpenDefault: payload['askBeforeOpenDefault'] as bool? ?? true,
      askBeforeOpenScope:
          payload['askBeforeOpenScope'] as String? ?? 'distraction',
      topPillMode: payload['topPillMode'] as String? ?? 'all',
      preLimitRemindersEnabled:
          payload['preLimitRemindersEnabled'] as bool? ?? true,
      maxEmergencyUsesPerDay:
          (payload['maxEmergencyUsesPerDay'] as num?)?.toInt() ?? 3,
      emergencyDurationMinutes:
          (payload['emergencyDurationMinutes'] as num?)?.toInt() ?? 2,
      apps: apps,
      clearError: true,
    );

    if (persistCache && apps.isNotEmpty) {
      _saveCache(payload);
    }

    if (accBinding && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _rebindRetryTimer?.cancel();
      _rebindRetryTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) refresh(silent: true);
      });
    }
  }

  void _applyLocalAppsUpdate(List<AppUsageLimitItem> updatedApps) {
    state = state.copyWith(
      isUpdating: false,
      apps: updatedApps,
      activeLimitsCount: updatedApps.where((a) => a.hasLimit).length,
      blockedCount: updatedApps.where((a) => a.isLimitReached).length,
      clearError: true,
    );
  }
}

final appDailyLimitsGatewayProvider = Provider<AppDailyLimitsGateway>((ref) {
  final focusShield = ref.watch(focusShieldServiceProvider);
  return MethodChannelAppDailyLimitsGateway(focusShield);
});

final appDailyLimitsProvider =
    StateNotifierProvider<AppDailyLimitsNotifier, AppDailyLimitsState>((ref) {
  final gateway = ref.watch(appDailyLimitsGatewayProvider);
  SharedPreferences? prefs;
  try {
    prefs = ref.watch(sharedPreferencesProvider);
  } catch (_) {
    prefs = null;
  }
  return AppDailyLimitsNotifier(gateway, prefs: prefs);
});
