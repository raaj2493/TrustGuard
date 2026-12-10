import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/arete_card.dart';
import '../../../core/widgets/arete_header_monogram.dart';
import '../../../core/widgets/arete_progress_bar.dart';
import '../../focus/data/focus_repository.dart';
import '../../habits/data/habit_repository.dart';
import '../../habits/presentation/widgets/habit_heatmap.dart';
import '../../progress/data/consistency_matrix_provider.dart';
import '../../progress/domain/daily_consistency_model.dart';
import '../../screentime/data/screen_time_providers.dart';
import '../../screentime/domain/reel_analytics_model.dart';
import '../../stress_relief/data/stress_relief_provider.dart';
import '../../tasks/data/task_repository.dart';
import '../../settings/presentation/data_backup_sheet.dart';
import '../../settings/presentation/notification_preference_sheet.dart';
import '../../settings/presentation/theme_studio_sheet.dart';
import '../../today/presentation/widgets/consistency_matrix_card.dart';
import '../../today/presentation/widgets/interactive_tour_sheet.dart';

final _allTimeFocusSecondsProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(focusRepositoryProvider);
  return repo.getTotalFocusSeconds();
});

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final heatmapDataAsync = ref.watch(heatmapDataProvider);
    final consistencyAsync = ref.watch(consistencyMatrixProvider);
    final habitsState = ref.watch(habitsProvider);
    final tasksState = ref.watch(tasksProvider);
    final totalFocusAsync = ref.watch(_allTimeFocusSecondsProvider);
    final reelAnalytics =
        ref.watch(reelAnalyticsProvider).valueOrNull ?? const ReelAnalyticsData();
    final stressState = ref.watch(stressReliefProvider);
    final enhancedMatrix = settings.enhancedConsistencyAnalyticsEnabled;

    // Calculate Quick Stats
    final habitMaxStreak = habitsState.maybeWhen(
      data: (habits) => habits.isEmpty
          ? 0
          : habits
                .map((h) => h.currentStreak)
                .fold(0, (max, s) => s > max ? s : max),
      orElse: () => 0,
    );
    final matrixStreak = consistencyAsync.valueOrNull?.currentStreak ?? 0;
    final maxStreak = enhancedMatrix && matrixStreak > habitMaxStreak
        ? matrixStreak
        : habitMaxStreak;

    final totalFocusSec = totalFocusAsync.maybeWhen(
      data: (sec) => sec,
      orElse: () => 0,
    );
    final focusHoursStr = totalFocusSec > 0
        ? '${(totalFocusSec / 3600).toStringAsFixed(1)}h'
        : '0h';

    final summaryVal = consistencyAsync.valueOrNull;
    final taskRateStr = (enhancedMatrix && summaryVal != null)
        ? Formatters.formatExactCompletionPercent(
            summaryVal.totalWorkCompleted,
            summaryVal.totalWorkScope,
          )
        : tasksState.maybeWhen(
            data: (tasks) {
              if (tasks.isEmpty) return '0%';
              final completed = tasks.where((t) => t.isCompleted).length;
              return Formatters.formatPercent(completed / tasks.length);
            },
            orElse: () => '0%',
          );

    final hasBackdrop = AreteScreenCanvas.hasParentBackdropOf(context);
    return Scaffold(
      backgroundColor: hasBackdrop ? Colors.transparent : null,
      appBar: AppBar(
        title: const Row(
          children: [
            AreteHeaderMonogram(size: 32, radius: 9),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'HUB & OVERVIEW',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More Tools',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 22,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) {
              if (value == 'notifications') {
                NotificationPreferenceSheet.show(context);
              } else if (value == 'motivation') {
                context.push('/more/motivation');
              } else if (value == 'reels') {
                context.push('/more/reels');
              } else if (value == 'tour') {
                InteractiveTourSheet.show(context, force: true);
              } else if (value == 'settings') {
                context.push('/more/settings');
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'notifications',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.notifications_outlined, size: 18),
                  title: Text('Notifications & Alarms'),
                ),
              ),
              PopupMenuItem(
                value: 'motivation',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.auto_awesome_motion_rounded, size: 18),
                  title: Text('Daily Motivation'),
                ),
              ),
              PopupMenuItem(
                value: 'reels',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.movie_filter_outlined, size: 18),
                  title: Text('Reels Analytics'),
                ),
              ),
              PopupMenuItem(
                value: 'tour',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.explore_outlined, size: 18),
                  title: Text('Guided Feature Tour'),
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tune_rounded, size: 18),
                  title: Text('All Settings'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          if (!AreteScreenCanvas.hasParentBackdropOf(context))
            Positioned.fill(
              child: AreteCalmBackdrop(isDark: isDark, seedOffset: 4),
            ),
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // 1. Hero Consistency Matrix (28 Days + Completed vs Remaining Work)
              AreteCard(
                key: const ValueKey('more_consistency_matrix_card'),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: AreteSurface.iconSquircle(
                                  context,
                                  radius: 11,
                                ),
                                child: Icon(
                                  Icons.grid_view_rounded,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Consistency Matrix',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Tooltip(
                          message: 'Toggle Enhanced Consistency Matrix',
                          child: SizedBox(
                            height: 28,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Switch.adaptive(
                                key: const ValueKey(
                                  'more_enhanced_consistency_switch',
                                ),
                                value: enhancedMatrix,
                                onChanged: (v) => settingsNotifier
                                    .setEnhancedConsistencyAnalyticsEnabled(v),
                              ),
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => context.push('/more/progress'),
                          child: const Text('Analytics'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (enhancedMatrix)
                      consistencyAsync.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (summary) => _buildEnhancedConsistencyContent(
                          context,
                          summary,
                          isDark,
                        ),
                      )
                    else
                      heatmapDataAsync.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (data) => HabitHeatmap(data: data, daysCount: 28),
                      ),
                  ],
                ),
              ),

          const SizedBox(height: 14),

          // 2. Quick Stats Row (Crisp vector icons, zero emojis)
          Row(
            children: [
              Expanded(
                child: _buildStatBadge(
                  context,
                  icon: Icons.local_fire_department_rounded,
                  label: 'Streak',
                  value: '$maxStreak d',
                  bgColor: theme.colorScheme.secondaryContainer,
                  textColor: theme.colorScheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatBadge(
                  context,
                  icon: Icons.bolt_rounded,
                  label: 'Deep Work',
                  value: focusHoursStr,
                  bgColor: theme.colorScheme.tertiaryContainer,
                  textColor: theme.colorScheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatBadge(
                  context,
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Velocity',
                  value: taskRateStr,
                  bgColor: theme.colorScheme.primaryContainer,
                  textColor: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // 3. Structured 3-Section Grouped Cards (one unified card per section with 0.8px hairline dividers)
          // SECTION 1: MIND & ROUTINES
          _buildSectionEyebrow(context, 'MIND & ROUTINES'),
          const SizedBox(height: 8),
          _buildGroupedHubSection(
            context,
            rows: [
              _HubRowData(
                icon: Icons.repeat_rounded,
                title: 'Habits & Rituals',
                subtitle: 'Daily routines & scheduled rituals',
                badge: habitsState.maybeWhen(
                  data: (h) => '${h.length} active',
                  orElse: () => null,
                ),
                onTap: () => context.push('/more/habits'),
              ),
              _HubRowData(
                icon: Icons.self_improvement_rounded,
                title: 'Sanctuary',
                subtitle: 'Breathing, calm audio & thought vault',
                badge: stressState.todayCalmMinutes > 0
                    ? '${stressState.todayCalmMinutes}m calm'
                    : null,
                onTap: () => context.push('/more/stress-relief'),
              ),
              _HubRowData(
                icon: Icons.note_alt_outlined,
                title: 'Notes & Reflections',
                subtitle: 'Autosaved insights & quick captures',
                onTap: () => context.push('/more/notes'),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // SECTION 2: INSIGHTS & WELLBEING
          _buildSectionEyebrow(context, 'INSIGHTS & WELLBEING'),
          const SizedBox(height: 8),
          _buildGroupedHubSection(
            context,
            rows: [
              _HubRowData(
                icon: Icons.insights_rounded,
                title: 'Progress & Deep Analytics',
                subtitle: 'Task trends, focus distribution & curves',
                onTap: () => context.push('/more/progress'),
              ),
              _HubRowData(
                icon: Icons.timelapse_rounded,
                title: 'Digital Wellbeing & Reels',
                subtitle:
                    '${reelAnalytics.todayCount} Reels today • Screen time & app limits',
                badge: reelAnalytics.brainCondition.shortLabel,
                onTap: () => context.push('/more/wellbeing'),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // SECTION 3: SYSTEM & PREFERENCES
          _buildSectionEyebrow(context, 'SYSTEM & PREFERENCES'),
          const SizedBox(height: 8),
          _buildGroupedHubSection(
            context,
            rows: [
              _HubRowData(
                icon: Icons.backup_outlined,
                title: 'AI Workspace & JSON Backup',
                subtitle: 'Prompt generator, import & local backup',
                onTap: () => DataBackupSheet.show(context),
              ),
              _HubRowData(
                icon: Icons.palette_outlined,
                title: 'Appearance & Themes',
                subtitle: 'Palettes, scenic backdrops & dark mode',
                onTap: () => ThemeStudioSheet.show(context),
              ),
              _HubRowData(
                icon: Icons.tune_rounded,
                title: 'Settings & Preferences',
                subtitle: 'Daily targets, notifications & timer defaults',
                onTap: () => context.push('/more/settings'),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // 5. Philosophical Footer & Version Tag
          Center(
            child: Column(
              children: [
                Text(
                  'Areté • Keep Your Word',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'v1.2.0 • Sage & Slate',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            height: 156 + MediaQuery.of(context).padding.bottom,
          ), // Clearance for floating pill nav bar
        ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedConsistencyContent(
    BuildContext context,
    ConsistencyMatrixSummary summary,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final activePct = Formatters.formatExactCompletionPercent(
      summary.activeDays28,
      28,
    );
    final workPct = Formatters.formatExactCompletionPercent(
      summary.totalWorkCompleted,
      summary.totalWorkScope,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Consistency Activity Summary Strip
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.7,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${summary.activeDays28}/28 Active Days ($activePct)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer.withValues(
                  alpha: 0.65,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 12,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${summary.currentStreak}d Streak • Best ${summary.bestStreak28Days}d',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Interactive 4x7 28-Day Multi-Source Consistency Matrix
        Column(
          children: List.generate(4, (rowIndex) {
            return Padding(
              padding: EdgeInsets.only(bottom: rowIndex < 3 ? 5 : 0),
              child: Row(
                children: List.generate(7, (colIndex) {
                  final idx = (rowIndex * 7) + colIndex;
                  if (idx >= summary.days.length) {
                    return const Expanded(child: SizedBox(height: 22));
                  }
                  final day = summary.days[idx];
                  final cellColor = ConsistencyMatrixCard.cellColorForLevel(
                    context,
                    day.intensityLevel,
                    isDark,
                  );
                  final isToday = day.isToday;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => ConsistencyMatrixCard.showDayDetailsSheet(
                          context,
                          day,
                        ),
                        child: Container(
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cellColor,
                            borderRadius: BorderRadius.circular(6),
                            border: isToday
                                ? Border.all(
                                    color: isDark
                                        ? Colors.white
                                        : theme.colorScheme.primary,
                                    width: 1.7,
                                  )
                                : Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.black.withValues(alpha: 0.05),
                                    width: 0.6,
                                  ),
                          ),
                          child: day.totalCompletedActions > 0
                              ? Text(
                                  '${day.totalCompletedActions}',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: day.intensityLevel >= 3
                                        ? theme.colorScheme.onPrimary
                                        : theme.colorScheme.onSurface
                                              .withValues(alpha: 0.8),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Text(
          'Tracks tasks, goal subtasks, habits & focus • Tap any day for breakdown',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),

        // 3. Completed vs Remaining Workload Summary
        Container(
          key: const ValueKey('more_completed_vs_remaining_box'),
          padding: const EdgeInsets.all(12),
          decoration: AreteSurface.cardDecoration(
            context,
            radius: 16,
            elevated: false,
            subtleAccentTint: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Completed vs Remaining Work',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    workPct,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              AreteProgressBar(
                progress: summary.overallCompletionRatio,
                height: 6,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: isDark ? 0.45 : 0.65,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${summary.totalWorkCompleted} Completed',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${summary.totalTasksCompleted} tasks • ${summary.totalGoalUnitsCompleted} subtasks',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: isDark ? 0.55 : 0.72),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${summary.totalWorkRemaining} Remaining',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${summary.totalTasksRemaining} tasks • ${summary.totalGoalUnitsRemaining} subtasks',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionEyebrow(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.72),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.35,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBadge(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color bgColor,
    required Color textColor,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final useGradient = AreteSurface.isGradientEnabled(context);
    final useGlass = AreteSurface.isGlassEnabled(context);

    return AreteSurface.frostedGlass(
      context: context,
      radius: 18,
      blurSigma: 10,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: (!useGradient || !useGlass)
              ? (isDark
                  ? theme.colorScheme.surfaceContainerHigh
                  : bgColor)
              : null,
          gradient: (useGradient && useGlass)
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.62),
                          theme.colorScheme.surfaceContainer.withValues(alpha: 0.50),
                        ]
                      : [
                          bgColor,
                          Color.lerp(bgColor, Colors.white, 0.25)!,
                        ],
                )
              : null,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.55),
            width: 0.65,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: isDark ? theme.colorScheme.primary : textColor,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? theme.colorScheme.onSurfaceVariant
                          : textColor.withValues(alpha: 0.78),
                      fontSize: 11,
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
                color: isDark ? theme.colorScheme.onSurface : textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedHubSection(
    BuildContext context, {
    required List<_HubRowData> rows,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor =
        isDark ? const Color(0xFF2A2E31) : const Color(0xFFEAEAE4);

    return AreteCard(
      borderRadius: 16,
      padding: EdgeInsets.zero,
      child: Column(
        children: List.generate(rows.length, (index) {
          final row = rows[index];
          final isLast = index == rows.length - 1;
          return Column(
            children: [
              InkWell(
                onTap: row.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          row.icon,
                          color: theme.colorScheme.primary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    row.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (row.badge != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      row.badge!,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 10,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              row.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.7),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (!isLast)
                Divider(
                  height: 0.8,
                  thickness: 0.8,
                  indent: 16,
                  endIndent: 16,
                  color: dividerColor,
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _HubRowData {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _HubRowData({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });
}
