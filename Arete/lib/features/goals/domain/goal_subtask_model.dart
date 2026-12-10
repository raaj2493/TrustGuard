class GoalSubtask {
  final String id;
  final String goalId;
  final String title;
  final bool isCompleted;
  final DateTime? completedAt;
  final int sortOrder;
  final String? linkedTaskId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const GoalSubtask({
    required this.id,
    required this.goalId,
    required this.title,
    this.isCompleted = false,
    this.completedAt,
    this.sortOrder = 0,
    this.linkedTaskId,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPinnedToToday =>
      linkedTaskId != null && linkedTaskId!.isNotEmpty;

  GoalSubtask copyWith({
    String? id,
    String? goalId,
    String? title,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? sortOrder,
    String? linkedTaskId,
    bool clearLinkedTaskId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GoalSubtask(
      id: id ?? this.id,
      goalId: goalId ?? this.goalId,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      sortOrder: sortOrder ?? this.sortOrder,
      linkedTaskId:
          clearLinkedTaskId ? null : (linkedTaskId ?? this.linkedTaskId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goal_id': goalId,
      'title': title,
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt?.toIso8601String(),
      'sort_order': sortOrder,
      'linked_task_id': linkedTaskId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory GoalSubtask.fromMap(Map<String, dynamic> map) {
    return GoalSubtask(
      id: map['id'] as String,
      goalId: map['goal_id'] as String,
      title: map['title'] as String,
      isCompleted: (map['is_completed'] as num? ?? 0).toInt() == 1,
      completedAt: map['completed_at'] != null
          ? DateTime.tryParse(map['completed_at'] as String)
          : null,
      sortOrder: (map['sort_order'] as num? ?? 0).toInt(),
      linkedTaskId: map['linked_task_id'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
