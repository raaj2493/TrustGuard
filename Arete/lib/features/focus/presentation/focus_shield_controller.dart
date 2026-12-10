import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../data/blocked_apps_repository.dart';
import '../data/focus_shield_service.dart';
import '../domain/blocked_app_model.dart';

class FocusShieldState {
  final bool isShieldEnabled;
  final bool alwaysOnAppBlocking;
  final bool strictMode;
  final bool ultraFocusMode;
  final bool isAccessibilityGranted;
  final bool isAccessibilityServiceConnected;
  final bool hasOverlayPermission;
  final bool isDeviceOwner;
  final bool isXiaomiDevice;
  final List<BlockedApp> installedApps;
  final Set<String> selectedPackages;
  final String searchQuery;
  final bool isLoading;
  final int liveInterruptionCount;

  const FocusShieldState({
    this.isShieldEnabled = false,
    this.alwaysOnAppBlocking = false,
    this.strictMode = false,
    this.ultraFocusMode = false,
    this.isAccessibilityGranted = false,
    this.isAccessibilityServiceConnected = false,
    this.hasOverlayPermission = false,
    this.isDeviceOwner = false,
    this.isXiaomiDevice = false,
    this.installedApps = const [],
    this.selectedPackages = const {},
    this.searchQuery = '',
    this.isLoading = false,
    this.liveInterruptionCount = 0,
  });

  List<BlockedApp> get filteredApps {
    if (searchQuery.trim().isEmpty) {
      return installedApps;
    }
    final q = searchQuery.toLowerCase().trim();
    return installedApps.where((app) {
      return app.appName.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();
  }

  int get selectedCount => selectedPackages.length;

  FocusShieldState copyWith({
    bool? isShieldEnabled,
    bool? alwaysOnAppBlocking,
    bool? strictMode,
    bool? ultraFocusMode,
    bool? isAccessibilityGranted,
    bool? isAccessibilityServiceConnected,
    bool? hasOverlayPermission,
    bool? isDeviceOwner,
    bool? isXiaomiDevice,
    List<BlockedApp>? installedApps,
    Set<String>? selectedPackages,
    String? searchQuery,
    bool? isLoading,
    int? liveInterruptionCount,
  }) {
    return FocusShieldState(
      isShieldEnabled: isShieldEnabled ?? this.isShieldEnabled,
      alwaysOnAppBlocking: alwaysOnAppBlocking ?? this.alwaysOnAppBlocking,
      strictMode: strictMode ?? this.strictMode,
      ultraFocusMode: ultraFocusMode ?? this.ultraFocusMode,
      isAccessibilityGranted:
          isAccessibilityGranted ?? this.isAccessibilityGranted,
      isAccessibilityServiceConnected:
          isAccessibilityServiceConnected ??
          this.isAccessibilityServiceConnected,
      hasOverlayPermission: hasOverlayPermission ?? this.hasOverlayPermission,
      isDeviceOwner: isDeviceOwner ?? this.isDeviceOwner,
      isXiaomiDevice: isXiaomiDevice ?? this.isXiaomiDevice,
      installedApps: installedApps ?? this.installedApps,
      selectedPackages: selectedPackages ?? this.selectedPackages,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      liveInterruptionCount:
          liveInterruptionCount ?? this.liveInterruptionCount,
    );
  }
}

class FocusShieldController extends StateNotifier<FocusShieldState> {
  final FocusShieldService _shieldService;
  final BlockedAppsRepository _repo;
  final SharedPreferences? _prefs;
  static const _ultraFocusKey = 'focus_ultra_screen_pinning_enabled';
  static const _alwaysOnKey = 'focus_always_on_app_blocking_enabled';

  FocusShieldController(this._shieldService, this._repo, this._prefs)
    : super(
        FocusShieldState(
          alwaysOnAppBlocking: _prefs?.getBool(_alwaysOnKey) ?? false,
        ),
      ) {
    init();
  }

  Future<void> init() async {
    state = state.copyWith(isLoading: true);
    final isGranted = await _shieldService.isAccessibilityServiceEnabled();
    final nativeStatus = await _shieldService.getShieldStatus();
    final isConnected = nativeStatus['isServiceConnected'] == true;
    final isXiaomi = await _shieldService.isXiaomiDevice();
    List<String> savedBlocked = const [];
    try {
      savedBlocked = await _repo.getBlockedPackageNames();
    } catch (_) {}

    if (!mounted) return;

    final Set<String> packagesToBlock;
    if (savedBlocked.isNotEmpty) {
      packagesToBlock = savedBlocked.toSet();
      packagesToBlock.add('com.google.android.youtube');
      packagesToBlock.add('app.morphe.android.youtube');
      packagesToBlock.add('com.instagram.android');
    } else {
      packagesToBlock = {
        'com.google.android.youtube',
        'app.morphe.android.youtube',
        'app.revanced.android.youtube',
        'com.vanced.android.youtube',
        'com.instagram.android',
        'com.instagram.lite',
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
      };
      try {
        await _repo.syncBlockedPackages(packagesToBlock, {
          for (final p in packagesToBlock) p: p,
        });
      } catch (_) {}
    }

    // Always-On App Blocking and Ultra Focus Lock are retired.
    await _prefs?.setBool(_alwaysOnKey, false);
    await _prefs?.setBool(_ultraFocusKey, false);

    if (!mounted) return;
    state = state.copyWith(
      isAccessibilityGranted: isGranted,
      isAccessibilityServiceConnected: isConnected,
      hasOverlayPermission: nativeStatus['hasOverlayPermission'] == true,
      isDeviceOwner: nativeStatus['isDeviceOwner'] == true,
      isXiaomiDevice: isXiaomi,
      selectedPackages: packagesToBlock,
      isShieldEnabled: true,
      alwaysOnAppBlocking: false,
      ultraFocusMode: false,
      isLoading: false,
    );

    // Sync to native SharedPreferences right away & force-disable legacy always-on blocking
    await _shieldService.setBlockedPackages(packagesToBlock.toList());
    await _shieldService.setAlwaysOnAppBlocking(
      false,
      blockedPackages: const [],
    );

    if (!mounted) return;
    await loadInstalledApps();
  }

  Future<void> checkPermission() async {
    final isGranted = await _shieldService.isAccessibilityServiceEnabled();
    final status = await _shieldService.getShieldStatus();
    if (!mounted) return;
    state = state.copyWith(
      isAccessibilityGranted: isGranted,
      isAccessibilityServiceConnected: status['isServiceConnected'] == true,
      hasOverlayPermission: status['hasOverlayPermission'] == true,
      isDeviceOwner: status['isDeviceOwner'] == true,
    );
  }

  Future<void> openAccessibilitySettings() async {
    await _shieldService.openAccessibilitySettings();
  }

  Future<void> openXiaomiAutostartSettings() async {
    await _shieldService.openXiaomiAutostartSettings();
  }

  Future<void> loadInstalledApps() async {
    if (!mounted) return;
    state = state.copyWith(isLoading: true);
    final apps = await _shieldService.getInstalledApps();
    final isGranted = await _shieldService.isAccessibilityServiceEnabled();
    final status = await _shieldService.getShieldStatus();
    if (!mounted) return;

    state = state.copyWith(
      installedApps: apps,
      isAccessibilityGranted: isGranted,
      isAccessibilityServiceConnected: status['isServiceConnected'] == true,
      isLoading: false,
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleShieldEnabled(bool enabled) {
    state = state.copyWith(isShieldEnabled: enabled);
    if (!enabled) {
      _shieldService.stopShield();
    }
  }

  void toggleStrictMode(bool enabled) {
    state = state.copyWith(strictMode: enabled);
  }

  Future<void> toggleAlwaysOnAppBlocking(bool enabled) async {
    state = state.copyWith(alwaysOnAppBlocking: enabled);
    await _prefs?.setBool(_alwaysOnKey, enabled);
    final res = await _shieldService.setAlwaysOnAppBlocking(
      enabled,
      blockedPackages: state.selectedPackages.toList(),
    );
    if (mounted && res != null) {
      state = state.copyWith(
        alwaysOnAppBlocking: res['enabled'] == true,
        isAccessibilityGranted:
            (res['isServiceEnabled'] as bool?) ?? state.isAccessibilityGranted,
        isAccessibilityServiceConnected:
            (res['isServiceConnected'] as bool?) ??
            state.isAccessibilityServiceConnected,
      );
    }
  }

  Future<void> toggleUltraFocusMode(bool enabled) async {
    state = state.copyWith(ultraFocusMode: enabled);
    await _prefs?.setBool(_ultraFocusKey, enabled);
  }

  Future<void> togglePackage(String packageName, String appName) async {
    final updated = Set<String>.from(state.selectedPackages);
    final bool willBeBlocked;
    if (updated.contains(packageName)) {
      updated.remove(packageName);
      willBeBlocked = false;
    } else {
      updated.add(packageName);
      willBeBlocked = true;
    }

    state = state.copyWith(selectedPackages: updated);
    await _repo.setAppBlocked(packageName, appName, willBeBlocked);
    await _shieldService.setBlockedPackages(updated.toList());
  }

  bool _isProtectedUpiOrBanking(String pkg) {
    final p = pkg.toLowerCase();
    return p.contains('upi') ||
        p.contains('npci') ||
        p.contains('paisa') ||
        p.contains('paytm') ||
        p.contains('phonepe') ||
        p.contains('gpay') ||
        p.contains('.tez') ||
        p.contains('bhim') ||
        p.contains('payzapp') ||
        p.contains('fampay') ||
        p.contains('bharatpe') ||
        p.contains('dreamplug') ||
        p.contains('navi') ||
        p.contains('jupiter') ||
        p.contains('fi.banking') ||
        p.contains('mobikwik') ||
        p.contains('freecharge') ||
        p.contains('hdfc') ||
        p.contains('icici') ||
        p.contains('kotak') ||
        p.contains('sbi.') ||
        p.contains('axis.') ||
        (p.contains('bank') && !p.contains('powerbank') && !p.contains('game'));
  }

  Future<void> selectAll() async {
    final eligibleApps = state.installedApps
        .where((a) => !_isProtectedUpiOrBanking(a.packageName))
        .toList();
    final allPkgs = eligibleApps.map((a) => a.packageName).toSet();
    state = state.copyWith(selectedPackages: allPkgs);
    final names = {
      for (final a in eligibleApps) a.packageName: a.appName,
    };
    await _repo.syncBlockedPackages(allPkgs, names);
    await _shieldService.setBlockedPackages(allPkgs.toList());
  }

  Future<void> deselectAll() async {
    state = state.copyWith(selectedPackages: {});
    await _repo.syncBlockedPackages({}, {});
    await _shieldService.setBlockedPackages([]);
  }

  void updateInterruptionCount(int count) {
    state = state.copyWith(liveInterruptionCount: count);
  }
}

final focusShieldProvider =
    StateNotifierProvider<FocusShieldController, FocusShieldState>((ref) {
      final service = ref.watch(focusShieldServiceProvider);
      final repo = ref.watch(blockedAppsRepositoryProvider);
      final prefs = ref.watch(sharedPreferencesProvider);
      return FocusShieldController(service, repo, prefs);
    });
