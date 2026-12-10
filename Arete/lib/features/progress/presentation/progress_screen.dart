import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/arete_card.dart';
import '../../../core/widgets/arete_progress_bar.dart';
import '../../focus/data/focus_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/domain/goal_model.dart';
import '../../goals/presentation/goal_subtasks_sheet.dart';
import '../../habits/data/habit_repository.dart';
import '../../habits/presentation/widgets/habit_heatmap.dart';
import '../../tasks/data/task_repository.dart';
import '../../today/presentation/widgets/consistency_matrix_card.dart';
import '../data/consistency_matrix_provider.dart';
import '../domain/daily_consistency_model.dart';

final _analyticsAllTimeFocusProvider = FutureProvider<int>((ref) async {
  ref.watch(todayFocusSecondsProvider);
  ref.watch(recentFocusSessionsProvider);
  return ref.watch(focusRepositoryProvider).getTotalFocusSeconds();
});

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final enhanced = settings.enhancedConsistencyAnalyticsEnabled;
    final subtasksEnabled = settings.goalSubtasksEnabled;

    final tasksState = ref.watch(tasksProvider);
    final goalsState = ref.watch(goalsProvider);
    final habitsState = ref.watch(habitsProvider);
    final heatmapDataAsync = ref.watch(heatmapDataProvider);
    final consistencyAsync = ref.watch(consistencyMatrixProvider);
    final allTimeFocusAsync = ref.watch(_analyticsAllTimeFocusProvider);

    return Scaffold(
      backgroundColor: AreteScreenCanvas.hasParentBackdropOf(context)
          ? Colors.transparent
          : null,
      appBar: AppBar(
        title: const Text('Progress & Consistency'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Enhanced',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  height: 28,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Switch.adaptive(
                      key: const ValueKey('progress_enhanced_analytics_switch'),
                      value: enhanced,
                      onChanged: (v) => ref
                          .read(appSettingsProvider.notifier)
                          .setEnhancedConsistencyAnalyticsEnabled(v),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: AreteScreenCanvas(
        seedOffset: 2,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(tasksProvider);
            ref.invalidate(goalsProvider);
            ref.invalidate(habitsProvider);
            ref.invalidate(heatmapDataProvider);
            ref.invalidate(consistencyMatrixProvider);
            ref.invalidate(todayFocusSecondsProvider);
            ref.invalidate(_analyticsAllTimeFocusProvider);
          },
          child: enhanced
              ? _buildEnhancedAnalyticsList(
                  context: context,
                  ref: ref,
                  theme: theme,
                  isDark: isDark,
                  subtasksEnabled: subtasksEnabled,
                  consistencyAsync: consistencyAsync,
                  allTimeFocusSec: allTimeFocusAsync.valueOrNull ?? 0,
                  goalsState: goalsState,
                  habitsState: habitsState,
                )
              : _buildClassicProgressList(
                  context: context,
                  theme: theme,
                  tasksState: tasksState,
                  goalsState: goalsState,
                  habitsState: habitsState,
                  heatmapDataAsync: heatmapDataAsync,
                  allTimeFocusSec: allTimeFocusAsync.valueOrNull ?? 0,
                ),
        ),
      ),
    );
  }

  Widget _buildEnhancedAnalyticsList({
    required BuildContext context,
    required WidgetRef ref,
    required ThemeData theme,
    required bool isDark,
    required bool subtasksEnabled,
    required AsyncValue<ConsistencyMatrixSummary> consistencyAsync,
    required int allTimeFocusSec,
    required AsyncValue<List<Goal>> goalsState,
    required AsyncValue<List<dynamic>> habitsState,
  }) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        consistencyAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => AreteCard(
            padding: const EdgeInsets.all(16),
            child: Text('Unable to load consistency analytics: $e'),
          ),
          data: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Workload Overview: Completed vs Remaining Work
              _buildWorkloadOverviewCard(
                context: context,
                theme: theme,
                isDark: isDark,
                summary: summary,
              ),
              const SizedBox(height: 16),

              // 2. Top Consistency & Deep Work KPIs
              Row(
                children: [
                  Expanded(
                    child: _buildKpiTile(
                      context: context,
                      label: 'Active Days (28d)',
                      value: '${summary.activeDays28}/28',
                      caption:
                          '${Formatters.formatExactCompletionPercent(summary.activeDays28, 28)} consistency',
                      accent: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildKpiTile(
                      context: context,
                      label: 'Active Streak',
                      value: '${summary.currentStreak}d',
                      caption: 'Best 28d: ${summary.bestStreak28Days}d',
                      accent: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildKpiTile(
                      context: context,
                      label: 'Deep Work',
                      value: Formatters.formatDurationHuman(allTimeFocusSec),
                      caption: '${summary.weeklyFocusHours}h past 7d',
                      accent: theme.colorScheme.tertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 3. 28-Day Multi-Source Consistency Matrix
              _buildConsistencyMatrixSection(
                context: context,
                theme: theme,
                isDark: isDark,
                summary: summary,
              ),
              const SizedBox(height: 18),

              // 4. 7-Day Daily Output Breakdown Chart
              _buildWeeklyTrendCard(
                context: context,
                theme: theme,
                isDark: isDark,
                summary: summary,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 5. Goals & Milestones Progress (Completed vs Remaining)
        Text(
          'Goal & Milestone Progress',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        goalsState.when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
          data: (goals) {
            if (goals.isEmpty) {
              return AreteCard(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No goals created yet. Add a goal and smaller subtasks in the Goals tab to track automatic milestone completion here.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              key: const ValueKey('analytics_goals_section'),
              children: goals.map((goal) {
                Color goalColor = theme.colorScheme.primary;
                if (goal.color != null) {
                  goalColor = Color(
                    int.tryParse(goal.color!.replaceFirst('#', '0xFF')) ??
                        theme.colorScheme.primary.toARGB32(),
                  );
                }
                final ratio = goal.effectiveProgressRatio(
                  subtasksEnabled: subtasksEnabled,
                );
                final pctLabel = goal.formattedProgressPercent(
                  subtasksEnabled: subtasksEnabled,
                );
                final doneU = goal.effectiveCompletedUnits(
                  subtasksEnabled: subtasksEnabled,
                );
                final remU = goal.effectiveRemainingUnits(
                  subtasksEnabled: subtasksEnabled,
                );
                final totalU = goal.effectiveTotalUnits(
                  subtasksEnabled: subtasksEnabled,
                );
                final unitWord = (subtasksEnabled && goal.hasSubtasks)
                    ? 'subtasks'
                    : 'tasks';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AreteCard(
                    padding: const EdgeInsets.all(14),
                    onTap: subtasksEnabled
                        ? () => GoalSubtasksSheet.show(context, goal: goal)
                        : null,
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
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: goalColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      goal.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              pctLabel,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: goalColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AreteProgressBar(
                          progress: ratio,
                          color: goalColor,
                          height: 6,
                        ),
                        const SizedBox(height: 7),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                '$doneU of $totalU $unitWord completed',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$remU remaining',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: remU == 0 && totalU > 0
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),

        const SizedBox(height: 16),

        // 6. Habit Streaks Overview
        habitsState.maybeWhen(
          data: (habits) {
            if (habits.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Habit Streaks',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                ...habits.map((h) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: AreteCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              h.title as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${h.currentStreak} day streak',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              Text(
                                'Best: ${h.bestStreak}d',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),

        // Philosophical Quote Card
        AreteCard(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '“We are what we repeatedly do. Excellence, then, is not an act, but a habit.”',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '— Will Durant (on Aristotle’s Areté)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildWorkloadOverviewCard({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required ConsistencyMatrixSummary summary,
  }) {
    final pct = Formatters.formatExactCompletionPercent(
      summary.totalWorkCompleted,
      summary.totalWorkScope,
    );

    return AreteCard(
      key: const ValueKey('analytics_workload_overview_card'),
      padding: const EdgeInsets.all(16),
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
                      'Workload & Completion Overview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Completed vs remaining tasks and goal subtasks',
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  pct,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AreteProgressBar(progress: summary.overallCompletionRatio, height: 8),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildSplitBox(
                  context: context,
                  isDark: isDark,
                  highlighted: true,
                  title: 'Completed Work',
                  bigNumber: '${summary.totalWorkCompleted}',
                  detail:
                      '${summary.totalTasksCompleted} tasks • ${summary.totalGoalUnitsCompleted} subtasks',
                  subDetail:
                      'Today: ${summary.todayCompletedTasks} tasks, ${summary.todayCompletedGoalSubtasks} subtasks, ${summary.todayCompletedHabits} habits',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSplitBox(
                  context: context,
                  isDark: isDark,
                  highlighted: false,
                  title: 'Remaining Work',
                  bigNumber: '${summary.totalWorkRemaining}',
                  detail:
                      '${summary.totalTasksRemaining} tasks • ${summary.totalGoalUnitsRemaining} subtasks',
                  subDetail: summary.carriedForwardRemainingTasks > 0
                      ? 'Today: ${summary.todayRemainingTasks} tasks (${summary.carriedForwardRemainingTasks} carried forward)'
                      : 'Today: ${summary.todayRemainingTasks} pending tasks, ${summary.todayRemainingHabits} habits',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSplitBox({
    required BuildContext context,
    required bool isDark,
    required bool highlighted,
    required String title,
    required String bigNumber,
    required String detail,
    required String subDetail,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlighted
            ? theme.colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.45 : 0.65,
              )
            : theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: isDark ? 0.52 : 0.72,
              ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.3)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: highlighted
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            bigNumber,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: highlighted
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subDetail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiTile({
    required BuildContext context,
    required String label,
    required String value,
    required String caption,
    required Color accent,
  }) {
    final theme = Theme.of(context);
    return AreteCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsistencyMatrixSection({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required ConsistencyMatrixSummary summary,
  }) {
    return AreteCard(
      key: const ValueKey('analytics_consistency_matrix_card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '28-Day Consistency Matrix',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                'Tap any day',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: List.generate(4, (rowIndex) {
              return Padding(
                padding: EdgeInsets.only(bottom: rowIndex < 3 ? 6 : 0),
                child: Row(
                  children: List.generate(7, (colIndex) {
                    final idx = (rowIndex * 7) + colIndex;
                    if (idx >= summary.days.length) {
                      return const Expanded(child: SizedBox(height: 28));
                    }
                    final day = summary.days[idx];
                    final cellColor = ConsistencyMatrixCard.cellColorForLevel(
                      context,
                      day.intensityLevel,
                      isDark,
                    );
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: () => ConsistencyMatrixCard.showDayDetailsSheet(
                            context,
                            day,
                          ),
                          child: Container(
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cellColor,
                              borderRadius: BorderRadius.circular(7),
                              border: day.isToday
                                  ? Border.all(
                                      color: isDark
                                          ? Colors.white
                                          : theme.colorScheme.primary,
                                      width: 1.8,
                                    )
                                  : Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : Colors.black.withValues(
                                              alpha: 0.05,
                                            ),
                                      width: 0.6,
                                    ),
                            ),
                            child: Text(
                              '${day.date.day}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: day.isToday
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                                color: day.intensityLevel >= 3
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface.withValues(
                                        alpha: day.hasActivity ? 0.85 : 0.45,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyTrendCard({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required ConsistencyMatrixSummary summary,
  }) {
    final last7 = summary.days.length >= 7
        ? summary.days.sublist(summary.days.length - 7)
        : summary.days;
    final maxScore = last7.fold<int>(
      60,
      (prev, d) => math.max(prev, d.productivityScore),
    );

    return AreteCard(
      key: const ValueKey('analytics_7day_output_card'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Past 7 Days Activity Output',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${summary.weeklyTasksCompleted} tasks • ${summary.weeklyGoalSubtasksCompleted} goal subtasks • ${summary.weeklyHabitsCompleted} habits • ${summary.weeklyFocusHours}h focused',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: last7.map((day) {
                final ratio = maxScore > 0
                    ? (day.productivityScore / maxScore).clamp(0.0, 1.0)
                    : 0.0;
                final barHeight = day.hasActivity
                    ? math.max(12.0, 68.0 * ratio)
                    : 6.0;
                final wdLabel = day.isToday
                    ? 'Today'
                    : DateFormat('E').format(day.date);

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => ConsistencyMatrixCard.showDayDetailsSheet(
                      context,
                      day,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          day.totalCompletedActions > 0
                              ? '${day.totalCompletedActions}'
                              : (day.focusMinutes > 0
                                  ? '${day.focusMinutes}m'
                                  : ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 20,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: day.hasActivity
                                ? (day.isToday
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.primary.withValues(
                                        alpha: 0.65,
                                      ))
                                : theme.colorScheme.surfaceContainerHighest
                                    .withValues(alpha: isDark ? 0.45 : 0.7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          wdLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: day.isToday
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: day.isToday
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassicProgressList({
    required BuildContext context,
    required ThemeData theme,
    required AsyncValue<List<dynamic>> tasksState,
    required AsyncValue<List<Goal>> goalsState,
    required AsyncValue<List<dynamic>> habitsState,
    required AsyncValue<Map<String, int>> heatmapDataAsync,
    required int allTimeFocusSec,
  }) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        AreteCard(
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '“We are what we repeatedly do. Excellence, then, is not an act, but a habit.”',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '— Will Durant (on Aristotle’s Areté)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        tasksState.maybeWhen(
          data: (tasks) {
            final completedTasks = tasks
                .where((t) => t.isCompleted == true)
                .length;
            final totalTasks = tasks.length;
            final taskRate =
                totalTasks > 0 ? (completedTasks / totalTasks) : 0.0;

            return Row(
              children: [
                Expanded(
                  child: AreteCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Task Completion',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Formatters.formatPercent(taskRate),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$completedTasks of $totalTasks total',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AreteCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deep Work Logged',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Formatters.formatDurationHuman(allTimeFocusSec),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'All-time focus blocks',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 20),
        Text('Habit Consistency Matrix', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 10),
        heatmapDataAsync.maybeWhen(
          data: (data) => AreteCard(
            padding: const EdgeInsets.all(16),
            child: HabitHeatmap(data: data, daysCount: 28),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 24),
        goalsState.maybeWhen(
          data: (goals) {
            if (goals.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Goal Completion', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 10),
                ...goals.map((goal) {
                  final ratio = goal.effectiveProgressRatio(
                    subtasksEnabled: false,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10.0),
                    child: AreteCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  goal.title,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                Formatters.formatPercent(ratio),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          AreteProgressBar(progress: ratio, height: 5),
                          const SizedBox(height: 6),
                          Text(
                            '${goal.completedTasks} of ${goal.totalTasks} tasks completed',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}
