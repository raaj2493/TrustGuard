import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/theme/movie_edition_theme.dart';
import '../../../core/theme/scenic_theme_extension.dart';
import '../../../core/widgets/arete_card.dart';
import '../data/screen_time_providers.dart';
import '../domain/reel_analytics_model.dart';

class ReelsAnalyticsScreen extends ConsumerStatefulWidget {
  const ReelsAnalyticsScreen({super.key});

  @override
  ConsumerState<ReelsAnalyticsScreen> createState() =>
      _ReelsAnalyticsScreenState();
}

class _ReelsAnalyticsScreenState extends ConsumerState<ReelsAnalyticsScreen>
    with WidgetsBindingObserver {
  bool _showMonthly = false; // false = 7-day Weekly, true = 30-day Monthly
  bool _chartMetricWatchTime = false; // false = Reels count, true = Watch time
  String? _selectedDateKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      ref.read(reelAnalyticsProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(reelAnalyticsProvider.notifier).refresh(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final isMovie = MovieEditionTheme.isMovieEdition(settings.themePalette) ||
        ScenicThemeExtension.isScenicTheme(settings.themePalette);
    final hasBackdrop = AreteScreenCanvas.hasParentBackdropOf(context);
    final analyticsAsync = ref.watch(reelAnalyticsProvider);

    return Scaffold(
      backgroundColor: hasBackdrop
          ? Colors.transparent
          : (MovieEditionTheme.isMovieEdition(settings.themePalette)
              ? (isDark ? const Color(0xFF0A090F) : const Color(0xFFF6F2F4))
              : theme.scaffoldBackgroundColor),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: theme.colorScheme.onSurface,
        elevation: 0,
        title: Text(
          'Reels & Brain Analytics',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh live stats',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(reelAnalyticsProvider.notifier).refresh(),
          ),
        ],
      ),
      body: AreteScreenCanvas(
        seedOffset: 5,
        child: analyticsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Unable to load Reel analytics: $err',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.read(reelAnalyticsProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              if (!data.hasAccessibilityPermission || !data.isMonitoring) ...[
                _buildPermissionBanner(context, theme, data),
                const SizedBox(height: 16),
              ],
              _buildBrainConditionHeroCard(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildDailyLimitGuardCard(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildBrainProgressionShowcaseCard(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildTodayAndYesterdayRow(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildOverallStatisticsCard(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildHistoricalChartSection(context, theme, isDark, isMovie, data),
              const SizedBox(height: 16),
              _buildDailyHistoryInspector(context, theme, isDark, isMovie, data),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildPermissionBanner(
    BuildContext context,
    ThemeData theme,
    ReelAnalyticsData data,
  ) {
    final color = theme.colorScheme.primary;
    return AreteCard(
      padding: const EdgeInsets.all(16),
      backgroundColor: color.withValues(alpha: 0.12),
      borderColor: color.withValues(alpha: 0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.hasAccessibilityPermission
                      ? 'Reels Detector Rebinding'
                      : 'Enable Live Instagram Reel Counter',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Turn on Areté Focus Shield in Accessibility Settings so Reels and watch time are tracked automatically in real time.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    await ref
                        .read(reelAnalyticsProvider.notifier)
                        .openAccessibilitySettings();
                  },
                  icon: const Icon(Icons.settings_accessibility_rounded, size: 18),
                  label: const Text('Open Accessibility Settings'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrainConditionHeroCard(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final condition = data.brainCondition;
    final accent = condition.accentColor(isMovieEdition: isMovie);
    final stageProgress = BrainConditionLevel.stageProgress(data.todayCount);

    final useGradient = AreteSurface.isGradientEnabled(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: useGradient
            ? null
            : (isDark
                ? theme.colorScheme.surfaceContainerHigh
                : theme.colorScheme.surface),
        gradient: useGradient
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: (isMovie && isDark)
                    ? [
                        const Color(0xEB181115),
                        accent.withValues(alpha: 0.16),
                        const Color(0xF00D0A0C),
                      ]
                    : isDark
                        ? [
                            theme.colorScheme.surfaceContainerHigh,
                            accent.withValues(alpha: 0.14),
                          ]
                        : isMovie
                            ? [
                                const Color(0xF4FFFFFF),
                                accent.withValues(alpha: 0.11),
                                const Color(0xECF8F1F4),
                              ]
                            : [
                                theme.colorScheme.surface,
                                accent.withValues(alpha: 0.10),
                              ],
              )
            : null,
        border: Border.all(
          color: accent.withValues(alpha: isMovie ? 0.42 : 0.30),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BrainConditionVisualWidget(
                reelCount: data.todayCount,
                size: 84,
                isMovieEdition: isMovie,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  condition.label.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (data.isMonitoring)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'LIVE',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data.todayCount} Reels Today',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      condition.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // 4-Stage Brain Condition Threshold Bar
          Row(
            children: BrainConditionLevel.values.map((stage) {
              final isCurrent = stage == condition;
              final isPassed = stage.index < condition.index;
              final stageColor = stage.accentColor(isMovieEdition: isMovie);
              final fill = isPassed
                  ? 1.0
                  : isCurrent
                      ? stageProgress.clamp(0.12, 1.0)
                      : 0.0;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: stage == BrainConditionLevel.overloaded ? 0 : 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: fill,
                          minHeight: 6,
                          backgroundColor: stageColor.withValues(alpha: 0.16),
                          valueColor: AlwaysStoppedAnimation<Color>(stageColor),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        stage.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight:
                              isCurrent ? FontWeight.w800 : FontWeight.w500,
                          color: isCurrent
                              ? stageColor
                              : theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyLimitGuardCard(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final notifier = ref.read(reelAnalyticsProvider.notifier);
    final blockedColor = theme.colorScheme.error;
    final activeAccent = data.isBlockingActive
        ? blockedColor
        : data.limitEnabled
            ? (isMovie ? theme.colorScheme.primary : const Color(0xFF10B981))
            : theme.colorScheme.onSurfaceVariant;
    final statusLabel = data.isBlockingActive
        ? 'BLOCKED'
        : data.limitEnabled
            ? 'GUARD ON'
            : 'OFF';
    final progress = (data.todayCount / data.dailyLimit).clamp(0.0, 1.0);
    const presetLimits = <int>[10, 20, 30, 50, 100];

    return AreteCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: activeAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: activeAccent.withValues(alpha: 0.32),
                  ),
                ),
                child: Icon(
                  data.isBlockingActive
                      ? Icons.gpp_bad_rounded
                      : data.limitEnabled
                          ? Icons.shield_rounded
                          : Icons.shield_outlined,
                  size: 18,
                  color: activeAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'DAILY REELS LIMIT',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: data.isBlockingActive
                                ? blockedColor
                                : theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: activeAccent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: activeAccent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: activeAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.limitEnabled
                          ? 'Hard-blocks all Reels once daily goal hits'
                          : 'Track only • Enable toggle to block after limit',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                key: const Key('reels_limit_blocking_switch'),
                value: data.limitEnabled,
                activeColor: data.isBlockingActive
                    ? blockedColor
                    : activeAccent,
                activeTrackColor: (data.isBlockingActive
                        ? blockedColor
                        : activeAccent)
                    .withValues(alpha: 0.35),
                onChanged: (enabled) {
                  notifier.setReelsLimitConfig(
                    enabled: enabled,
                    dailyLimit: data.dailyLimit,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildLimitMetricPill(
                  theme: theme,
                  label: 'Watched',
                  value: '${data.todayCount}',
                  valueColor: data.limitReached
                      ? blockedColor
                      : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildLimitMetricPill(
                  theme: theme,
                  label: 'Daily Limit',
                  value: '${data.dailyLimit}',
                  valueColor: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildLimitMetricPill(
                  valueKey: const Key('reels_limit_remaining_value'),
                  theme: theme,
                  label: 'Remaining',
                  value: '${data.remainingReels}',
                  valueColor: data.remainingReels == 0
                      ? blockedColor
                      : const Color(0xFF10B981),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: isDark ? 0.35 : 0.7),
              valueColor: AlwaysStoppedAnimation<Color>(
                data.limitReached
                    ? blockedColor
                    : data.limitEnabled
                        ? activeAccent
                        : theme.colorScheme.primary,
              ),
            ),
          ),
          if (data.limitReached) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: (data.isBlockingActive
                        ? blockedColor
                        : const Color(0xFFF59E0B))
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (data.isBlockingActive
                          ? blockedColor
                          : const Color(0xFFF59E0B))
                      .withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    data.isBlockingActive
                        ? Icons.lock_rounded
                        : Icons.warning_amber_rounded,
                    size: 16,
                    color: data.isBlockingActive
                        ? blockedColor
                        : const Color(0xFFF59E0B),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      data.isBlockingActive
                          ? 'Daily limit reached (${data.todayCount}/${data.dailyLimit}). All Instagram Reels entry points are hard-blocked until midnight reset or toggling OFF.'
                          : 'Daily goal hit (${data.todayCount}/${data.dailyLimit}), but blocking is OFF. Turn ON the switch above to block any more Reels immediately.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        height: 1.35,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'DAILY GOAL PRESETS',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in presetLimits)
                _buildGoalChip(
                  chipKey: Key('reels_limit_preset_$preset'),
                  theme: theme,
                  isDark: isDark,
                  label: '$preset',
                  selected: data.dailyLimit == preset,
                  accentColor: activeAccent,
                  onTap: () => notifier.setReelsLimitConfig(
                    enabled: data.limitEnabled,
                    dailyLimit: preset,
                  ),
                ),
              _buildGoalChip(
                chipKey: const Key('reels_limit_custom_button'),
                theme: theme,
                isDark: isDark,
                label: presetLimits.contains(data.dailyLimit)
                    ? 'Custom'
                    : 'Custom (${data.dailyLimit})',
                selected: !presetLimits.contains(data.dailyLimit),
                accentColor: activeAccent,
                icon: Icons.tune_rounded,
                onTap: () => _showCustomLimitDialog(context, theme, data),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLimitMetricPill({
    Key? valueKey,
    required ThemeData theme,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        children: [
          Text(
            value,
            key: valueKey,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalChip({
    Key? chipKey,
    required ThemeData theme,
    required bool isDark,
    required String label,
    required bool selected,
    required Color accentColor,
    IconData? icon,
    required VoidCallback onTap,
  }) {
    final fillColor = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.35 : 0.65,
          );
    final textColor = selected
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;
    return InkWell(
      key: chipKey,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: textColor),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCustomLimitDialog(
    BuildContext context,
    ThemeData theme,
    ReelAnalyticsData data,
  ) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (_) => _CustomDailyLimitDialog(initialLimit: data.dailyLimit),
    );
    if (chosen != null && mounted) {
      await ref.read(reelAnalyticsProvider.notifier).setReelsLimitConfig(
            enabled: data.limitEnabled,
            dailyLimit: chosen,
          );
    }
  }

  Widget _buildBrainProgressionShowcaseCard(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final activeLevel = data.brainCondition;
    return AreteCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'BRAIN CONDITION PROGRESSION',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  activeLevel.meaningLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: activeLevel.accentColor(isMovieEdition: isMovie),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: BrainConditionLevel.values.map((stage) {
              final isSelected = stage == activeLevel;
              final stageColor = stage.accentColor(isMovieEdition: isMovie);
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(
                    right: stage == BrainConditionLevel.overloaded ? 0 : 6,
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? stageColor.withValues(alpha: 0.16)
                        : theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.25,
                          ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? stageColor
                          : theme.colorScheme.outline.withValues(alpha: 0.15),
                      width: isSelected ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      BrainConditionVisualWidget(
                        reelCount: stage.sampleReelCount,
                        size: 46,
                        isMovieEdition: isMovie,
                        showVitalityPill: false,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        stage.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? stageColor
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stage.thresholdRangeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 8.8,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayAndYesterdayRow(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final avgSecToday = data.averageSecondsPerReelToday.round();
    final diffCount = data.vsYesterdayCountDiff;
    final diffText = diffCount == 0
        ? 'Same as yesterday'
        : diffCount > 0
            ? '+$diffCount vs yesterday'
            : '$diffCount vs yesterday';
    final diffColor = diffCount <= 0
        ? const Color(0xFF10B981)
        : theme.colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPrimaryStatCard(
                theme: theme,
                isMovie: isMovie,
                badge: 'TODAY',
                badgeColor: theme.colorScheme.primary,
                reelCount: data.todayCount,
                watchTimeLabel: ReelAnalyticsData.formatDuration(
                  data.todayWatchSeconds,
                ),
                footerIcon: Icons.timer_outlined,
                footerText: avgSecToday > 0
                    ? 'Avg ${avgSecToday}s / Reel'
                    : 'Avg -- / Reel',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPrimaryStatCard(
                theme: theme,
                isMovie: isMovie,
                badge: 'YESTERDAY',
                badgeColor: theme.colorScheme.secondary,
                reelCount: data.yesterdayCount,
                watchTimeLabel: ReelAnalyticsData.formatDuration(
                  data.yesterdayWatchSeconds,
                ),
                footerIcon: diffCount <= 0
                    ? Icons.trending_down_rounded
                    : Icons.trending_up_rounded,
                footerText: diffText,
                footerColor: diffColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPrimaryStatCard({
    required ThemeData theme,
    required bool isMovie,
    required String badge,
    required Color badgeColor,
    required int reelCount,
    required String watchTimeLabel,
    required IconData footerIcon,
    required String footerText,
    Color? footerColor,
  }) {
    return AreteCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                badge,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Icon(
                Icons.movie_filter_outlined,
                size: 16,
                color: badgeColor.withValues(alpha: 0.8),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$reelCount',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Reels',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: isMovie ? 0.35 : 0.55,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    watchTimeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                footerIcon,
                size: 14,
                color: footerColor ?? theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  footerText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: footerColor ?? theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverallStatisticsCard(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    return AreteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_graph_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'OVERALL LIFETIME STATISTICS',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMiniMetricTile(
                  theme: theme,
                  label: 'Total Reels Watched',
                  value: '${data.totalCount}',
                  sublabel: 'Since tracking began',
                  icon: Icons.play_circle_outline_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniMetricTile(
                  theme: theme,
                  label: 'Total Time Spent',
                  value: ReelAnalyticsData.formatDuration(
                    data.totalWatchSeconds,
                  ),
                  sublabel: 'Active Reel screen time',
                  icon: Icons.hourglass_bottom_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMiniMetricTile(
                  theme: theme,
                  label: 'Daily Avg Count',
                  value: '${data.dailyAverageCount.toStringAsFixed(1)} / day',
                  sublabel: 'Across ${data.trackedDaysCount} active days',
                  icon: Icons.calendar_today_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniMetricTile(
                  theme: theme,
                  label: 'Daily Avg Time',
                  value: ReelAnalyticsData.formatDuration(
                    data.dailyAverageWatchSeconds,
                  ),
                  sublabel: data.sessionCount > 0
                      ? 'Last session: ${data.sessionCount} Reels'
                      : 'Per tracked day',
                  icon: Icons.timelapse_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetricTile({
    required ThemeData theme,
    required String label,
    required String value,
    required String sublabel,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 10.5,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoricalChartSection(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final records = _showMonthly ? data.last30Days : data.last7Days;
    final periodReels =
        _showMonthly ? data.monthlyReelCount : data.weeklyReelCount;
    final periodWatch =
        _showMonthly ? data.monthlyWatchSeconds : data.weeklyWatchSeconds;

    final maxVal = records.fold<int>(
      1,
      (prev, r) => math.max(
        prev,
        _chartMetricWatchTime ? r.watchSeconds : r.count,
      ),
    );

    return AreteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _showMonthly ? 'MONTHLY USAGE (30 DAYS)' : 'WEEKLY USAGE (7 DAYS)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$periodReels Reels • ${ReelAnalyticsData.formatDuration(periodWatch)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              // Period Toggle (7D / 30D)
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildToggleChip(
                      theme: theme,
                      label: '7D',
                      selected: !_showMonthly,
                      onTap: () => setState(() => _showMonthly = false),
                    ),
                    _buildToggleChip(
                      theme: theme,
                      label: '30D',
                      selected: _showMonthly,
                      onTap: () => setState(() => _showMonthly = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Metric selector (Reels vs Watch Time)
          Row(
            children: [
              ChoiceChip(
                label: const Text('Reels Count'),
                selected: !_chartMetricWatchTime,
                onSelected: (_) => setState(() => _chartMetricWatchTime = false),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Time Spent'),
                selected: _chartMetricWatchTime,
                onSelected: (_) => setState(() => _chartMetricWatchTime = true),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: records.map((record) {
                final rawVal =
                    _chartMetricWatchTime ? record.watchSeconds : record.count;
                final ratio = (rawVal / maxVal).clamp(0.0, 1.0);
                final isSelected = _selectedDateKey == record.dateKey;
                final barColor = record.brainCondition.accentColor(
                  isMovieEdition: isMovie,
                );

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _selectedDateKey = record.dateKey;
                      });
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: _showMonthly ? 1.5 : 4.0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (!_showMonthly && rawVal > 0)
                            Text(
                              _chartMetricWatchTime
                                  ? ReelAnalyticsData.formatDuration(
                                      rawVal,
                                      compact: true,
                                    )
                                  : '$rawVal',
                              maxLines: 1,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            height: math.max(6, ratio * 102),
                            decoration: BoxDecoration(
                              color: rawVal == 0
                                  ? theme.colorScheme.outline.withValues(
                                      alpha: 0.18,
                                    )
                                  : barColor.withValues(
                                      alpha: isSelected ? 1.0 : 0.78,
                                    ),
                              borderRadius: BorderRadius.circular(
                                _showMonthly ? 3 : 6,
                              ),
                              border: isSelected
                                  ? Border.all(
                                      color: Colors.white,
                                      width: 1.2,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (!_showMonthly)
                            Text(
                              DateFormat('E').format(record.date).substring(0, 2),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (_showMonthly) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat('MMM d').format(records.first.date),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  'Tap any bar to inspect day',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  'Today',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleChip({
    required ThemeData theme,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: selected
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildDailyHistoryInspector(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    bool isMovie,
    ReelAnalyticsData data,
  ) {
    final history = data.fullHistoryNewestFirst.take(30).toList();
    final selectedRecord = history.firstWhere(
      (r) => r.dateKey == _selectedDateKey,
      orElse: () => history.first,
    );
    final selectedBrain = selectedRecord.brainCondition;
    final selectedAccent = selectedBrain.accentColor(isMovieEdition: isMovie);

    return AreteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DAILY HISTORY & DAY INSPECTOR',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                '${history.length} days logged',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Selected Day Inspection Spotlight
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selectedAccent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selectedAccent.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                BrainConditionVisualWidget(
                  reelCount: selectedRecord.count,
                  size: 52,
                  isMovieEdition: isMovie,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('EEEE, MMM d, yyyy')
                            .format(selectedRecord.date),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${selectedRecord.count} Reels • ${ReelAnalyticsData.formatDuration(selectedRecord.watchSeconds)} watched • ${selectedBrain.shortLabel}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Scrollable / tappable day rows
          ...history.take(14).map((day) {
            final isSelected = day.dateKey == selectedRecord.dateKey;
            final dayAccent = day.brainCondition.accentColor(
              isMovieEdition: isMovie,
            );
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _selectedDateKey = day.dateKey),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.colorScheme.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? theme.colorScheme.primary.withValues(alpha: 0.35)
                        : theme.colorScheme.outline.withValues(alpha: 0.10),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dayAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        DateFormat('EEE, MMM d').format(day.date),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      ReelAnalyticsData.formatDuration(day.watchSeconds),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: dayAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${day.count} Reels',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: dayAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CustomDailyLimitDialog extends StatefulWidget {
  final int initialLimit;

  const _CustomDailyLimitDialog({required this.initialLimit});

  @override
  State<_CustomDailyLimitDialog> createState() =>
      _CustomDailyLimitDialogState();
}

class _CustomDailyLimitDialogState extends State<_CustomDailyLimitDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialLimit}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitValue() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1 || parsed > 500) {
      setState(() {
        _errorText = 'Enter a number from 1 to 500';
      });
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set Daily Reels Limit'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'Max Reels per day (1 - 500)',
          hintText: 'e.g. 20, 35, 50',
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => _submitValue(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitValue,
          child: const Text('Save Limit'),
        ),
      ],
    );
  }
}

class _CustomReelGoalDialog extends StatefulWidget {
  final int initialGoal;

  const _CustomReelGoalDialog({required this.initialGoal});

  @override
  State<_CustomReelGoalDialog> createState() => _CustomReelGoalDialogState();
}

class _CustomReelGoalDialogState extends State<_CustomReelGoalDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialGoal}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitGoal() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null ||
        parsed < ReelAnalyticsData.minCustomReelGoal ||
        parsed > ReelAnalyticsData.maxCustomReelGoal) {
      setState(() {
        _errorText =
            'Enter a target from ${ReelAnalyticsData.minCustomReelGoal} to ${ReelAnalyticsData.maxCustomReelGoal}';
      });
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set Custom Reel Goal'),
      content: TextField(
        key: const Key('custom_reel_goal_input_field'),
        controller: _controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText:
              'Personal target (${ReelAnalyticsData.minCustomReelGoal} - ${ReelAnalyticsData.maxCustomReelGoal} Reels)',
          hintText: 'e.g. 30, 75, 120, 250',
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => _submitGoal(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitGoal,
          child: const Text('Save Goal'),
        ),
      ],
    );
  }
}
