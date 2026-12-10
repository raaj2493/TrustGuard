import '../../../core/utils/date_utils.dart';

/// Daily effort, study reflection, or improvement note linked optionally to a Goal and/or Task.
class GoalEffortLog {
  final String id;
  final String? goalId;
  final String? taskId;
  final String effortNote;
  final String categoryTag; // 'Studied', 'Practiced', 'Improved', 'Deep Work', 'Milestone'
  final String dateIso; // YYYY-MM-DD
  final DateTime createdAt;

  // Joined context fields
  final String? goalTitle;
  final String? goalColor;
  final String? taskTitle;

  const GoalEffortLog({
    required this.id,
    this.goalId,
    this.taskId,
    required this.effortNote,
    this.categoryTag = 'Studied',
    required this.dateIso,
    required this.createdAt,
    this.goalTitle,
    this.goalColor,
    this.taskTitle,
  });

  bool get isToday => dateIso == AppDateUtils.todayIso;

  bool get isYesterday {
    final yesterdayIso = AppDateUtils.toIsoDate(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    return dateIso == yesterdayIso;
  }

  String get relativeDateLabel {
    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';
    return dateIso;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goal_id': goalId,
      'task_id': taskId,
      'effort_note': effortNote,
      'category_tag': categoryTag,
      'date_iso': dateIso,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory GoalEffortLog.fromMap(Map<String, dynamic> map) {
    return GoalEffortLog(
      id: map['id'] as String,
      goalId: map['goal_id'] as String?,
      taskId: map['task_id'] as String?,
      effortNote: map['effort_note'] as String,
      categoryTag: map['category_tag'] as String? ?? 'Studied',
      dateIso: map['date_iso'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      goalTitle: map['goal_title'] as String?,
      goalColor: map['goal_color'] as String?,
      taskTitle: map['task_title'] as String?,
    );
  }
}
