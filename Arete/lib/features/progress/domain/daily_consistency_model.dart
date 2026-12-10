import '../../../core/utils/date_utils.dart';

class DailyConsistency {
  final DateTime date;
  final String dateIso;
  final int focusMinutes;
  final int habitsCompleted;
  final int tasksCompleted;
  final int goalSubtasksCompleted;

  const DailyConsistency({
    required this.date,
    required this.dateIso,
    this.focusMinutes = 0,
    this.habitsCompleted = 0,
    this.tasksCompleted = 0,
    this.goalSubtasksCompleted = 0,
  });

  int get totalCompletedActions =>
      tasksCompleted + goalSubtasksCompleted + habitsCompleted;

  bool get hasActivity => focusMinutes > 0 || totalCompletedActions > 0;

  bool get isToday => AppDateUtils.isSameDay(date, DateTime.now());

  /// Unified productivity score combining focus minutes, tasks, goal subtasks & habits.
  int get productivityScore =>
      focusMinutes +
      (tasksCompleted * 20) +
      (goalSubtasksCompleted * 15) +
      (habitsCompleted * 15);

  /// Intensity Scale (0..4):
  /// Preserves exact focus thresholds (30m->2, 60m->3, 120m->4) while also
  /// scaling meaningfully when users complete tasks, goal milestones, and habits.
  int get intensityLevel {
    final score = productivityScore;
    if (score >= 120) return 4;
    if (score >= 60) return 3;
    if (score >= 30) return 2;
    if (hasActivity) return 1;
    return 0;
  }

  String get formattedFocusTime {
    if (focusMinutes == 0) return '0 mins';
    final hours = focusMinutes ~/ 60;
    final mins = focusMinutes % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}m';
  }

  String get dayStatusBadge {
    if (focusMinutes >= 120) return '⚡ Deep Work Master';
    final level = intensityLevel;
    if (level >= 4) return '⚡ Peak Momentum';
    if (level == 3) return '🔥 High Momentum';
    if (level == 2) return '🌱 Consistent Focus';
    if (hasActivity) return '✓ Daily Progress';
    return 'Rest & Recharge';
  }
}

class ConsistencyMatrixSummary {
  final List<DailyConsistency> days; // 28 days
  final int currentStreak;
  final int bestStreak28Days;
  final int activeDays28;
  final double weeklyFocusHours;
  final int weeklyHabitsCompleted;
  final int weeklyTasksCompleted;
  final int weeklyGoalSubtasksCompleted;

  // Today's completed vs remaining breakdown
  final int todayCompletedTasks;
  final int todayRemainingTasks;
  final int carriedForwardRemainingTasks;
  final int todayCompletedHabits;
  final int todayRemainingHabits;
  final int todayCompletedGoalSubtasks;

  // Overall tasks & goals completed vs remaining breakdown
  final int totalTasksCompleted;
  final int totalTasksRemaining;
  final int totalGoalsCount;
  final int completedGoalsCount;
  final int totalGoalUnitsCompleted;
  final int totalGoalUnitsRemaining;

  const ConsistencyMatrixSummary({
    required this.days,
    required this.currentStreak,
    required this.weeklyFocusHours,
    required this.weeklyHabitsCompleted,
    required this.weeklyTasksCompleted,
    this.bestStreak28Days = 0,
    this.activeDays28 = 0,
    this.weeklyGoalSubtasksCompleted = 0,
    this.todayCompletedTasks = 0,
    this.todayRemainingTasks = 0,
    this.carriedForwardRemainingTasks = 0,
    this.todayCompletedHabits = 0,
    this.todayRemainingHabits = 0,
    this.todayCompletedGoalSubtasks = 0,
    this.totalTasksCompleted = 0,
    this.totalTasksRemaining = 0,
    this.totalGoalsCount = 0,
    this.completedGoalsCount = 0,
    this.totalGoalUnitsCompleted = 0,
    this.totalGoalUnitsRemaining = 0,
  });

  double get consistencyRate28 =>
      days.isEmpty ? 0.0 : (activeDays28 / days.length).clamp(0.0, 1.0);

  int get totalWorkCompleted => totalTasksCompleted + totalGoalUnitsCompleted;
  int get totalWorkRemaining => totalTasksRemaining + totalGoalUnitsRemaining;
  int get totalWorkScope => totalWorkCompleted + totalWorkRemaining;

  double get overallCompletionRatio => totalWorkScope > 0
      ? (totalWorkCompleted / totalWorkScope).clamp(0.0, 1.0)
      : 0.0;

  int get todayWorkCompleted =>
      todayCompletedTasks + todayCompletedGoalSubtasks + todayCompletedHabits;

  int get todayWorkRemaining => todayRemainingTasks + todayRemainingHabits;

  int get todayWorkTotal => todayWorkCompleted + todayWorkRemaining;

  double get todayCompletionRatio => todayWorkTotal > 0
      ? (todayWorkCompleted / todayWorkTotal).clamp(0.0, 1.0)
      : 0.0;
}
