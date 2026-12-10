import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/arete_calm_backdrop.dart';
import '../../../core/theme/arete_surface.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/arete_card.dart';
import '../../../core/widgets/arete_check_circle.dart';
import '../../../core/widgets/arete_empty_state.dart';
import '../../../core/widgets/arete_progress_bar.dart';
import '../../focus/presentation/focus_timer_controller.dart';
import '../../goals/data/goal_effort_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/domain/goal_effort_log.dart';
import '../../goals/domain/goal_model.dart';
import '../../goals/presentation/goal_effort_sheet.dart';
import '../../goals/presentation/goal_form_sheet.dart';
import '../../goals/presentation/widgets/sprint_goal_card.dart';
import '../data/task_repository.dart';
import '../domain/task_model.dart';
import 'task_form_sheet.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  int _selectedSegment = 0; // 0 = Tasks, 1 = Goals
  String? _filterGoalId;
  String _taskFilter = 'active'; // 'active', 'completed', 'yesterday', 'history', 'all'
  String _goalFilter = 'active'; // 'active', 'achieved'

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider);
    final tasksState = ref.watch(tasksProvider);
    final goalsState = ref.watch(goalsProvider);
    final hasGlobalBackdrop = AreteScreenCanvas.hasParentBackdropOf(context);

    return Scaffold(
      backgroundColor: hasGlobalBackdrop ? Colors.transparent : null,
      appBar: AppBar(
        title: const Text('TASKS & GOALS'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Options',
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 22,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (val) {
              if (val == 'toggle_smart_daily') {
                ref
                    .read(appSettingsProvider.notifier)
                    .setSmartDailyTaskManagementEnabled(
                      !settings.smartDailyTaskManagementEnabled,
                    );
              } else if (val == 'toggle_subtasks') {
                ref
                    .read(appSettingsProvider.notifier)
                    .setGoalSubtasksEnabled(!settings.goalSubtasksEnabled);
              }
            },
            itemBuilder: (ctx) => [
              CheckedPopupMenuItem<String>(
                value: 'toggle_smart_daily',
                checked: settings.smartDailyTaskManagementEnabled,
                child: const Text('Smart Daily Carry-Forward'),
              ),
              CheckedPopupMenuItem<String>(
                value: 'toggle_subtasks',
                checked: settings.goalSubtasksEnabled,
                child: const Text('Goal Subtasks Auto-Progress'),
              ),
            ],
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            style: IconButton.styleFrom(
              fixedSize: const Size(38, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 21),
            tooltip: _selectedSegment == 0 ? 'Create Task' : 'New Goal',
            onPressed: () {
              if (_selectedSegment == 0) {
                TaskFormSheet.show(context);
              } else {
                GoalFormSheet.show(context);
              }
            },
          ),
          const SizedBox(width: 12),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Container(
              height: 42,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.62,
                      )
                    : theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.45,
                      ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildSegmentButton(
                      label: 'Tasks',
                      icon: Icons.check_circle_outline,
                      index: 0,
                    ),
                  ),
                  Expanded(
                    child: _buildSegmentButton(
                      label: 'Goals',
                      icon: Icons.flag_outlined,
                      index: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          if (!hasGlobalBackdrop)
            Positioned.fill(
              child: AreteCalmBackdrop(isDark: isDark, seedOffset: 1),
            ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _selectedSegment == 0
                ? _buildTasksTab(tasksState, goalsState)
                : _buildGoalsTab(goalsState),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required IconData icon,
    required int index,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSelected = _selectedSegment == index;

    return GestureDetector(
      onTap: () => setState(() => _selectedSegment = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? theme.colorScheme.surface : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Task> _applyGoalFilter(List<Task> list) {
    if (_filterGoalId == null) return list;
    return list.where((t) => t.goalId == _filterGoalId).toList();
  }

  Widget _buildTasksTab(
    AsyncValue<List<Task>> tasksState,
    AsyncValue<List<Goal>> goalsState,
  ) {
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);
    final smartDaily = settings.smartDailyTaskManagementEnabled;
    final todayIso = AppDateUtils.todayIso;

    return tasksState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (allTasks) {
        final doneToday = _applyGoalFilter(ref.watch(completedTodayTasksProvider));
        final doneYesterday =
            _applyGoalFilter(ref.watch(completedYesterdayTasksProvider));
        final unfinishedPast =
            _applyGoalFilter(ref.watch(unfinishedPastTasksProvider));
        final carriedIdsToday = ref.watch(carriedForwardIdsTodayProvider);
        final carriedPending =
            _applyGoalFilter(ref.watch(carriedForwardPendingTasksProvider));
        final freshTodayPending =
            _applyGoalFilter(ref.watch(todayFreshPendingTasksProvider));
        final upcomingPending =
            _applyGoalFilter(ref.watch(upcomingPendingTasksProvider));
        final rawHistoryGroups = ref.watch(historicalCompletedTasksByDateProvider);
        final historyGroups = rawHistoryGroups
            .map(
              (g) => TaskCompletionHistoryGroup(
                dateIso: g.dateIso,
                headerLabel: g.headerLabel,
                tasks: _applyGoalFilter(g.tasks),
              ),
            )
            .where((g) => g.tasks.isNotEmpty)
            .toList();
        final historicalCount =
            historyGroups.fold<int>(0, (sum, g) => sum + g.tasks.length);
        final allEffortLogs =
            ref.watch(goalEffortLogsProvider).valueOrNull ??
            const <GoalEffortLog>[];

        if (!smartDaily && _taskFilter == 'history') {
          _taskFilter = 'completed';
        }

        final scopedAllTasks = _applyGoalFilter(allTasks);
        var filtered = scopedAllTasks;
        if (_taskFilter == 'active') {
          filtered = scopedAllTasks.where((t) => !t.isCompleted).toList();
        } else if (_taskFilter == 'completed') {
          // When smartDaily is ON, Completed strictly shows TODAY's completed tasks
          // so old completed tasks from weeks ago don't stay stuck in Today's Completed.
          filtered = smartDaily
              ? doneToday
              : scopedAllTasks.where((t) => t.isCompleted).toList();
        } else if (_taskFilter == 'yesterday') {
          filtered = doneYesterday;
        }

        final int progressDone = smartDaily
            ? doneToday.length
            : scopedAllTasks.where((t) => t.isCompleted).length;
        final int progressTotal = smartDaily
            ? (doneToday.length +
                carriedPending.length +
                freshTodayPending.length)
            : scopedAllTasks.length;
        final double ratio =
            progressTotal > 0 ? progressDone / progressTotal : 0.0;

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(tasksProvider);
            ref.invalidate(goalsProvider);
            ref.invalidate(goalEffortLogsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Calm Clarity Progress Strip + Done Today / Yesterday / Carried or Past Tracker
              if (allTasks.isNotEmpty) ...[
                AreteSurface.frostedGlass(
                  context: context,
                  radius: 22,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: AreteSurface.cardDecoration(
                      context,
                      radius: 22,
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
                                smartDaily
                                    ? '$progressDone of $progressTotal today’s tasks completed'
                                    : '$progressDone of $progressTotal tasks completed',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            Text(
                              Formatters.formatExactCompletionPercent(
                                progressDone,
                                progressTotal,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AreteProgressBar(progress: ratio, height: 5.5),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _TrackerMiniPill(
                                key: const ValueKey('tracker_done_today_pill'),
                                icon: Icons.check_circle_rounded,
                                label: 'Done Today',
                                count: '${doneToday.length}',
                                selected: _taskFilter == 'completed',
                                onTap: () =>
                                    setState(() => _taskFilter = 'completed'),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _TrackerMiniPill(
                                key: const ValueKey(
                                  'tracker_done_yesterday_pill',
                                ),
                                icon: Icons.history_rounded,
                                label: 'Yest. Done',
                                count: '${doneYesterday.length}',
                                selected: _taskFilter == 'yesterday',
                                onTap: () =>
                                    setState(() => _taskFilter = 'yesterday'),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: smartDaily
                                  ? _TrackerMiniPill(
                                      key: const ValueKey(
                                        'tracker_pending_past_pill',
                                      ),
                                      icon: Icons.redo_rounded,
                                      label: 'Carried',
                                      count: '${carriedPending.length}',
                                      selected: false,
                                      highlighted: carriedPending.isNotEmpty,
                                      onTap: () => setState(
                                        () => _taskFilter = 'active',
                                      ),
                                    )
                                  : _TrackerMiniPill(
                                      key: const ValueKey(
                                        'tracker_pending_past_pill',
                                      ),
                                      icon: Icons.redo_rounded,
                                      label: 'Past Pending',
                                      count: '${unfinishedPast.length}',
                                      selected: false,
                                      highlighted: unfinishedPast.isNotEmpty,
                                      onTap: () => setState(
                                        () => _taskFilter = 'yesterday',
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Classic Manual Carry-Forward Card (active when Smart Auto Carry-Forward is OFF, or if any past row wasn't carried yet)
              if (!smartDaily &&
                  unfinishedPast.isNotEmpty &&
                  (_taskFilter == 'active' || _taskFilter == 'yesterday')) ...[
                _buildUnfinishedPastCarryForwardCard(context, unfinishedPast),
                const SizedBox(height: 14),
              ],

              // Clean 4-chip Filter Bar (Today | Yesterday | Done | All — zero right-edge clipping)
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _buildFilterPill('Today', 'active'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: _buildFilterPill('Yesterday', 'yesterday'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: _buildFilterPill('Done', 'completed'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: _buildFilterPill('All', 'all'),
                  ),
                ],
              ),
              if (_filterGoalId != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: const Text('Goal Filter Active'),
                    onDeleted: () => setState(() => _filterGoalId = null),
                    deleteIconColor: theme.colorScheme.primary,
                  ),
                ),
              ],

              const SizedBox(height: 14),

              if (_taskFilter == 'history' && smartDaily)
                _buildHistoricalCompletedSection(
                  context: context,
                  historyGroups: historyGroups,
                  allEffortLogs: allEffortLogs,
                  carriedIdsToday: carriedIdsToday,
                  todayIso: todayIso,
                )
              else if (_taskFilter == 'active' && smartDaily)
                _buildSmartActiveSections(
                  context: context,
                  carriedPending: carriedPending,
                  freshTodayPending: freshTodayPending,
                  upcomingPending: upcomingPending,
                  doneTodayCount: doneToday.length,
                  allEffortLogs: allEffortLogs,
                  carriedIdsToday: carriedIdsToday,
                  todayIso: todayIso,
                )
              else if (filtered.isEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: AreteEmptyState(
                    icon: _taskFilter == 'yesterday'
                        ? Icons.history_rounded
                        : Icons.checklist_outlined,
                    title: _taskFilter == 'completed'
                        ? (smartDaily
                            ? 'Nothing Completed Today Yet'
                            : 'No Completed Tasks Yet')
                        : _taskFilter == 'yesterday'
                        ? 'Nothing Completed Yesterday'
                        : 'No Active Tasks Found',
                    description: _taskFilter == 'completed'
                        ? (smartDaily
                            ? 'Tasks completed today appear here. Earlier completed tasks are neatly archived by completion date in History.'
                            : 'Finish a task to see your achievements stacked here.')
                        : _taskFilter == 'yesterday'
                        ? 'Tasks you checked off yesterday appear here.'
                        : 'Capture your next action item to maintain consistent momentum.',
                    actionLabel: (_taskFilter == 'completed' &&
                            smartDaily &&
                            historicalCount > 0)
                        ? 'Open Task History ($historicalCount)'
                        : 'Create Task',
                    onAction: () {
                      if (_taskFilter == 'completed' &&
                          smartDaily &&
                          historicalCount > 0) {
                        setState(() => _taskFilter = 'history');
                      } else {
                        TaskFormSheet.show(context);
                      }
                    },
                  ),
                ),
              ] else ...[
                if (_taskFilter == 'yesterday')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, left: 2),
                    child: Text(
                      'Completed Yesterday (${doneYesterday.length})',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                if (_taskFilter == 'completed' && smartDaily)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, left: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Today’s Completed (${doneToday.length})',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        if (historicalCount > 0)
                          TextButton.icon(
                            key: const ValueKey('open_task_history_btn'),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(
                              Icons.calendar_month_rounded,
                              size: 14,
                            ),
                            label: Text(
                              'History ($historicalCount)',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () =>
                                setState(() => _taskFilter = 'history'),
                          ),
                      ],
                    ),
                  ),
                _buildGroupedTasksCard(
                  context: context,
                  tasks: filtered,
                  allEffortLogs: allEffortLogs,
                  carriedIdsToday: carriedIdsToday,
                  todayIso: todayIso,
                  smartDaily: smartDaily,
                ),
              ],

              SizedBox(height: 156 + MediaQuery.of(context).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSmartActiveSections({
    required BuildContext context,
    required List<Task> carriedPending,
    required List<Task> freshTodayPending,
    required List<Task> upcomingPending,
    required int doneTodayCount,
    required List<GoalEffortLog> allEffortLogs,
    required Set<String> carriedIdsToday,
    required String todayIso,
  }) {
    final theme = Theme.of(context);
    if (carriedPending.isEmpty &&
        freshTodayPending.isEmpty &&
        upcomingPending.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: AreteEmptyState(
          icon: Icons.checklist_outlined,
          title: 'No Pending Tasks for Today',
          description: doneTodayCount > 0
              ? 'All $doneTodayCount scheduled item(s) for today are cleared! Add another task or review Completed.'
              : 'Capture your next action item to maintain consistent momentum.',
          actionLabel: 'Create Task',
          onAction: () => TaskFormSheet.show(context),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (carriedPending.isNotEmpty) ...[
          Padding(
            key: const ValueKey('section_carried_forward_tasks'),
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Row(
              children: [
                Icon(
                  Icons.redo_rounded,
                  size: 15,
                  color: theme.colorScheme.tertiary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Carried Forward from Previous Days (${carriedPending.length})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildGroupedTasksCard(
            context: context,
            tasks: carriedPending,
            allEffortLogs: allEffortLogs,
            carriedIdsToday: carriedIdsToday,
            todayIso: todayIso,
            smartDaily: true,
          ),
          const SizedBox(height: 14),
        ],
        if (freshTodayPending.isNotEmpty) ...[
          Padding(
            key: const ValueKey('section_today_pending_tasks'),
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Row(
              children: [
                Icon(
                  Icons.wb_sunny_outlined,
                  size: 15,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Today’s Pending Tasks (${freshTodayPending.length})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildGroupedTasksCard(
            context: context,
            tasks: freshTodayPending,
            allEffortLogs: allEffortLogs,
            carriedIdsToday: carriedIdsToday,
            todayIso: todayIso,
            smartDaily: true,
          ),
          const SizedBox(height: 14),
        ],
        if (upcomingPending.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text(
              'Scheduled Ahead (${upcomingPending.length})',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          _buildGroupedTasksCard(
            context: context,
            tasks: upcomingPending,
            allEffortLogs: allEffortLogs,
            carriedIdsToday: carriedIdsToday,
            todayIso: todayIso,
            smartDaily: true,
          ),
        ],
      ],
    );
  }

  Widget _buildHistoricalCompletedSection({
    required BuildContext context,
    required List<TaskCompletionHistoryGroup> historyGroups,
    required List<GoalEffortLog> allEffortLogs,
    required Set<String> carriedIdsToday,
    required String todayIso,
  }) {
    final theme = Theme.of(context);
    if (historyGroups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: AreteEmptyState(
          icon: Icons.calendar_month_rounded,
          title: 'No Historical Completed Tasks',
          description:
              'Completed tasks from previous days are archived here under their actual completion date.',
          actionLabel: 'Back to Active',
          onAction: () => setState(() => _taskFilter = 'active'),
        ),
      );
    }

    return Column(
      key: const ValueKey('task_history_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2),
          child: Text(
            'Historical Completed Tasks • By Completion Date',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        ...historyGroups.map((group) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.6,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 13.5,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${group.headerLabel} (${group.tasks.length})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildGroupedTasksCard(
                  context: context,
                  tasks: group.tasks,
                  allEffortLogs: allEffortLogs,
                  carriedIdsToday: carriedIdsToday,
                  todayIso: todayIso,
                  smartDaily: true,
                  showCompletionDateBadge: true,
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildGroupedTasksCard({
    required BuildContext context,
    required List<Task> tasks,
    required List<GoalEffortLog> allEffortLogs,
    required Set<String> carriedIdsToday,
    required String todayIso,
    required bool smartDaily,
    bool showCompletionDateBadge = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor =
        isDark ? const Color(0xFF2A2E31) : const Color(0xFFEAEAE4);

    return AreteCard(
      borderRadius: 16,
      padding: EdgeInsets.zero,
      child: Column(
        children: List.generate(tasks.length, (index) {
          final task = tasks[index];
          final isLast = index == tasks.length - 1;
          return Column(
            children: [
              _buildTaskRowItem(
                context: context,
                task: task,
                allEffortLogs: allEffortLogs,
                carriedIdsToday: carriedIdsToday,
                todayIso: todayIso,
                smartDaily: smartDaily,
                showCompletionDateBadge: showCompletionDateBadge,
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

  Widget _buildTaskRowItem({
    required BuildContext context,
    required Task task,
    required List<GoalEffortLog> allEffortLogs,
    required Set<String> carriedIdsToday,
    required String todayIso,
    required bool smartDaily,
    bool showCompletionDateBadge = false,
  }) {
    final theme = Theme.of(context);
    final effortCount = allEffortLogs.where((e) => e.taskId == task.id).length;
    final wasCarriedToday =
        !task.isCompleted &&
        task.isCarriedForwardForDate(todayIso, manualIds: carriedIdsToday);
    final completedIso = task.effectiveCompletedDateIso;
    final dotColor = task.goalColor != null
        ? Color(
            int.tryParse('0xFF${task.goalColor!.replaceAll("#", "")}') ??
                theme.colorScheme.primary.toARGB32(),
          )
        : theme.colorScheme.primary;
    final friendlyDue = AppDateUtils.formatFriendlyDueDate(task.dueDate);
    final friendlyDone = AppDateUtils.formatFriendlyDueDate(completedIso);
    final showDue = friendlyDue.isNotEmpty && friendlyDue != 'Today';
    final subtitleParts = <String>[
      if (task.goalTitle != null && task.goalTitle!.isNotEmpty)
        task.goalTitle!,
      if (showCompletionDateBadge && friendlyDone.isNotEmpty)
        'Done $friendlyDone'
      else if (showDue)
        'Due $friendlyDue',
      if (effortCount > 0) '$effortCount note${effortCount == 1 ? '' : 's'}',
    ];
    final subtitleText = subtitleParts.join(' • ');
    final hasMeta = subtitleText.isNotEmpty || wasCarriedToday;

    return InkWell(
      onTap: () => TaskFormSheet.show(context, task: task),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            AreteCheckCircle(
              isChecked: task.isCompleted,
              onTap: () {
                final willComplete = !task.isCompleted;
                ref.read(tasksProvider.notifier).toggleTask(task.id);
                if (willComplete && mounted) {
                  final messenger = ScaffoldMessenger.maybeOf(context);
                  messenger?.hideCurrentSnackBar();
                  messenger?.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Completed "${task.title}" • Log today’s effort?',
                      ),
                      duration: const Duration(seconds: 4),
                      action: SnackBarAction(
                        label: 'Log Effort',
                        onPressed: () => GoalEffortSheet.show(
                          context,
                          goalId: task.goalId,
                          goalTitle: task.goalTitle,
                          taskId: task.id,
                          taskTitle: task.title,
                        ),
                      ),
                    ),
                  );
                }
              },
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: theme.textTheme.bodyMedium!.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                      color: task.isCompleted
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
                          : theme.colorScheme.onSurface,
                    ),
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (hasMeta) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (subtitleText.isNotEmpty) ...[
                          Container(
                            width: 6.5,
                            height: 6.5,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              subtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                        if (wasCarriedToday) ...[
                          if (subtitleText.isNotEmpty) const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Carried',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!task.isCompleted)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 15),
                label: const Text(
                  'Focus',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                onPressed: () {
                  ref.read(focusTimerProvider.notifier).linkTask(
                    taskId: task.id,
                    goalId: task.goalId,
                  );
                  ref.read(focusTimerProvider.notifier).start();
                  context.go('/focus');
                },
              ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                size: 18,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              padding: EdgeInsets.zero,
              onSelected: (val) {
                if (val == 'focus') {
                  ref.read(focusTimerProvider.notifier).linkTask(
                    taskId: task.id,
                    goalId: task.goalId,
                  );
                  ref.read(focusTimerProvider.notifier).start();
                  context.go('/focus');
                } else if (val == 'effort') {
                  GoalEffortSheet.show(
                    context,
                    goalId: task.goalId,
                    goalTitle: task.goalTitle,
                    taskId: task.id,
                    taskTitle: task.title,
                  );
                } else if (val == 'edit') {
                  TaskFormSheet.show(context, task: task);
                } else if (val == 'delete') {
                  ref.read(tasksProvider.notifier).deleteTask(task.id);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'focus',
                  child: Text('Focus on Task'),
                ),
                const PopupMenuItem(
                  value: 'effort',
                  child: Text('Log Effort Note'),
                ),
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Edit Task'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete Task',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterPill(String label, String value) {
    final theme = Theme.of(context);
    final isSelected = _taskFilter == value;

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _taskFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnfinishedPastCarryForwardCard(
    BuildContext context,
    List<Task> unfinishedPast,
  ) {
    final theme = Theme.of(context);
    return AreteSurface.frostedGlass(
      context: context,
      radius: 22,
      child: Container(
        key: const ValueKey('carry_forward_yesterday_card'),
        padding: const EdgeInsets.all(14),
        decoration: AreteSurface.cardDecoration(
          context,
          radius: 22,
          elevated: false,
          subtleAccentTint: true,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: AreteSurface.iconSquircle(context, radius: 10),
                  child: Icon(
                    Icons.redo_rounded,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pending from Yesterday / Earlier (${unfinishedPast.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        'Add unfinished tasks directly into Today’s plan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  key: const ValueKey('move_all_yesterday_to_today_btn'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.maybeOf(context);
                    final moved = await ref
                        .read(tasksProvider.notifier)
                        .carryForwardToToday(
                          unfinishedPast.map((t) => t.id).toList(),
                        );
                    if (mounted && moved > 0) {
                      messenger?.showSnackBar(
                        SnackBar(
                          content: Text('Moved $moved task(s) to Today ✨'),
                        ),
                      );
                    }
                  },
                  child: const Text(
                    'Move All',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...unfinishedPast.take(4).map((task) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (task.dueDate != null)
                            Text(
                              'From ${task.dueDate}',
                              style: TextStyle(
                                fontSize: 10,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      key: ValueKey('carry_forward_task_${task.id}'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => ref
                          .read(tasksProvider.notifier)
                          .carryForwardToToday([task.id]),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(
                            alpha: 0.78,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '+ Today',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalsTab(AsyncValue<List<Goal>> goalsState) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return goalsState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (goals) {
        final activeGoals = goals.where((g) => !g.isAchieved).toList();
        final achievedGoals = goals.where((g) => g.isAchieved).toList();
        final visibleGoals =
            _goalFilter == 'achieved' ? achievedGoals : activeGoals;

        Widget buildFilterPill(String id, String label, int count) {
          final selected = _goalFilter == id;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _goalFilter = id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? cs.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    '$label ($count)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? cs.primary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(goalsProvider);
          },
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            itemCount: visibleGoals.isEmpty ? 3 : visibleGoals.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.onSurface.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Row(
                      children: [
                        buildFilterPill('active', 'Active', activeGoals.length),
                        const SizedBox(width: 4),
                        buildFilterPill(
                          'achieved',
                          'Achieved',
                          achievedGoals.length,
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (visibleGoals.isEmpty) {
                if (index == 1) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: AreteEmptyState(
                      icon: _goalFilter == 'achieved'
                          ? Icons.emoji_events_outlined
                          : Icons.flag_outlined,
                      title: _goalFilter == 'achieved'
                          ? 'No Achieved Goals Yet'
                          : 'No Active Sprint Goals',
                      description: _goalFilter == 'achieved'
                          ? 'Complete all tasks in a goal or mark it achieved to celebrate your wins here.'
                          : 'Set a time-bound goal with starter tasks and track your daily execution pace.',
                      actionLabel:
                          _goalFilter == 'achieved' ? null : 'Create Sprint Goal',
                      onAction: _goalFilter == 'achieved'
                          ? null
                          : () => GoalFormSheet.show(context),
                    ),
                  );
                }
                return SizedBox(
                  height: 156 + MediaQuery.of(context).padding.bottom,
                );
              }

              if (index == visibleGoals.length + 1) {
                return SizedBox(
                  height: 156 + MediaQuery.of(context).padding.bottom,
                );
              }

              final goal = visibleGoals[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SprintGoalCard(
                  key: ValueKey('sprint_goal_${goal.id}'),
                  goal: goal,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TrackerMiniPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final bool selected;
  final bool highlighted;
  final VoidCallback onTap;

  const _TrackerMiniPill({
    super.key,
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    this.highlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeBg = highlighted
        ? theme.colorScheme.secondaryContainer.withValues(alpha: 0.72)
        : selected
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.85)
        : theme.colorScheme.surface.withValues(alpha: isDark ? 0.45 : 0.65);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: activeBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlighted
                ? theme.colorScheme.secondary.withValues(alpha: 0.45)
                : selected
                ? theme.colorScheme.primary.withValues(alpha: 0.45)
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            width: 0.85,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 13.5,
              color: highlighted
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Text(
              count,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
