import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_service.dart';
import '../../../core/database/tables.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/utils/date_utils.dart';
import '../../focus/data/focus_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/domain/goal_model.dart';
import '../../habits/data/habit_repository.dart';
import '../../habits/domain/habit_model.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_model.dart';
import '../domain/daily_consistency_model.dart';

final consistencyMatrixProvider =
    FutureProvider<ConsistencyMatrixSummary>((ref) async {
  final tasksAsync = ref.watch(tasksProvider);
  final goalsAsync = ref.watch(goalsProvider);
  final habitsAsync = ref.watch(habitsProvider);
  final todayHabits = ref.watch(todayHabitsProvider);
  final goalSubtasksEnabled = ref.watch(
    appSettingsProvider.select((s) => s.goalSubtasksEnabled),
  );
  final carriedIds = ref.watch(carriedForwardIdsTodayProvider);
  ref.watch(todayFocusSecondsProvider);
  ref.watch(recentFocusSessionsProvider);

  final db = await DatabaseService.instance.database;
  final now = DateTime.now();
  final todayMidnight = DateTime(now.year, now.month, now.day);
  final todayIso = AppDateUtils.toIsoDate(todayMidnight);
  final start28DaysAgo = todayMidnight.subtract(const Duration(days: 27));
  final start28Iso = AppDateUtils.toIsoDate(start28DaysAgo);

  // 1. Focus seconds grouped by date
  final focusRows = await db.rawQuery(
    '''
    SELECT 
      substr(started_at, 1, 10) AS date_str,
      SUM(completed_seconds) AS total_sec
    FROM ${AppTables.focusSessions}
    WHERE session_type = 'focus' AND substr(started_at, 1, 10) >= ?
    GROUP BY date_str
    ''',
    [start28Iso],
  );

  final Map<String, int> focusMinutesByDate = {};
  for (final row in focusRows) {
    final dateStr = row['date_str'] as String?;
    final sec = (row['total_sec'] as num?)?.toInt() ?? 0;
    if (dateStr != null) {
      focusMinutesByDate[dateStr] = sec ~/ 60;
    }
  }

  // 2. Habit completions grouped by completion_date
  final habitRows = await db.rawQuery(
    '''
    SELECT 
      completion_date,
      COUNT(*) AS total_completions
    FROM ${AppTables.habitCompletions}
    WHERE completion_date >= ?
    GROUP BY completion_date
    ''',
    [start28Iso],
  );

  final Map<String, int> habitsByDate = {};
  for (final row in habitRows) {
    final dateStr = row['completion_date'] as String?;
    final count = (row['total_completions'] as num?)?.toInt() ?? 0;
    if (dateStr != null) {
      habitsByDate[dateStr] = count;
    }
  }

  // 3. Task completions grouped by canonical completion date
  final taskRows = await db.rawQuery(
    '''
    SELECT 
      COALESCE(NULLIF(completed_date, ''), substr(completed_at, 1, 10), substr(updated_at, 1, 10)) AS date_str,
      COUNT(*) AS total_tasks
    FROM ${AppTables.tasks}
    WHERE is_completed = 1
      AND COALESCE(NULLIF(completed_date, ''), substr(completed_at, 1, 10), substr(updated_at, 1, 10)) >= ?
    GROUP BY date_str
    ''',
    [start28Iso],
  );

  final Map<String, int> tasksByDate = {};
  for (final row in taskRows) {
    final dateStr = row['date_str'] as String?;
    final count = (row['total_tasks'] as num?)?.toInt() ?? 0;
    if (dateStr != null) {
      tasksByDate[dateStr] = count;
    }
  }

  // 4. Goal subtask completions grouped by date (when goalSubtasksEnabled is active)
  final Map<String, int> subtasksByDate = {};
  if (goalSubtasksEnabled) {
    try {
      final subtaskRows = await db.rawQuery(
        '''
        SELECT 
          COALESCE(substr(completed_at, 1, 10), substr(updated_at, 1, 10)) AS date_str,
          COUNT(*) AS total_subtasks
        FROM ${AppTables.goalSubtasks}
        WHERE is_completed = 1
          AND COALESCE(substr(completed_at, 1, 10), substr(updated_at, 1, 10)) >= ?
        GROUP BY date_str
        ''',
        [start28Iso],
      );
      for (final row in subtaskRows) {
        final dateStr = row['date_str'] as String?;
        final count = (row['total_subtasks'] as num?)?.toInt() ?? 0;
        if (dateStr != null) {
          subtasksByDate[dateStr] = count;
        }
      }
    } catch (_) {}
  }

  // 5. Build 28-day matrix
  final List<DailyConsistency> daysList = [];
  int activeDays28 = 0;
  int runningStreak = 0;
  int bestStreak28 = 0;

  for (int i = 0; i < 28; i++) {
    final currentDay = start28DaysAgo.add(Duration(days: i));
    final iso = AppDateUtils.toIsoDate(currentDay);
    final dayItem = DailyConsistency(
      date: currentDay,
      dateIso: iso,
      focusMinutes: focusMinutesByDate[iso] ?? 0,
      habitsCompleted: habitsByDate[iso] ?? 0,
      tasksCompleted: tasksByDate[iso] ?? 0,
      goalSubtasksCompleted: subtasksByDate[iso] ?? 0,
    );
    daysList.add(dayItem);
    if (dayItem.hasActivity) {
      activeDays28++;
      runningStreak++;
      if (runningStreak > bestStreak28) bestStreak28 = runningStreak;
    } else {
      runningStreak = 0;
    }
  }

  // 6. Current active streak walking backwards from today
  int currentStreak = 0;
  bool isFirst = true;
  for (final day in daysList.reversed) {
    if (isFirst) {
      isFirst = false;
      if (day.hasActivity) {
        currentStreak++;
      }
      continue;
    }
    if (day.hasActivity) {
      currentStreak++;
    } else {
      break;
    }
  }

  // 7. Weekly stats (past 7 days)
  final last7Days = daysList.sublist(21);
  int weeklyFocusMinutes = 0;
  int weeklyHabits = 0;
  int weeklyTasks = 0;
  int weeklyGoalSubtasks = 0;

  for (final day in last7Days) {
    weeklyFocusMinutes += day.focusMinutes;
    weeklyHabits += day.habitsCompleted;
    weeklyTasks += day.tasksCompleted;
    weeklyGoalSubtasks += day.goalSubtasksCompleted;
  }
  final weeklyHours =
      double.parse((weeklyFocusMinutes / 60.0).toStringAsFixed(1));

  // 8. Completed vs Remaining workload metrics from live Tasks, Goals & Habits
  final allTasks =
      tasksAsync.valueOrNull ?? await TaskRepository().getAllTasks();
  final List<Goal> allGoals =
      goalsAsync.valueOrNull ?? await GoalRepository().getAllGoals();
  final List<Habit> allHabits = habitsAsync.valueOrNull ?? const <Habit>[];

  final int totalTasksCompleted = allTasks.where((t) => t.isCompleted).length;
  final int totalTasksRemaining = allTasks.where((t) => !t.isCompleted).length;
  final int todayCompletedTasks =
      allTasks.where((t) => t.isCompletedOnDate(todayIso)).length;
  final int todayRemainingTasks = allTasks.where((Task t) {
    if (t.isCompleted) return false;
    if (t.isDailyTarget) return true;
    if (t.dueDate == null || t.dueDate!.isEmpty) return true;
    return t.dueDate!.compareTo(todayIso) <= 0;
  }).length;
  final int carriedForwardRemainingTasks = allTasks
      .where(
        (t) =>
            !t.isCompleted &&
            t.isCarriedForwardForDate(todayIso, manualIds: carriedIds),
      )
      .length;

  final int todayCompletedHabits = habitsByDate[todayIso] ??
      todayHabits.where((h) => h.isCompletedToday).length;
  final habitsDueTodayCount =
      todayHabits.isNotEmpty ? todayHabits.length : allHabits.length;
  final int todayRemainingHabits =
      (habitsDueTodayCount - todayCompletedHabits).clamp(0, 9999);

  int totalGoalUnitsCompleted = 0;
  int totalGoalUnitsRemaining = 0;
  int completedGoalsCount = 0;
  for (final g in allGoals) {
    final totalU =
        g.effectiveTotalUnits(subtasksEnabled: goalSubtasksEnabled);
    final remU = g.effectiveRemainingUnits(
      subtasksEnabled: goalSubtasksEnabled,
    );
    if (totalU > 0 && remU == 0) {
      completedGoalsCount++;
    }
    if (goalSubtasksEnabled && g.hasSubtasks) {
      totalGoalUnitsCompleted += g.completedSubtasks;
      totalGoalUnitsRemaining +=
          (g.totalSubtasks - g.completedSubtasks).clamp(0, 999999);
    }
  }

  return ConsistencyMatrixSummary(
    days: daysList,
    currentStreak: currentStreak,
    bestStreak28Days: bestStreak28,
    activeDays28: activeDays28,
    weeklyFocusHours: weeklyHours,
    weeklyHabitsCompleted: weeklyHabits,
    weeklyTasksCompleted: weeklyTasks,
    weeklyGoalSubtasksCompleted: weeklyGoalSubtasks,
    todayCompletedTasks: todayCompletedTasks,
    todayRemainingTasks: todayRemainingTasks,
    carriedForwardRemainingTasks: carriedForwardRemainingTasks,
    todayCompletedHabits: todayCompletedHabits,
    todayRemainingHabits: todayRemainingHabits,
    todayCompletedGoalSubtasks: subtasksByDate[todayIso] ?? 0,
    totalTasksCompleted: totalTasksCompleted,
    totalTasksRemaining: totalTasksRemaining,
    totalGoalsCount: allGoals.length,
    completedGoalsCount: completedGoalsCount,
    totalGoalUnitsCompleted: totalGoalUnitsCompleted,
    totalGoalUnitsRemaining: totalGoalUnitsRemaining,
  );
});
