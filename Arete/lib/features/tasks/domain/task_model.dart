import '../../../core/utils/date_utils.dart';

class Task {
  final String id;
  final String? goalId;
  final String title;
  final String? description;
  final String? dueDate; // YYYY-MM-DD
  final String? originalDueDate; // YYYY-MM-DD (set when carried forward)
  final bool isCompleted;
  final DateTime? completedAt;
  final String? completedDate; // YYYY-MM-DD (actual completion calendar date)
  final bool isDailyTarget;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined metadata
  final String? goalTitle;
  final String? goalColor;

  const Task({
    required this.id,
    this.goalId,
    required this.title,
    this.description,
    this.dueDate,
    this.originalDueDate,
    this.isCompleted = false,
    this.completedAt,
    this.completedDate,
    this.isDailyTarget = false,
    required this.createdAt,
    required this.updatedAt,
    this.goalTitle,
    this.goalColor,
  });

  /// Canonical YYYY-MM-DD date on which this task was completed.
  String? get effectiveCompletedDateIso {
    if (!isCompleted) return null;
    final explicit = completedDate?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (completedAt != null) return AppDateUtils.toIsoDate(completedAt!);
    return AppDateUtils.toIsoDate(updatedAt);
  }

  bool isCompletedOnDate(String dateIso) =>
      isCompleted && effectiveCompletedDateIso == dateIso;

  /// Original scheduled date if this task was carried forward from an earlier day.
  String? get carriedFromDateIso {
    final orig = originalDueDate?.trim();
    if (orig != null && orig.isNotEmpty) return orig;
    return null;
  }

  bool isCarriedForwardForDate(
    String todayIso, {
    Set<String> manualIds = const <String>{},
  }) {
    if (manualIds.contains(id)) return true;
    final orig = carriedFromDateIso;
    if (orig != null && orig.compareTo(todayIso) < 0) return true;
    if (!isCompleted && dueDate != null && dueDate!.compareTo(todayIso) < 0) {
      return true;
    }
    return false;
  }

  Task copyWith({
    String? id,
    String? goalId,
    String? title,
    String? description,
    String? dueDate,
    String? originalDueDate,
    bool? isCompleted,
    DateTime? completedAt,
    String? completedDate,
    bool? isDailyTarget,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? goalTitle,
    String? goalColor,
    bool clearCompletedFields = false,
  }) {
    return Task(
      id: id ?? this.id,
      goalId: goalId ?? this.goalId,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      originalDueDate: originalDueDate ?? this.originalDueDate,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt:
          clearCompletedFields ? null : (completedAt ?? this.completedAt),
      completedDate:
          clearCompletedFields ? null : (completedDate ?? this.completedDate),
      isDailyTarget: isDailyTarget ?? this.isDailyTarget,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      goalTitle: goalTitle ?? this.goalTitle,
      goalColor: goalColor ?? this.goalColor,
    );
  }

  Map<String, dynamic> toMap() {
    final resolvedCompletedDate = isCompleted
        ? (completedDate ??
            (completedAt != null ? AppDateUtils.toIsoDate(completedAt!) : null))
        : null;
    return {
      'id': id,
      'goal_id': goalId,
      'title': title,
      'description': description,
      'due_date': dueDate,
      'original_due_date': originalDueDate,
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt?.toIso8601String(),
      'completed_date': resolvedCompletedDate,
      'is_daily_target': isDailyTarget ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    final completedAtParsed = map['completed_at'] != null
        ? DateTime.tryParse(map['completed_at'] as String)
        : null;
    final rawCompletedDate = map['completed_date'] as String?;
    return Task(
      id: map['id'] as String,
      goalId: map['goal_id'] as String?,
      title: map['title'] as String,
      description: map['description'] as String?,
      dueDate: map['due_date'] as String?,
      originalDueDate: map['original_due_date'] as String?,
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      completedAt: completedAtParsed,
      completedDate: rawCompletedDate ??
          (completedAtParsed != null
              ? AppDateUtils.toIsoDate(completedAtParsed)
              : null),
      isDailyTarget: (map['is_daily_target'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      goalTitle: map['goal_title'] as String?,
      goalColor: map['goal_color'] as String?,
    );
  }
}
