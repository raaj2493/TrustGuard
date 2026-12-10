import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/widgets/arete_card.dart';
import '../data/app_daily_limits_provider.dart';
import '../data/screen_time_providers.dart';
import '../domain/app_category_model.dart';
import '../domain/digital_wellbeing_model.dart';
import '../domain/reel_analytics_model.dart';
import 'app_categorization_sheet.dart';
import 'app_usage_limits_card.dart';
import 'live_screen_time_dashboard_card.dart';
import '../../focus/presentation/widgets/custom_blocking_config_card.dart';

class DigitalWellbeingScreen extends ConsumerWidget {
  const DigitalWellbeingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasBackdrop = AreteScreenCanvas.hasParentBackdropOf(context);
    return Scaffold(
      backgroundColor: hasBackdrop ? Colors.transparent : null,
      appBar: AppBar(
        title: const Text(
          'Digital Wellbeing',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Wellbeing Options',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 22,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) {
              if (value == 'regain') {
                showReGainSettingsSheet(context);
              } else if (value == 'categories') {
                AppCategorizationSheet.show(context);
              } else if (value == 'refresh') {
                ref.read(digitalWellbeingProvider.notifier).refresh();
                ref.read(appDailyLimitsProvider.notifier).refresh(silent: true);
                ref.invalidate(instagramReelStatsProvider);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Syncing Digital Wellbeing statistics...'),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'regain',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tune_rounded, size: 18),
                  title: Text('App Limits & Guard'),
                ),
              ),
              PopupMenuItem(
                value: 'categories',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.category_outlined, size: 18),
                  title: Text('App Categories'),
                ),
              ),
              PopupMenuItem(
                value: 'refresh',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.refresh_rounded, size: 18),
                  title: Text('Refresh Stats'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: const AreteScreenCanvas(
        seedOffset: 1,
        child: DigitalWellbeingContent(),
      ),
    );
  }
}

/// Shared tall vertical Digital Wellbeing dashboard used both in
/// [DigitalWellbeingScreen] (More -> Digital Wellbeing) and inside Tasks & Goals.
class DigitalWellbeingContent extends ConsumerStatefulWidget {
  const DigitalWellbeingContent({
    super.key,
    this.bottomPadding = 32.0,
  });

  final double bottomPadding;

  @override
  ConsumerState<DigitalWellbeingContent> createState() =>
      _DigitalWellbeingContentState();
}

class _DigitalWellbeingContentState
    extends ConsumerState<DigitalWellbeingContent> {
  AppCategory? _selectedFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statsAsync = ref.watch(digitalWellbeingProvider);
    final reelStatsAsync = ref.watch(instagramReelStatsProvider);

    return statsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 12),
              Text(
                'Could not load Wellbeing stats',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                err.toString(),
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () =>
                    ref.read(digitalWellbeingProvider.notifier).refresh(),
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      ),
      data: (stats) {
        final maxMinutes = stats.appDetails.isNotEmpty
            ? stats.appDetails.first.minutes
            : 1;
        final filteredApps = _selectedFilter == null
            ? stats.appDetails
            : stats.appDetails
                .where((a) => a.category == _selectedFilter)
                .toList();

        return RefreshIndicator(
          onRefresh: () async {
            await ref.read(digitalWellbeingProvider.notifier).refresh();
            ref.read(appDailyLimitsProvider.notifier).refresh(silent: true);
            ref.invalidate(instagramReelStatsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // 1. Unified Screen Time Hero Card (merges TOTAL + LIVE into a single clean metric)
              _buildUnifiedScreenTimeCard(context, stats),
              const SizedBox(height: 16),

              // 2. Instagram Reels & Brain State
              _buildReelCounterCard(context, reelStatsAsync),
              const SizedBox(height: 16),

              // 3. Custom App Blocking Screen (Photo / Video + Normal/Custom Toggle)
              const CustomBlockingConfigCard(),
              const SizedBox(height: 20),

              // 4. App Breakdown Header & Filter Chips
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'App Usage Breakdown',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    '${stats.appDetails.length} Apps active',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildFilterChips(context),
              const SizedBox(height: 12),

              // 5. App List
              if (filteredApps.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text(
                      'No applications in this category today',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                ...filteredApps.map(
                  (app) => _buildAppRow(context, app, maxMinutes),
                ),

              SizedBox(height: widget.bottomPadding),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUnifiedScreenTimeCard(
    BuildContext context,
    DigitalWellbeingStats stats,
  ) {
    final theme = Theme.of(context);
    final limitsState = ref.watch(appDailyLimitsProvider);
    final totalMinutes = stats.totalScreenTimeMinutes > 0
        ? stats.totalScreenTimeMinutes
        : (limitsState.effectiveTotalSeconds ~/ 60);
    final totalTimeStr = stats.totalScreenTimeMinutes > 0
        ? stats.formattedTotalTime
        : limitsState.formattedTotalTime;
    final productiveMin = stats.productiveMinutes;
    final distractionMin = stats.distractionMinutes;
    final neutralMin = (totalMinutes - productiveMin - distractionMin).clamp(
      0,
      totalMinutes,
    );
    final safeTotal = totalMinutes > 0 ? totalMinutes : 1;
    final prodRatio = (productiveMin / safeTotal).clamp(0.0, 1.0);
    final distRatio = (distractionMin / safeTotal).clamp(0.0, 1.0);
    final neutRatio = (neutralMin / safeTotal).clamp(0.0, 1.0);

    return AreteCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TODAY’S SCREEN TIME',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${stats.deviceUnlockCount > 0 ? stats.deviceUnlockCount : limitsState.deviceUnlockCount} unlocks',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                totalTimeStr,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.0,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${stats.appsUsedCount > 0 ? stats.appsUsedCount : limitsState.effectiveAppsUsedCount} apps active today',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Unified Productive / Distraction / Neutral segmented bar
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  if (prodRatio > 0)
                    Expanded(
                      flex: (prodRatio * 1000).round().clamp(1, 1000),
                      child: Container(color: const Color(0xFF2E7D5B)),
                    ),
                  if (distRatio > 0)
                    Expanded(
                      flex: (distRatio * 1000).round().clamp(1, 1000),
                      child: Container(color: const Color(0xFFC95A49)),
                    ),
                  Expanded(
                    flex: ((neutRatio > 0 ? neutRatio : (prodRatio + distRatio == 0 ? 1.0 : 0.0)) * 1000)
                        .round()
                        .clamp(1, 1000),
                    child: Container(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _categoryLegendDot(
                context,
                color: const Color(0xFF2E7D5B),
                label: 'Productive ${productiveMin}m',
              ),
              _categoryLegendDot(
                context,
                color: const Color(0xFFC95A49),
                label: 'Distraction ${distractionMin}m',
              ),
              _categoryLegendDot(
                context,
                color: theme.colorScheme.outlineVariant,
                label: 'Neutral ${neutralMin}m',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () => showReGainSettingsSheet(context),
                icon: const Icon(Icons.hourglass_bottom_rounded, size: 16),
                label: const Text(
                  'View App Limits →',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
              if (!limitsState.hasUsagePermission)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => ref
                      .read(appDailyLimitsProvider.notifier)
                      .openUsageStatsSettings(),
                  child: const Text(
                    'Grant Access',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryLegendDot(
    BuildContext context, {
    required Color color,
    required String label,
  }) {
    final theme = Theme.of(context);
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReelCounterCard(
    BuildContext context,
    AsyncValue<Map<String, Object?>> statsAsync,
  ) {
    final theme = Theme.of(context);
    return AreteCard(
      padding: const EdgeInsets.all(18),
      child: statsAsync.when(
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => Text(
          'Instagram Reel counter is unavailable',
          style: theme.textTheme.bodyMedium,
        ),
        data: (stats) {
          final available = stats['available'] != false;
          final permissionEnabled = stats['hasAccessibilityPermission'] == true;
          final monitoring = stats['isMonitoring'] == true;
          final today = (stats['todayCount'] as num?)?.toInt() ?? 0;
          final yesterday = (stats['yesterdayCount'] as num?)?.toInt() ?? 0;
          final total = (stats['totalCount'] as num?)?.toInt() ?? 0;
          final todayWatchSec =
              (stats['todayWatchSeconds'] as num?)?.toInt() ?? 0;
          final brainLevel = BrainConditionLevel.fromReelCount(today);
          final brainColor = brainLevel.accentColor();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BrainConditionVisualWidget(
                    reelCount: today,
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Instagram Reels & Brain State',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${brainLevel.label} • ${ReelAnalyticsData.formatDuration(todayWatchSec)} today',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: brainColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    monitoring
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    color: monitoring ? Colors.green : theme.colorScheme.error,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                !available
                    ? 'Reel counting is available on Android.'
                    : monitoring
                    ? 'Fast content-signature detection is active. Each unique Reel and watch duration is tracked automatically.'
                    : permissionEnabled
                    ? 'Accessibility is enabled but the service is not bound yet. Reopen Areté or toggle Focus Shield off and on in Android Settings.'
                    : 'Turn on Areté Focus Shield Accessibility to track Reels and watch time in real time.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (available && !permissionEnabled) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      await ref
                          .read(screenTimeRepositoryProvider)
                          .openReelCounterAccessibilitySettings();
                      ref.invalidate(instagramReelStatsProvider);
                    },
                    icon: const Icon(Icons.settings_accessibility_rounded),
                    label: const Text('Open Accessibility Settings'),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  _reelMetric(context, 'Today', today),
                  const SizedBox(width: 12),
                  _reelMetric(context, 'Yesterday', yesterday),
                  const SizedBox(width: 12),
                  _reelMetric(context, 'All time', total),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => context.push('/more/reels'),
                  icon: const Icon(Icons.analytics_outlined, size: 18),
                  label: const Text('Open Full Reels Analytics'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _reelMetric(BuildContext context, String label, int value) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            label: const Text('All Apps'),
            selected: _selectedFilter == null,
            onSelected: (_) => setState(() => _selectedFilter = null),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Distractions'),
            selected: _selectedFilter == AppCategory.distraction,
            onSelected: (_) =>
                setState(() => _selectedFilter = AppCategory.distraction),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Productive'),
            selected: _selectedFilter == AppCategory.productive,
            onSelected: (_) =>
                setState(() => _selectedFilter = AppCategory.productive),
          ),
          const SizedBox(width: 8),
          FilterChip(
            label: const Text('Neutral'),
            selected: _selectedFilter == AppCategory.neutral,
            onSelected: (_) =>
                setState(() => _selectedFilter = AppCategory.neutral),
          ),
        ],
      ),
    );
  }

  Widget _buildAppRow(
    BuildContext context,
    AppUsageDetail app,
    int maxMinutes,
  ) {
    final theme = Theme.of(context);
    final ratio = (app.minutes / maxMinutes).clamp(0.02, 1.0);

    Color catColor;
    switch (app.category) {
      case AppCategory.productive:
        catColor = AppColors.statusGreen;
        break;
      case AppCategory.distraction:
        catColor = AppColors.statusRed;
        break;
      case AppCategory.neutral:
        catColor = theme.colorScheme.outlineVariant;
        break;
    }

    final limitsState = ref.watch(appDailyLimitsProvider);
    final limitItem = limitsState.apps
        .where((a) => a.packageName == app.packageName)
        .firstOrNull;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        final item = limitItem ??
            AppUsageLimitItem(
              packageName: app.packageName,
              appName: app.appName,
              usedSeconds: app.minutes * 60,
              usedMinutes: app.minutes,
              limitMinutes: 0,
              isLimitReached: false,
            );
        showSetAppDailyLimitSheet(context, item);
      },
      child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.35,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
          width: 0.5,
        ),
      ),
      child: Row(
        children: [
          // App Icon or initial
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: app.iconBytes != null
                ? Image.memory(
                    app.iconBytes!,
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: 38,
                    height: 38,
                    color: theme.colorScheme.primaryContainer,
                    child: Center(
                      child: Text(
                        app.appName.isNotEmpty
                            ? app.appName[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),

          // Title & Progress Bar
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        app.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      app.formattedTime,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 5,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(catColor),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      limitItem != null && limitItem.hasLimit
                          ? '${app.launches} opens • Limit ${limitItem.formattedLimitTime}'
                          : '${app.launches} opens today • Tap to set limit',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: limitItem?.isLimitReached == true
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () {
                        // Cycle category on tap
                        final nextCat = app.category == AppCategory.distraction
                            ? AppCategory.productive
                            : (app.category == AppCategory.productive
                                  ? AppCategory.neutral
                                  : AppCategory.distraction);
                        ref
                            .read(monitoredAppsProvider.notifier)
                            .setCategory(app.packageName, nextCat);
                        ref
                            .read(digitalWellbeingProvider.notifier)
                            .refresh(silent: true);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          app.category.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: catColor,
                          ),
                        ),
                      ),
                    ),
                  ],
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
