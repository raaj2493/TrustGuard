import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/scenic_theme_extension.dart';

class AppSettings {
  final ThemeMode themeMode;
  final String
  colorPalette; // 'sage_coral', 'ocean_sunrise', 'berry_lavender', 'cyber_lime'
  final int dailyTaskTarget;
  final int defaultFocusMinutes;
  final int defaultShortBreakMinutes;
  final int defaultLongBreakMinutes;
  final int weekStartDay; // 1 = Monday, 7 = Sunday
  final int dailyFocusGoalMinutes;
  final bool hasCompletedTour;
  final bool gradientEffects;
  final bool glassmorphismEffects;
  final bool customBlockingEnabled;
  final bool expandedSignatureThemesEnabled;
  final bool enhancedConsistencyAnalyticsEnabled;
  final bool goalSubtasksEnabled;
  final bool smartDailyTaskManagementEnabled;
  final bool enhancedTypographyUiEnabled;
  final bool showFocusGoalSelector;
  final List<String> homeCardOrder;
  final List<String> heroCarouselCards;
  final double overlayOpacity;
  final double blockCardOpacity;
  final String blockCustomText;
  final String blockTextPosition; // 'above' | 'below'
  final double blockTextSizeSp;

  static const List<String> defaultHomeCardOrder = [
    'hero_summary',
    'today_tasks',
  ];

  static const List<String> defaultHeroCarouselCards = [
    'focus',
    'wellbeing',
    'habits',
  ];

  const AppSettings({
    this.themeMode = ThemeMode.light,
    this.colorPalette = 'sage_coral',
    this.dailyTaskTarget = 3,
    this.defaultFocusMinutes = 25,
    this.defaultShortBreakMinutes = 5,
    this.defaultLongBreakMinutes = 15,
    this.weekStartDay = 1,
    this.focusDurationPresets = const [15, 25, 45, 60],
    this.dailyFocusGoalMinutes = 120,
    this.hasCompletedTour = true,
    this.gradientEffects = false,
    this.glassmorphismEffects = false,
    this.customBlockingEnabled = false,
    this.expandedSignatureThemesEnabled = true,
    this.enhancedConsistencyAnalyticsEnabled = true,
    this.goalSubtasksEnabled = true,
    this.smartDailyTaskManagementEnabled = true,
    this.enhancedTypographyUiEnabled = true,
    this.showFocusGoalSelector = true,
    this.homeCardOrder = defaultHomeCardOrder,
    this.heroCarouselCards = defaultHeroCarouselCards,
    this.overlayOpacity = 1.0,
    this.blockCardOpacity = 0.35,
    this.blockCustomText = 'Lock in. Future you is watching.',
    this.blockTextPosition = 'above',
    this.blockTextSizeSp = 16.0,
  });

  final List<int> focusDurationPresets;

  String get themePalette => colorPalette;

  bool get isScenicTheme => ScenicThemeRegistry.isScenic(colorPalette);

  bool get isMovieEdition =>
      colorPalette == 'fifty_shades_movie' ||
      colorPalette == 'fifty_shades_grey' ||
      colorPalette == 'fifty_shades_darker' ||
      colorPalette == 'fifty_shades_freed';

  String get movieChapter {
    if (colorPalette == 'fifty_shades_darker') return 'darker';
    if (colorPalette == 'fifty_shades_freed') return 'freed';
    return 'grey';
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? colorPalette,
    int? dailyTaskTarget,
    int? defaultFocusMinutes,
    int? defaultShortBreakMinutes,
    int? defaultLongBreakMinutes,
    int? weekStartDay,
    List<int>? focusDurationPresets,
    int? dailyFocusGoalMinutes,
    bool? hasCompletedTour,
    bool? gradientEffects,
    bool? glassmorphismEffects,
    bool? customBlockingEnabled,
    bool? expandedSignatureThemesEnabled,
    bool? enhancedConsistencyAnalyticsEnabled,
    bool? goalSubtasksEnabled,
    bool? smartDailyTaskManagementEnabled,
    bool? enhancedTypographyUiEnabled,
    bool? showFocusGoalSelector,
    List<String>? homeCardOrder,
    List<String>? heroCarouselCards,
    double? overlayOpacity,
    double? blockCardOpacity,
    String? blockCustomText,
    String? blockTextPosition,
    double? blockTextSizeSp,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      colorPalette: colorPalette ?? this.colorPalette,
      dailyTaskTarget: dailyTaskTarget ?? this.dailyTaskTarget,
      defaultFocusMinutes: defaultFocusMinutes ?? this.defaultFocusMinutes,
      defaultShortBreakMinutes:
          defaultShortBreakMinutes ?? this.defaultShortBreakMinutes,
      defaultLongBreakMinutes:
          defaultLongBreakMinutes ?? this.defaultLongBreakMinutes,
      weekStartDay: weekStartDay ?? this.weekStartDay,
      focusDurationPresets: focusDurationPresets ?? this.focusDurationPresets,
      dailyFocusGoalMinutes:
          dailyFocusGoalMinutes ?? this.dailyFocusGoalMinutes,
      hasCompletedTour: hasCompletedTour ?? this.hasCompletedTour,
      gradientEffects: gradientEffects ?? this.gradientEffects,
      glassmorphismEffects: glassmorphismEffects ?? this.glassmorphismEffects,
      customBlockingEnabled:
          customBlockingEnabled ?? this.customBlockingEnabled,
      expandedSignatureThemesEnabled:
          expandedSignatureThemesEnabled ?? this.expandedSignatureThemesEnabled,
      enhancedConsistencyAnalyticsEnabled:
          enhancedConsistencyAnalyticsEnabled ??
              this.enhancedConsistencyAnalyticsEnabled,
      goalSubtasksEnabled: goalSubtasksEnabled ?? this.goalSubtasksEnabled,
      smartDailyTaskManagementEnabled:
          smartDailyTaskManagementEnabled ??
              this.smartDailyTaskManagementEnabled,
      enhancedTypographyUiEnabled:
          enhancedTypographyUiEnabled ?? this.enhancedTypographyUiEnabled,
      showFocusGoalSelector:
          showFocusGoalSelector ?? this.showFocusGoalSelector,
      homeCardOrder: homeCardOrder ?? this.homeCardOrder,
      heroCarouselCards: heroCarouselCards ?? this.heroCarouselCards,
      overlayOpacity: overlayOpacity ?? this.overlayOpacity,
      blockCardOpacity: blockCardOpacity ?? this.blockCardOpacity,
      blockCustomText: blockCustomText ?? this.blockCustomText,
      blockTextPosition: blockTextPosition ?? this.blockTextPosition,
      blockTextSizeSp: blockTextSizeSp ?? this.blockTextSizeSp,
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  static const _keyThemeMode = 'settings_theme_mode';
  static const _keyColorPalette = 'settings_color_palette';
  static const _keyDailyTarget = 'settings_daily_task_target';
  static const _keyFocusMinutes = 'settings_focus_minutes';
  static const _keyShortBreakMinutes = 'settings_short_break_minutes';
  static const _keyLongBreakMinutes = 'settings_long_break_minutes';
  static const _keyWeekStartDay = 'settings_week_start_day';
  static const _keyFocusDurationPresets = 'settings_focus_duration_presets';
  static const _keyDailyFocusGoalMinutes = 'settings_daily_focus_goal_minutes';
  static const _keyHasCompletedTour = 'settings_has_completed_tour';
  static const _keyMovieEditionActivated =
      'settings_fifty_shades_movie_edition_activated';
  static const _keyGradientEffects = 'settings_gradient_effects';
  static const _keyGlassmorphismEffects = 'settings_glassmorphism_effects';
  static const _keyCustomBlockingEnabled = 'settings_custom_blocking_enabled';
  static const _keyExpandedSignatureThemes =
      'settings_expanded_signature_themes_enabled';
  static const _keyEnhancedConsistencyAnalytics =
      'settings_enhanced_consistency_analytics_enabled';
  static const _keyGoalSubtasksEnabled = 'settings_goal_subtasks_enabled';
  static const _keySmartDailyTaskManagement =
      'settings_smart_daily_task_management_enabled';
  static const _keyEnhancedTypographyUi =
      'settings_enhanced_typography_ui_enabled';
  static const _keyShowFocusGoalSelector = 'settings_show_focus_goal_selector';
  static const _keyHomeCardOrder = 'settings_home_card_order';
  static const _keyHeroCarouselCards = 'settings_hero_carousel_cards';
  static const _keyOverlayOpacity = 'settings_overlay_opacity';
  static const _keyBlockCardOpacity = 'settings_block_card_opacity';
  static const _keyBlockCustomText = 'settings_block_custom_text';
  static const _keyBlockTextPosition = 'settings_block_text_position';
  static const _keyBlockTextSizeSp = 'settings_block_text_size_sp';
  static const _keyAlabasterPolishV1 = 'settings_alabaster_polish_v1';

  final SharedPreferences? _prefs;

  AppSettingsNotifier([this._prefs]) : super(const AppSettings()) {
    _loadSettings();
  }

  void _loadSettings() {
    if (_prefs == null) return;

    // One-time visual polish migration to Warm Alabaster & Botanical Sage
    // (users can switch back to Dark Mode or any other theme anytime).
    final alabasterMigrated = _prefs.getBool(_keyAlabasterPolishV1) ?? false;
    if (!alabasterMigrated) {
      _prefs.setString(_keyColorPalette, 'sage_coral');
      _prefs.setString(_keyThemeMode, 'light');
      _prefs.setBool(_keyGradientEffects, false);
      _prefs.setBool(_keyGlassmorphismEffects, false);
      _prefs.setBool(_keyMovieEditionActivated, true);
      _prefs.setBool(_keyAlabasterPolishV1, true);
    }

    final themeStr = _prefs.getString(_keyThemeMode) ?? 'light';
    ThemeMode themeMode = ThemeMode.light;
    if (themeStr == 'dark') themeMode = ThemeMode.dark;
    if (themeStr == 'system') themeMode = ThemeMode.system;

    var palette = _prefs.getString(_keyColorPalette) ?? 'sage_coral';
    if (palette == 'fifty_shades_movie') palette = 'fifty_shades_grey';
    if (palette == 'candy_pop') palette = 'sakura_blossom';
    if (palette == 'desert_bloom') palette = 'sunset_terracotta';
    if (palette == 'glacier_dream') palette = 'nordic_frost';
    if (palette == 'aurora_mint') palette = 'sage_coral';
    final dailyTarget = _prefs.getInt(_keyDailyTarget) ?? 3;
    final focusMinutes = _prefs.getInt(_keyFocusMinutes) ?? 25;
    final shortBreak = _prefs.getInt(_keyShortBreakMinutes) ?? 5;
    final longBreak = _prefs.getInt(_keyLongBreakMinutes) ?? 15;
    final weekStart = _prefs.getInt(_keyWeekStartDay) ?? 1;
    final dailyGoal = _prefs.getInt(_keyDailyFocusGoalMinutes) ?? 120;
    final hasTour = _prefs.getBool(_keyHasCompletedTour) ?? false;
    final gradientEffects = _prefs.getBool(_keyGradientEffects) ?? true;
    final glassmorphismEffects =
        _prefs.getBool(_keyGlassmorphismEffects) ?? true;
    final customBlockingEnabled =
        _prefs.getBool(_keyCustomBlockingEnabled) ?? false;
    final expandedSignatureThemes =
        _prefs.getBool(_keyExpandedSignatureThemes) ?? true;
    final enhancedConsistency =
        _prefs.getBool(_keyEnhancedConsistencyAnalytics) ?? true;
    final goalSubtasksEnabled =
        _prefs.getBool(_keyGoalSubtasksEnabled) ?? true;
    final smartDailyTasks =
        _prefs.getBool(_keySmartDailyTaskManagement) ?? true;
    final enhancedTypographyUi =
        _prefs.getBool(_keyEnhancedTypographyUi) ?? true;
    final showFocusGoalSelector =
        _prefs.getBool(_keyShowFocusGoalSelector) ?? true;
    final savedHomeCards = _prefs.getStringList(_keyHomeCardOrder);
    final homeCardOrder = (savedHomeCards != null && savedHomeCards.isNotEmpty)
        ? savedHomeCards
        : AppSettings.defaultHomeCardOrder;
    final savedHeroCarousel = _prefs.getStringList(_keyHeroCarouselCards);
    final heroCarouselCards =
        (savedHeroCarousel != null && savedHeroCarousel.isNotEmpty)
        ? savedHeroCarousel
        : AppSettings.defaultHeroCarouselCards;
    final overlayOpacity =
        (_prefs.getDouble(_keyOverlayOpacity) ?? 1.0).clamp(0.40, 1.0);
    final blockCardOpacity =
        (_prefs.getDouble(_keyBlockCardOpacity) ?? 0.35).clamp(0.0, 1.0);
    final blockCustomText = _prefs.getString(_keyBlockCustomText) ??
        'Lock in. Future you is watching.';
    final rawPos = _prefs.getString(_keyBlockTextPosition) ?? 'above';
    final blockTextPosition = (rawPos == 'below') ? 'below' : 'above';
    final blockTextSizeSp =
        (_prefs.getDouble(_keyBlockTextSizeSp) ?? 16.0).clamp(12.0, 28.0);

    if (!expandedSignatureThemes &&
        ScenicThemeRegistry.isExpandedTheme(palette)) {
      palette = 'velvet_coral';
    }

    final presetsStringList = _prefs.getStringList(_keyFocusDurationPresets);
    List<int> presets = const [15, 25, 45, 60];
    if (presetsStringList != null && presetsStringList.isNotEmpty) {
      presets = presetsStringList
          .map((s) => int.tryParse(s))
          .whereType<int>()
          .toList();
      if (presets.isEmpty) presets = const [15, 25, 45, 60];
    }

    state = AppSettings(
      themeMode: themeMode,
      colorPalette: palette,
      dailyTaskTarget: dailyTarget,
      defaultFocusMinutes: focusMinutes,
      defaultShortBreakMinutes: shortBreak,
      defaultLongBreakMinutes: longBreak,
      weekStartDay: weekStart,
      focusDurationPresets: presets,
      dailyFocusGoalMinutes: dailyGoal,
      hasCompletedTour: hasTour,
      gradientEffects: gradientEffects,
      glassmorphismEffects: glassmorphismEffects,
      customBlockingEnabled: customBlockingEnabled,
      expandedSignatureThemesEnabled: expandedSignatureThemes,
      enhancedConsistencyAnalyticsEnabled: enhancedConsistency,
      goalSubtasksEnabled: goalSubtasksEnabled,
      smartDailyTaskManagementEnabled: smartDailyTasks,
      enhancedTypographyUiEnabled: enhancedTypographyUi,
      showFocusGoalSelector: showFocusGoalSelector,
      homeCardOrder: homeCardOrder,
      heroCarouselCards: heroCarouselCards,
      overlayOpacity: overlayOpacity,
      blockCardOpacity: blockCardOpacity,
      blockCustomText: blockCustomText,
      blockTextPosition: blockTextPosition,
      blockTextSizeSp: blockTextSizeSp,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    String modeStr = 'system';
    if (mode == ThemeMode.light) modeStr = 'light';
    if (mode == ThemeMode.dark) modeStr = 'dark';
    await _prefs?.setString(_keyThemeMode, modeStr);
  }

  Future<void> setColorPalette(String palette) async {
    state = state.copyWith(colorPalette: palette);
    await _prefs?.setString(_keyColorPalette, palette);
  }

  Future<void> setDailyTaskTarget(int target) async {
    state = state.copyWith(dailyTaskTarget: target);
    await _prefs?.setInt(_keyDailyTarget, target);
  }

  Future<void> setFocusMinutes(int minutes) async {
    state = state.copyWith(defaultFocusMinutes: minutes);
    await _prefs?.setInt(_keyFocusMinutes, minutes);
  }

  Future<void> setShortBreakMinutes(int minutes) async {
    state = state.copyWith(defaultShortBreakMinutes: minutes);
    await _prefs?.setInt(_keyShortBreakMinutes, minutes);
  }

  Future<void> setLongBreakMinutes(int minutes) async {
    state = state.copyWith(defaultLongBreakMinutes: minutes);
    await _prefs?.setInt(_keyLongBreakMinutes, minutes);
  }

  Future<void> setWeekStartDay(int day) async {
    state = state.copyWith(weekStartDay: day);
    await _prefs?.setInt(_keyWeekStartDay, day);
  }

  Future<void> setFocusDurationPresets(List<int> presets) async {
    final cleaned = presets.where((p) => p > 0).toSet().toList()..sort();
    state = state.copyWith(focusDurationPresets: cleaned);
    await _prefs?.setStringList(
      _keyFocusDurationPresets,
      cleaned.map((p) => p.toString()).toList(),
    );
  }

  Future<void> setDailyFocusGoalMinutes(int minutes) async {
    final validMinutes = minutes > 0 ? minutes : 120;
    state = state.copyWith(dailyFocusGoalMinutes: validMinutes);
    await _prefs?.setInt(_keyDailyFocusGoalMinutes, validMinutes);
  }

  Future<void> setHasCompletedTour(bool completed) async {
    state = state.copyWith(hasCompletedTour: completed);
    await _prefs?.setBool(_keyHasCompletedTour, completed);
  }

  Future<void> setGradientEffects(bool enabled) async {
    state = state.copyWith(gradientEffects: enabled);
    await _prefs?.setBool(_keyGradientEffects, enabled);
  }

  Future<void> setGlassmorphismEffects(bool enabled) async {
    state = state.copyWith(glassmorphismEffects: enabled);
    await _prefs?.setBool(_keyGlassmorphismEffects, enabled);
  }

  Future<void> setCustomBlockingEnabled(bool enabled) async {
    state = state.copyWith(customBlockingEnabled: enabled);
    await _prefs?.setBool(_keyCustomBlockingEnabled, enabled);
  }

  Future<void> setExpandedSignatureThemesEnabled(bool enabled) async {
    String nextPalette = state.colorPalette;
    if (!enabled && ScenicThemeRegistry.isExpandedTheme(nextPalette)) {
      nextPalette = 'velvet_coral';
      await _prefs?.setString(_keyColorPalette, nextPalette);
    }
    state = state.copyWith(
      expandedSignatureThemesEnabled: enabled,
      colorPalette: nextPalette,
    );
    await _prefs?.setBool(_keyExpandedSignatureThemes, enabled);
  }

  Future<void> setEnhancedConsistencyAnalyticsEnabled(bool enabled) async {
    state = state.copyWith(enhancedConsistencyAnalyticsEnabled: enabled);
    await _prefs?.setBool(_keyEnhancedConsistencyAnalytics, enabled);
  }

  Future<void> setGoalSubtasksEnabled(bool enabled) async {
    state = state.copyWith(goalSubtasksEnabled: enabled);
    await _prefs?.setBool(_keyGoalSubtasksEnabled, enabled);
  }

  Future<void> setSmartDailyTaskManagementEnabled(bool enabled) async {
    state = state.copyWith(smartDailyTaskManagementEnabled: enabled);
    await _prefs?.setBool(_keySmartDailyTaskManagement, enabled);
  }

  Future<void> setEnhancedTypographyUiEnabled(bool enabled) async {
    state = state.copyWith(enhancedTypographyUiEnabled: enabled);
    await _prefs?.setBool(_keyEnhancedTypographyUi, enabled);
  }

  Future<void> setShowFocusGoalSelector(bool enabled) async {
    state = state.copyWith(showFocusGoalSelector: enabled);
    await _prefs?.setBool(_keyShowFocusGoalSelector, enabled);
  }

  Future<void> setHomeCardOrder(List<String> order) async {
    final cleaned = order.toSet().toList();
    state = state.copyWith(homeCardOrder: cleaned);
    await _prefs?.setStringList(_keyHomeCardOrder, cleaned);
  }

  Future<void> setHeroCarouselCards(List<String> cards) async {
    final cleaned = cards.toSet().toList();
    if (cleaned.isEmpty) return;
    state = state.copyWith(heroCarouselCards: cleaned);
    await _prefs?.setStringList(_keyHeroCarouselCards, cleaned);
  }

  Future<void> setOverlayOpacity(double opacity) async {
    final clamped = opacity.clamp(0.40, 1.0);
    state = state.copyWith(overlayOpacity: clamped);
    await _prefs?.setDouble(_keyOverlayOpacity, clamped);
  }

  Future<void> setBlockCardOpacity(double opacity) async {
    final clamped = opacity.clamp(0.0, 1.0);
    state = state.copyWith(blockCardOpacity: clamped);
    await _prefs?.setDouble(_keyBlockCardOpacity, clamped);
  }

  Future<void> setBlockCustomText(String text) async {
    state = state.copyWith(blockCustomText: text);
    await _prefs?.setString(_keyBlockCustomText, text);
  }

  Future<void> setBlockTextPosition(String position) async {
    final normalized = position == 'below' ? 'below' : 'above';
    state = state.copyWith(blockTextPosition: normalized);
    await _prefs?.setString(_keyBlockTextPosition, normalized);
  }

  Future<void> setBlockTextSizeSp(double sizeSp) async {
    final clamped = sizeSp.clamp(12.0, 28.0);
    state = state.copyWith(blockTextSizeSp: clamped);
    await _prefs?.setDouble(_keyBlockTextSizeSp, clamped);
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
      final prefs = ref.watch(sharedPreferencesProvider);
      return AppSettingsNotifier(prefs);
    });
