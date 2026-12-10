import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/widgets/arete_shimmer.dart';
import '../data/app_daily_limits_provider.dart';
import '../domain/digital_wellbeing_model.dart';
import 'app_usage_limits_card.dart';

/// Complete Screen-Time Statistics Card organized in a 3-tier hierarchy:
/// 1. TOTAL SCREEN TIME centerpiece in distinct theme accent gradient (+ previous-day delta)
/// 2. 2x2 Quick Statistics grid (Total Unlocks, Daily Average, Most Used App, Apps Used)
/// 3. Compact Bottom Section: MOST USED APPS (top 1 on 244px Home card / top 3 expanded + View All)
class ScreenTimeStatsCard extends ConsumerWidget {
  const ScreenTimeStatsCard({
    super.key,
    this.compactCarousel = true,
    this.wellbeingStats,
    this.showMostUsedApps = true,
  });

  /// When true, fits cleanly inside Today's uniform 244px Summary Carousel.
  /// When false, renders the expanded Digital Wellbeing analytics breakdown.
  final bool compactCarousel;
  final DigitalWellbeingStats? wellbeingStats;
  final bool showMostUsedApps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final limitsState = ref.watch(appDailyLimitsProvider);
    final notifier = ref.read(appDailyLimitsProvider.notifier);

    final isInitialSync = limitsState.isLoading && limitsState.apps.isEmpty;

    final int totalMinutesEffective = wellbeingStats != null && wellbeingStats!.totalScreenTimeMinutes > 0
        ? wellbeingStats!.totalScreenTimeMinutes
        : (limitsState.effectiveTotalSeconds ~/ 60);
    final String totalTimeStr = wellbeingStats != null && wellbeingStats!.totalScreenTimeMinutes > 0
        ? wellbeingStats!.formattedTotalTime
        : (isInitialSync ? 'Syncing…' : limitsState.formattedTotalTime);

    final String avgDailyStr = wellbeingStats != null && wellbeingStats!.averageDailyMinutes > 0
        ? wellbeingStats!.formattedAverageDailyTime
        : (isInitialSync ? '—' : limitsState.formattedAverageDailyTime);

    final int unlocksCount = wellbeingStats != null && wellbeingStats!.deviceUnlockCount > 0
        ? wellbeingStats!.deviceUnlockCount
        : limitsState.deviceUnlockCount;

    final int maxAppsShown = compactCarousel ? 1 : 3;
    final topAppsFromLimits = limitsState.topUsedApps(maxAppsShown);
    final wbApps = wellbeingStats?.appDetails ?? const <AppUsageDetail>[];

    final String mostUsedAppName;
    if (topAppsFromLimits.isNotEmpty) {
      mostUsedAppName = topAppsFromLimits.first.appName;
    } else if (wbApps.isNotEmpty) {
      mostUsedAppName = wbApps.first.appName;
    } else {
      mostUsedAppName = isInitialSync ? '—' : 'None yet';
    }

    final int appsUsedCount = wellbeingStats != null && wellbeingStats!.appsUsedCount > 0
        ? wellbeingStats!.appsUsedCount
        : limitsState.effectiveAppsUsedCount;

    final _DeltaInfo delta = _computeYesterdayDelta(
      limitsState: limitsState,
      wellbeingStats: wellbeingStats,
      todayTotalMinutes: totalMinutesEffective,
      isInitialSync: isInitialSync,
    );

    final dividerColor = cs.outlineVariant.withValues(alpha: 0.28);

    // Distinct harmonized accents for Quick Statistics (avoiding flat grey monochrome)
    final Color accentUnlocks = cs.primary;
    final Color accentAvg = cs.secondary;
    final Color accentTopApp = cs.tertiary;
    final Color accentAppsCount = Color.lerp(cs.primary, cs.tertiary, 0.45)!;

    final useGradient = AreteSurface.isGradientEnabled(context);

    // Distinct accent gradient strictly for the main Total Screen Time centerpiece
    final List<Color> heroColors = [
      cs.primary,
      Color.lerp(cs.primary, cs.secondary, isDark ? 0.55 : 0.42)!,
    ];

    final heroTextStyle = theme.textTheme.displayMedium?.copyWith(
      fontSize: isInitialSync
          ? (compactCarousel ? 22 : 26)
          : (compactCarousel ? 28 : 34),
      fontWeight: FontWeight.w900,
      letterSpacing: -1.1,
      height: 1.05,
      color: useGradient ? Colors.white : cs.primary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final Widget bodyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header strip: Eyebrow + Status Dot + Permissions/Insights actions
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'TOTAL SCREEN TIME',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: cs.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isInitialSync ? 'Syncing' : 'Live',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!limitsState.hasUsagePermission && !limitsState.isLoading)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: InkWell(
                          key: const ValueKey('app_limits_grant_access_chip'),
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => notifier.openUsageStatsSettings(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: cs.error.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: cs.error.withValues(alpha: 0.38),
                              ),
                            ),
                            child: Text(
                              'Grant Stats',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: cs.error,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (compactCarousel)
                      InkWell(
                        key: const ValueKey('screentime_open_wellbeing_btn'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => GoRouter.maybeOf(context)?.push('/more/wellbeing'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Insights',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: cs.primary,
                                ),
                              ),
                              const SizedBox(width: 1),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 14,
                                color: cs.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),

        SizedBox(height: compactCarousel ? 3 : 6),

        // A. PRIMARY SECTION: Distinctively Colored Total Screen Time Centerpiece
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: useGradient
                    ? ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) => LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: heroColors,
                        ).createShader(bounds),
                        child: Text(
                          totalTimeStr,
                          key: const ValueKey('stats_total_screen_time'),
                          style: heroTextStyle,
                        ),
                      )
                    : Text(
                        totalTimeStr,
                        key: const ValueKey('stats_total_screen_time'),
                        style: heroTextStyle,
                      ),
              ),
            ),
            const SizedBox(width: 8),
            if (delta.text != null)
              Flexible(
                child: _ComparisonChip(
                  icon: delta.icon,
                  label: delta.text!,
                  tone: delta.tone,
                ),
              )
            else
              Flexible(
                child: Text(
                  limitsState.hasUsagePermission || wellbeingStats != null
                      ? 'Today'
                      : 'Needs Usage Access',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),

        SizedBox(height: compactCarousel ? 6 : 12),
        Divider(height: 1, thickness: 0.85, color: dividerColor),
        SizedBox(height: compactCarousel ? 6 : 11),

        // B. SECONDARY SECTION: 2x2 Quick Statistics Grid (Differentiated from Main Metric)
        Row(
          children: [
            Expanded(
              child: _QuickStatCell(
                icon: Icons.lock_open_rounded,
                accentColor: accentUnlocks,
                valueKey: const ValueKey('stats_total_unlocks'),
                value: isInitialSync ? '—' : '$unlocksCount',
                label: 'Total Unlocks',
                compact: compactCarousel,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickStatCell(
                icon: Icons.show_chart_rounded,
                accentColor: accentAvg,
                valueKey: const ValueKey('stats_daily_average'),
                value: avgDailyStr,
                label: 'Daily Average',
                compact: compactCarousel,
              ),
            ),
          ],
        ),
        SizedBox(height: compactCarousel ? 5 : 9),
        Row(
          children: [
            Expanded(
              child: _QuickStatCell(
                icon: Icons.apps_rounded,
                accentColor: accentTopApp,
                valueKey: const ValueKey('stats_most_used_app'),
                value: mostUsedAppName,
                label: 'Most Used App',
                compact: compactCarousel,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickStatCell(
                icon: Icons.grid_view_rounded,
                accentColor: accentAppsCount,
                valueKey: const ValueKey('stats_apps_used'),
                value: isInitialSync ? '—' : '$appsUsedCount',
                label: 'Apps Used',
                compact: compactCarousel,
              ),
            ),
          ],
        ),

        // C. BOTTOM SECTION: MOST USED APPS (Compact Top 1 on Home 244px / Top 3 Expanded + View All)
        if (showMostUsedApps) ...[
          SizedBox(height: compactCarousel ? 6 : 11),
          Divider(height: 1, thickness: 0.85, color: dividerColor),
          SizedBox(height: compactCarousel ? 5 : 9),
          Row(
            children: [
              Text(
                'MOST USED APPS',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.85,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (limitsState.activeLimitsCount > 0 &&
                  !limitsState.isAccessibilityConnected)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => notifier.openAccessibilitySettings(),
                      child: Text(
                        'Enable Accessibility (${limitsState.activeLimitsCount})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: cs.error,
                        ),
                      ),
                    ),
                  ),
                ),
              InkWell(
                key: const ValueKey('screentime_view_all_apps_btn'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => showAllAppsLimitsSheet(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                        ),
                      ),
                      const SizedBox(width: 1),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 13.5,
                        color: cs.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compactCarousel ? 4 : 8),
          _buildTopAppsSection(
            context: context,
            theme: theme,
            limitsState: limitsState,
            topApps: topAppsFromLimits,
            wbApps: wbApps,
            isInitialSync: isInitialSync,
            maxShown: maxAppsShown,
          ),
        ],

        // Optional Category Breakdown when expanded on Digital Wellbeing / Tasks->Wellbeing
        if (!compactCarousel && wellbeingStats != null) ...[
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 0.9, color: dividerColor),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  if (wellbeingStats!.productivePercentage > 0)
                    Expanded(
                      flex: (wellbeingStats!.productivePercentage * 100)
                          .round()
                          .clamp(1, 100),
                      child: Container(color: AppColors.statusGreen),
                    ),
                  if (wellbeingStats!.distractionPercentage > 0)
                    Expanded(
                      flex: (wellbeingStats!.distractionPercentage * 100)
                          .round()
                          .clamp(1, 100),
                      child: Container(color: AppColors.statusRed),
                    ),
                  if (wellbeingStats!.neutralPercentage > 0)
                    Expanded(
                      flex: (wellbeingStats!.neutralPercentage * 100)
                          .round()
                          .clamp(1, 100),
                      child: Container(color: cs.outlineVariant),
                    ),
                  if (wellbeingStats!.totalScreenTimeMinutes == 0)
                    Expanded(
                      child: Container(color: cs.surfaceContainerHighest),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _CategoryDotLabel(
                label: 'Productive',
                value: wellbeingStats!.formattedProductiveTime,
                color: AppColors.statusGreen,
              ),
              _CategoryDotLabel(
                label: 'Distraction',
                value: wellbeingStats!.formattedDistractionTime,
                color: AppColors.statusRed,
              ),
              _CategoryDotLabel(
                label: 'Neutral',
                value: '${wellbeingStats!.neutralMinutes}m',
                color: cs.outlineVariant,
              ),
            ],
          ),
        ],
      ],
    );

    final Widget cardContent = AreteSurface.frostedGlass(
      context: context,
      radius: 26,
      child: Container(
        key: const ValueKey('screen_time_analytics_card'),
        decoration: AreteSurface.cardDecoration(
          context,
          radius: 26,
          subtleAccentTint: true,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compactCarousel ? 16.0 : 20.0,
          vertical: compactCarousel ? 11.0 : 18.0,
        ),
        child: compactCarousel
            ? SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: bodyColumn,
              )
            : bodyColumn,
      ),
    );

    if (!compactCarousel) return cardContent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: cardContent,
    );
  }

  Widget _buildTopAppsSection({
    required BuildContext context,
    required ThemeData theme,
    required AppDailyLimitsState limitsState,
    required List<AppUsageLimitItem> topApps,
    required List<AppUsageDetail> wbApps,
    required bool isInitialSync,
    required int maxShown,
  }) {
    if (isInitialSync) {
      return AreteGlassShimmerList(
        itemCount: compactCarousel ? 1 : 3,
        itemHeight: 38,
        compact: true,
      );
    }

    if (topApps.isNotEmpty) {
      final int denomSeconds = compactCarousel && limitsState.effectiveTotalSeconds > 0
          ? limitsState.effectiveTotalSeconds
          : topApps.map((a) => a.usedSeconds).fold<int>(0, (a, b) => a > b ? a : b);

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: topApps.take(maxShown).map((app) {
          final double progress = denomSeconds > 0
              ? (app.usedSeconds / denomSeconds).clamp(0.06, 1.0)
              : 0.0;
          return _MostUsedAppRow(
            rowKey: ValueKey('screentime_top_app_${app.packageName}'),
            packageName: app.packageName,
            appName: app.appName,
            formattedTime: app.formattedUsedTime,
            iconBytes: limitsState.iconsByPackage[app.packageName],
            progress: progress,
            isLimitReached: app.isLimitReached,
            onTap: () => showSetAppDailyLimitSheet(context, app),
          );
        }).toList(),
      );
    }

    if (wbApps.isNotEmpty) {
      final topWb = wbApps.take(maxShown).toList();
      final int denomMin = compactCarousel && (wellbeingStats?.totalScreenTimeMinutes ?? 0) > 0
          ? wellbeingStats!.totalScreenTimeMinutes
          : topWb.map((a) => a.minutes).fold<int>(0, (a, b) => a > b ? a : b);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: topWb.map((app) {
          final double progress = denomMin > 0
              ? (app.minutes / denomMin).clamp(0.06, 1.0)
              : 0.0;
          final fallbackItem = AppUsageLimitItem(
            packageName: app.packageName,
            appName: app.appName,
            usedSeconds: app.minutes * 60,
            usedMinutes: app.minutes,
            limitMinutes: 0,
            isLimitReached: false,
            launches: app.launches,
          );
          return _MostUsedAppRow(
            rowKey: ValueKey('screentime_top_app_${app.packageName}'),
            packageName: app.packageName,
            appName: app.appName,
            formattedTime: app.formattedTime,
            iconBytes: app.iconBytes ?? limitsState.iconsByPackage[app.packageName],
            progress: progress,
            isLimitReached: false,
            onTap: () => showSetAppDailyLimitSheet(context, fallbackItem),
          );
        }).toList(),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        limitsState.hasUsagePermission
            ? 'No app usage recorded yet today'
            : 'Grant Usage Access to view top apps',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  _DeltaInfo _computeYesterdayDelta({
    required AppDailyLimitsState limitsState,
    required DigitalWellbeingStats? wellbeingStats,
    required int todayTotalMinutes,
    required bool isInitialSync,
  }) {
    if (isInitialSync) return const _DeltaInfo();

    final String? nativeText = limitsState.yesterdayComparisonText;
    if (nativeText != null) {
      final diff = limitsState.yesterdayDeltaSeconds;
      if (diff.abs() < 60) {
        return const _DeltaInfo(
          icon: Icons.horizontal_rule_rounded,
          text: 'Same as yesterday',
          tone: _DeltaTone.neutral,
        );
      }
      return _DeltaInfo(
        icon: diff > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
        text: nativeText,
        tone: diff > 0 ? _DeltaTone.higher : _DeltaTone.lower,
      );
    }

    final yMin = wellbeingStats?.yesterdayScreenTimeMinutes ?? 0;
    if (yMin > 0 && todayTotalMinutes > 0) {
      final diffMin = todayTotalMinutes - yMin;
      if (diffMin == 0) {
        return const _DeltaInfo(
          icon: Icons.horizontal_rule_rounded,
          text: 'Same as yesterday',
          tone: _DeltaTone.neutral,
        );
      }
      final formatted = formatAppUsageDuration(diffMin.abs() * 60);
      return _DeltaInfo(
        icon: diffMin > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
        text: diffMin > 0 ? '$formatted more than yesterday' : '$formatted less than yesterday',
        tone: diffMin > 0 ? _DeltaTone.higher : _DeltaTone.lower,
      );
    }

    return const _DeltaInfo();
  }
}

enum _DeltaTone { lower, higher, neutral }

class _DeltaInfo {
  const _DeltaInfo({
    this.icon = Icons.horizontal_rule_rounded,
    this.text,
    this.tone = _DeltaTone.neutral,
  });

  final IconData icon;
  final String? text;
  final _DeltaTone tone;
}

class _ComparisonChip extends StatelessWidget {
  const _ComparisonChip({
    required this.icon,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final _DeltaTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color fg = switch (tone) {
      _DeltaTone.lower => AppColors.statusGreen,
      _DeltaTone.higher => theme.colorScheme.secondary,
      _DeltaTone.neutral => theme.colorScheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatCell extends StatelessWidget {
  const _QuickStatCell({
    required this.icon,
    required this.accentColor,
    required this.value,
    required this.label,
    this.valueKey,
    this.compact = true,
  });

  final IconData icon;
  final Color accentColor;
  final String value;
  final String label;
  final Key? valueKey;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: compact ? 24 : 28,
          height: compact ? 24 : 28,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: isDark ? 0.18 : 0.11),
            borderRadius: BorderRadius.circular(compact ? 7 : 8),
            border: Border.all(
              color: accentColor.withValues(alpha: isDark ? 0.30 : 0.20),
              width: 0.7,
            ),
          ),
          child: Icon(
            icon,
            size: compact ? 12.5 : 14,
            color: accentColor,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                key: valueKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 12.5 : 13.5,
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                  color: theme.colorScheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 9.5 : 10,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MostUsedAppRow extends StatelessWidget {
  const _MostUsedAppRow({
    required this.packageName,
    required this.appName,
    required this.formattedTime,
    required this.iconBytes,
    required this.progress,
    required this.isLimitReached,
    required this.onTap,
    this.rowKey,
  });

  final Key? rowKey;
  final String packageName;
  final String appName;
  final String formattedTime;
  final Uint8List? iconBytes;
  final double progress;
  final bool isLimitReached;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final Color barAccent = isLimitReached
        ? cs.error
        : Color.lerp(cs.primary, cs.secondary, 0.25)!;

    return InkWell(
      key: rowKey,
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
        child: Row(
          children: [
            AppIconBadge(
              appName: appName,
              packageName: packageName,
              iconBytes: iconBytes,
              size: 22,
              theme: theme,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formattedTime,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: isLimitReached ? cs.error : cs.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3.5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3.5,
                      backgroundColor: cs.outlineVariant.withValues(alpha: 0.22),
                      valueColor: AlwaysStoppedAnimation<Color>(barAccent),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDotLabel extends StatelessWidget {
  const _CategoryDotLabel({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label $value',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
