import '../../../core/utils/formatters.dart';
import 'goal_subtask_model.dart';

enum GoalPaceStatus { ahead, onTrack, behind, overdue, completed }

class GoalPaceInfo {
  final GoalPaceStatus status;
  final String summary;

  const GoalPaceInfo({
    required this.status,
    required this.summary,
  });
}

class Goal {
  final String id;
  final String title;
  final String? description;
  final String? color;
  final DateTime? targetDate;
  final String horizonType; // 'week', 'month', 'quarter', 'year', 'custom'
  final int? targetFocusMinutes;
  final bool isArchived;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Computed metrics from associated standalone tasks & focus sessions
  final int totalTasks;
  final int completedTasks;
  final int loggedFocusMinutes;

  // Actionable subtasks directly owned by this Goal
  final List<GoalSubtask> subtasks;
  final int totalSubtasks;
  final int completedSubtasks;

  int get totalTaskCount => totalTasks;
  int get completedTaskCount => completedTasks;

  const Goal({
    required this.id,
    required this.title,
    this.description,
    this.color,
    this.targetDate,
    this.horizonType = 'custom',
    this.targetFocusMinutes,
    this.isArchived = false,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.totalTasks = 0,
    this.completedTasks = 0,
    this.loggedFocusMinutes = 0,
    this.subtasks = const [],
    int? totalSubtasks,
    int? completedSubtasks,
  })  : totalSubtasks = totalSubtasks ?? subtasks.length,
        completedSubtasks = completedSubtasks ?? 0;

  bool get hasSubtasks => totalSubtasks > 0;

  int effectiveTotalUnits({bool subtasksEnabled = true}) {
    if (subtasksEnabled && totalSubtasks > 0) return totalSubtasks;
    return totalTasks;
  }

  int effectiveCompletedUnits({bool subtasksEnabled = true}) {
    if (subtasksEnabled && totalSubtasks > 0) return completedSubtasks;
    return completedTasks;
  }

  int effectiveRemainingUnits({bool subtasksEnabled = true}) {
    final rem = effectiveTotalUnits(subtasksEnabled: subtasksEnabled) -
        effectiveCompletedUnits(subtasksEnabled: subtasksEnabled);
    return rem < 0 ? 0 : rem;
  }

  /// Proportional completion ratio in [0.0, 1.0].
  double effectiveProgressRatio({bool subtasksEnabled = true}) {
    final total = effectiveTotalUnits(subtasksEnabled: subtasksEnabled);
    if (total <= 0) return 0.0;
    final done = effectiveCompletedUnits(subtasksEnabled: subtasksEnabled);
    return (done / total).clamp(0.0, 1.0);
  }

  String formattedProgressPercent({bool subtasksEnabled = true}) {
    return Formatters.formatExactCompletionPercent(
      effectiveCompletedUnits(subtasksEnabled: subtasksEnabled),
      effectiveTotalUnits(subtasksEnabled: subtasksEnabled),
    );
  }

  double get progressRatio => effectiveProgressRatio(subtasksEnabled: true);

  bool get isCompleted {
    final total = effectiveTotalUnits(subtasksEnabled: true);
    final done = effectiveCompletedUnits(subtasksEnabled: true);
    return total > 0 && done >= total;
  }

  bool get isAchieved => isArchived || completedAt != null || isCompleted;

  /// Calendar days remaining until [targetDate] (negative if overdue, null if no deadline).
  int? get daysRemaining {
    final target = targetDate;
    if (target == null) return null;
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final endDate = DateTime(target.year, target.month, target.day);
    return endDate.difference(todayDate).inDays;
  }

  String get formattedLoggedFocus {
    if (loggedFocusMinutes <= 0) return '';
    if (loggedFocusMinutes < 60) return '${loggedFocusMinutes}m focused';
    final h = loggedFocusMinutes ~/ 60;
    final m = loggedFocusMinutes % 60;
    return m == 0 ? '${h}h focused' : '${h}h ${m}m focused';
  }

  /// Smart pace calculation comparing % tasks completed vs % time elapsed.
  GoalPaceInfo? computePace({bool subtasksEnabled = true}) {
    final total = effectiveTotalUnits(subtasksEnabled: subtasksEnabled);
    final done = effectiveCompletedUnits(subtasksEnabled: subtasksEnabled);
    final remaining = (total - done).clamp(0, total);
    final daysLeft = daysRemaining;

    if (isAchieved) {
      return const GoalPaceInfo(
        status: GoalPaceStatus.completed,
        summary: 'Goal achieved',
      );
    }

    if (daysLeft == null) {
      if (total == 0) return null;
      return GoalPaceInfo(
        status: GoalPaceStatus.onTrack,
        summary: '$remaining ${remaining == 1 ? 'task' : 'tasks'} remaining',
      );
    }

    if (daysLeft < 0) {
      return GoalPaceInfo(
        status: GoalPaceStatus.overdue,
        summary: total > 0
            ? 'Overdue • $remaining ${remaining == 1 ? 'task' : 'tasks'} left'
            : 'Deadline passed ${daysLeft.abs()}d ago',
      );
    }

    if (total == 0) {
      return GoalPaceInfo(
        status: GoalPaceStatus.onTrack,
        summary: 'Add tasks to track sprint pace',
      );
    }

    final startDay = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final target = targetDate!;
    final endDay = DateTime(target.year, target.month, target.day);
    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);

    final totalSpanDays = endDay.difference(startDay).inDays.clamp(1, 36500);
    final elapsedDays = todayDay.difference(startDay).inDays.clamp(0, totalSpanDays);
    final timeElapsedRatio = (elapsedDays / totalSpanDays).clamp(0.0, 1.0);
    final completionRatio = (done / total).clamp(0.0, 1.0);

    // Rate needed to finish on time
    final effectiveDays = daysLeft == 0 ? 1 : daysLeft;
    String rateLabel;
    if (effectiveDays <= 10 || remaining >= effectiveDays) {
      final perDay = (remaining / effectiveDays).ceil().clamp(1, 999);
      rateLabel = '$perDay ${perDay == 1 ? 'task' : 'tasks'}/day needed';
    } else {
      final weeksLeft = effectiveDays / 7.0;
      final perWeek = (remaining / weeksLeft).ceil().clamp(1, 999);
      rateLabel = '$perWeek ${perWeek == 1 ? 'task' : 'tasks'}/wk needed';
    }

    final delta = completionRatio - timeElapsedRatio;
    if (delta >= 0.08) {
      return GoalPaceInfo(
        status: GoalPaceStatus.ahead,
        summary: 'Ahead of pace • $rateLabel',
      );
    } else if (delta <= -0.10) {
      return GoalPaceInfo(
        status: GoalPaceStatus.behind,
        summary: 'Behind pace • $rateLabel',
      );
    } else {
      return GoalPaceInfo(
        status: GoalPaceStatus.onTrack,
        summary: 'On track • $rateLabel',
      );
    }
  }

  Goal copyWith({
    String? id,
    String? title,
    String? description,
    String? color,
    DateTime? targetDate,
    bool clearTargetDate = false,
    String? horizonType,
    int? targetFocusMinutes,
    bool clearTargetFocusMinutes = false,
    bool? isArchived,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? totalTasks,
    int? completedTasks,
    int? loggedFocusMinutes,
    List<GoalSubtask>? subtasks,
    int? totalSubtasks,
    int? completedSubtasks,
  }) {
    final nextSubtasks = subtasks ?? this.subtasks;
    return Goal(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      color: color ?? this.color,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      horizonType: horizonType ?? this.horizonType,
      targetFocusMinutes: clearTargetFocusMinutes
          ? null
          : (targetFocusMinutes ?? this.targetFocusMinutes),
      isArchived: isArchived ?? this.isArchived,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      totalTasks: totalTasks ?? this.totalTasks,
      completedTasks: completedTasks ?? this.completedTasks,
      loggedFocusMinutes: loggedFocusMinutes ?? this.loggedFocusMinutes,
      subtasks: nextSubtasks,
      totalSubtasks: totalSubtasks ??
          (subtasks != null ? nextSubtasks.length : this.totalSubtasks),
      completedSubtasks: completedSubtasks ??
          (subtasks != null
              ? nextSubtasks.where((s) => s.isCompleted).length
              : this.completedSubtasks),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'color': color,
      'target_date': targetDate?.toIso8601String(),
      'horizon_type': horizonType,
      'target_focus_minutes': targetFocusMinutes,
      'is_archived': isArchived ? 1 : 0,
      'completed_at': completedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Goal.fromMap(
    Map<String, dynamic> map, {
    int totalTasks = 0,
    int completedTasks = 0,
    int loggedFocusMinutes = 0,
    List<GoalSubtask> subtasks = const [],
    int? totalSubtasks,
    int? completedSubtasks,
  }) {
    return Goal(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      color: map['color'] as String?,
      targetDate: map['target_date'] != null
          ? DateTime.tryParse(map['target_date'] as String)
          : null,
      horizonType: (map['horizon_type'] as String?) ?? 'custom',
      targetFocusMinutes: (map['target_focus_minutes'] as num?)?.toInt(),
      isArchived: (map['is_archived'] as num? ?? 0).toInt() == 1,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      totalTasks: totalTasks,
      completedTasks: completedTasks,
      loggedFocusMinutes: loggedFocusMinutes,
      subtasks: subtasks,
      totalSubtasks: totalSubtasks ?? subtasks.length,
      completedSubtasks:
          completedSubtasks ?? subtasks.where((s) => s.isCompleted).length,
    );
  }
}
