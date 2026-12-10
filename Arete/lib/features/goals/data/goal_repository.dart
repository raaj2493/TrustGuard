import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/database_service.dart';
import '../../../core/database/tables.dart';
import '../domain/goal_model.dart';
import '../domain/goal_subtask_model.dart';

class GoalRepository {
  final DatabaseService _dbService;

  GoalRepository([DatabaseService? dbService])
      : _dbService = dbService ?? DatabaseService.instance;

  Future<List<Goal>> getAllGoals() async {
    final db = await _dbService.database;

    // 1. Query goals along with standalone linked task counts
    final results = await db.rawQuery('''
      SELECT 
        g.*,
        COUNT(t.id) AS total_tasks,
        SUM(CASE WHEN t.is_completed = 1 THEN 1 ELSE 0 END) AS completed_tasks
      FROM ${AppTables.goals} g
      LEFT JOIN ${AppTables.tasks} t ON t.goal_id = g.id
      GROUP BY g.id
      ORDER BY g.created_at DESC
    ''');

    // 2. Batch-fetch all goal subtasks in one query ordered cleanly
    final Map<String, List<GoalSubtask>> subtasksByGoal = {};
    try {
      final subtaskRows = await db.query(
        AppTables.goalSubtasks,
        orderBy: 'sort_order ASC, created_at ASC',
      );
      for (final row in subtaskRows) {
        final sub = GoalSubtask.fromMap(row);
        subtasksByGoal.putIfAbsent(sub.goalId, () => []).add(sub);
      }
    } catch (_) {
      // Safe fallback if custom/legacy test DB did not run onOpen
    }

    // 3. Batch-fetch logged focus minutes per goal
    final Map<String, int> focusMinutesByGoal = {};
    try {
      final focusRows = await db.rawQuery('''
        SELECT goal_id, SUM(completed_seconds) AS total_sec
        FROM ${AppTables.focusSessions}
        WHERE goal_id IS NOT NULL
        GROUP BY goal_id
      ''');
      for (final r in focusRows) {
        final gid = r['goal_id'] as String?;
        if (gid != null) {
          final sec = (r['total_sec'] as num?)?.toInt() ?? 0;
          focusMinutesByGoal[gid] = (sec / 60).round();
        }
      }
    } catch (_) {}

    final goals = <Goal>[];
    for (final row in results) {
      final goalId = row['id'] as String;
      final total = (row['total_tasks'] as num?)?.toInt() ?? 0;
      final completed = (row['completed_tasks'] as num?)?.toInt() ?? 0;
      final subs = subtasksByGoal[goalId] ?? const <GoalSubtask>[];
      final doneSubs = subs.where((s) => s.isCompleted).length;
      final loggedMin = focusMinutesByGoal[goalId] ?? 0;

      final goal = Goal.fromMap(
        row,
        totalTasks: total,
        completedTasks: completed,
        loggedFocusMinutes: loggedMin,
        subtasks: subs,
        totalSubtasks: subs.length,
        completedSubtasks: doneSubs,
      );

      // Keep Goals decoupled from untouched legacy auto-seeded Learn roadmap stubs
      final isAutoSeededEmptyRoadmapStub = goal.id.startsWith('goal-') &&
          goal.totalTasks == 0 &&
          goal.totalSubtasks == 0 &&
          goal.targetDate == null &&
          goal.loggedFocusMinutes == 0;
      if (isAutoSeededEmptyRoadmapStub) continue;

      goals.add(goal);
    }

    // Sort active goals by nearest deadline first, then newest created
    goals.sort((a, b) {
      if (a.targetDate != null && b.targetDate != null) {
        return a.targetDate!.compareTo(b.targetDate!);
      }
      if (a.targetDate != null) return -1;
      if (b.targetDate != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    return goals;
  }

  Future<Goal?> getGoalById(String id) async {
    final db = await _dbService.database;
    final results = await db.rawQuery('''
      SELECT 
        g.*,
        COUNT(t.id) AS total_tasks,
        SUM(CASE WHEN t.is_completed = 1 THEN 1 ELSE 0 END) AS completed_tasks
      FROM ${AppTables.goals} g
      LEFT JOIN ${AppTables.tasks} t ON t.goal_id = g.id
      WHERE g.id = ?
      GROUP BY g.id
    ''', [id]);

    if (results.isEmpty) return null;
    final row = results.first;
    final total = (row['total_tasks'] as num?)?.toInt() ?? 0;
    final completed = (row['completed_tasks'] as num?)?.toInt() ?? 0;
    final subs = await getSubtasksByGoal(id);
    final doneSubs = subs.where((s) => s.isCompleted).length;

    int loggedMin = 0;
    try {
      final focusRows = await db.rawQuery(
        'SELECT SUM(completed_seconds) AS total_sec FROM ${AppTables.focusSessions} WHERE goal_id = ?',
        [id],
      );
      if (focusRows.isNotEmpty) {
        loggedMin = (((focusRows.first['total_sec'] as num?)?.toInt() ?? 0) / 60).round();
      }
    } catch (_) {}

    return Goal.fromMap(
      row,
      totalTasks: total,
      completedTasks: completed,
      loggedFocusMinutes: loggedMin,
      subtasks: subs,
      totalSubtasks: subs.length,
      completedSubtasks: doneSubs,
    );
  }

  Future<List<GoalSubtask>> getSubtasksByGoal(String goalId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      AppTables.goalSubtasks,
      where: 'goal_id = ?',
      whereArgs: [goalId],
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map((r) => GoalSubtask.fromMap(r)).toList();
  }

  Future<void> createGoal(Goal goal) async {
    final db = await _dbService.database;
    await db.insert(
      AppTables.goals,
      goal.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateGoal(Goal goal) async {
    final db = await _dbService.database;
    await db.update(
      AppTables.goals,
      goal.toMap(),
      where: 'id = ?',
      whereArgs: [goal.id],
    );
  }

  Future<void> setGoalArchived(String goalId, bool archived) async {
    final db = await _dbService.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      AppTables.goals,
      {
        'is_archived': archived ? 1 : 0,
        'completed_at': archived ? now : null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [goalId],
    );
  }

  Future<void> deleteGoal(String id) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.delete(
        AppTables.goalSubtasks,
        where: 'goal_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        AppTables.goals,
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<GoalSubtask> addSubtask(String goalId, String title) async {
    final db = await _dbService.database;
    final cleanTitle = title.trim();
    final now = DateTime.now();
    final maxOrderRes = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM ${AppTables.goalSubtasks} WHERE goal_id = ?',
      [goalId],
    );
    final nextOrder = (maxOrderRes.first['next_order'] as num?)?.toInt() ?? 0;

    final subtask = GoalSubtask(
      id: const Uuid().v4(),
      goalId: goalId,
      title: cleanTitle,
      isCompleted: false,
      sortOrder: nextOrder,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert(
      AppTables.goalSubtasks,
      subtask.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return subtask;
  }

  Future<int> addSubtasksBatch(String goalId, List<String> titles) async {
    final cleaned = titles
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return 0;

    final db = await _dbService.database;
    final maxOrderRes = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM ${AppTables.goalSubtasks} WHERE goal_id = ?',
      [goalId],
    );
    int order = (maxOrderRes.first['next_order'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();

    await db.transaction((txn) async {
      for (final title in cleaned) {
        final item = GoalSubtask(
          id: const Uuid().v4(),
          goalId: goalId,
          title: title,
          isCompleted: false,
          sortOrder: order++,
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert(
          AppTables.goalSubtasks,
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    return cleaned.length;
  }

  Future<void> toggleSubtaskCompletion(String subtaskId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      AppTables.goalSubtasks,
      where: 'id = ?',
      whereArgs: [subtaskId],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final wasDone = (rows.first['is_completed'] as num? ?? 0).toInt() == 1;
    final nextDone = !wasDone;
    final linkedTaskId = rows.first['linked_task_id'] as String?;
    final now = DateTime.now();
    final todayIso =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    await db.transaction((txn) async {
      await txn.update(
        AppTables.goalSubtasks,
        {
          'is_completed': nextDone ? 1 : 0,
          'completed_at': nextDone ? now.toIso8601String() : null,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [subtaskId],
      );

      // Keep linked Today task in sync if pinned
      if (linkedTaskId != null && linkedTaskId.isNotEmpty) {
        await txn.update(
          AppTables.tasks,
          {
            'is_completed': nextDone ? 1 : 0,
            'completed_at': nextDone ? now.toIso8601String() : null,
            'completed_date': nextDone ? todayIso : null,
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [linkedTaskId],
        );
      }
    });
  }

  /// Toggles pinning a goal subtask into Today's Tasks (creates/removes linked Task).
  /// Returns true if pinned, false if unpinned.
  Future<bool> togglePinSubtaskToToday(GoalSubtask subtask) async {
    final db = await _dbService.database;
    final now = DateTime.now();
    final todayIso =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    if (subtask.isPinnedToToday) {
      final taskId = subtask.linkedTaskId!;
      await db.transaction((txn) async {
        await txn.delete(
          AppTables.tasks,
          where: 'id = ?',
          whereArgs: [taskId],
        );
        await txn.update(
          AppTables.goalSubtasks,
          {
            'linked_task_id': null,
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [subtask.id],
        );
      });
      return false;
    } else {
      final newTaskId = const Uuid().v4();
      await db.transaction((txn) async {
        await txn.insert(
          AppTables.tasks,
          {
            'id': newTaskId,
            'goal_id': subtask.goalId,
            'title': subtask.title,
            'description': null,
            'due_date': todayIso,
            'original_due_date': todayIso,
            'is_completed': subtask.isCompleted ? 1 : 0,
            'completed_at': subtask.completedAt?.toIso8601String(),
            'completed_date': subtask.isCompleted ? todayIso : null,
            'is_daily_target': 1,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.update(
          AppTables.goalSubtasks,
          {
            'linked_task_id': newTaskId,
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [subtask.id],
        );
      });
      return true;
    }
  }

  Future<void> updateSubtaskTitle(String subtaskId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final db = await _dbService.database;
    await db.update(
      AppTables.goalSubtasks,
      {
        'title': trimmed,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [subtaskId],
    );
  }

  Future<void> deleteSubtask(String subtaskId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      AppTables.goalSubtasks,
      where: 'id = ?',
      whereArgs: [subtaskId],
      limit: 1,
    );
    final linkedTaskId = rows.isNotEmpty
        ? rows.first['linked_task_id'] as String?
        : null;
    await db.transaction((txn) async {
      await txn.delete(
        AppTables.goalSubtasks,
        where: 'id = ?',
        whereArgs: [subtaskId],
      );
      if (linkedTaskId != null && linkedTaskId.isNotEmpty) {
        await txn.delete(
          AppTables.tasks,
          where: 'id = ?',
          whereArgs: [linkedTaskId],
        );
      }
    });
  }
}

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepository();
});

class GoalsNotifier extends StateNotifier<AsyncValue<List<Goal>>> {
  final GoalRepository _repository;

  GoalsNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadGoals();
  }

  Future<void> loadGoals() async {
    try {
      final goals = await _repository.getAllGoals();
      if (mounted) state = AsyncValue.data(goals);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<void> addGoal(Goal goal, {List<String> initialSubtasks = const []}) async {
    await _repository.createGoal(goal);
    if (initialSubtasks.isNotEmpty) {
      await _repository.addSubtasksBatch(goal.id, initialSubtasks);
    }
    await loadGoals();
  }

  Future<void> updateGoal(Goal goal, {List<String> newSubtasks = const []}) async {
    await _repository.updateGoal(goal);
    if (newSubtasks.isNotEmpty) {
      await _repository.addSubtasksBatch(goal.id, newSubtasks);
    }
    await loadGoals();
  }

  Future<void> setGoalArchived(String goalId, bool archived) async {
    await _repository.setGoalArchived(goalId, archived);
    await loadGoals();
  }

  Future<void> deleteGoal(String id) async {
    await _repository.deleteGoal(id);
    await loadGoals();
  }

  Future<void> addSubtask(String goalId, String title) async {
    if (title.trim().isEmpty) return;
    await _repository.addSubtask(goalId, title);
    await loadGoals();
  }

  Future<int> addSubtasksBatch(String goalId, List<String> titles) async {
    final added = await _repository.addSubtasksBatch(goalId, titles);
    if (added > 0) {
      await loadGoals();
    }
    return added;
  }

  Future<void> toggleSubtask(String subtaskId) async {
    await _repository.toggleSubtaskCompletion(subtaskId);
    await loadGoals();
  }

  Future<bool> togglePinSubtaskToToday(GoalSubtask subtask) async {
    final pinned = await _repository.togglePinSubtaskToToday(subtask);
    await loadGoals();
    return pinned;
  }

  Future<void> renameSubtask(String subtaskId, String newTitle) async {
    await _repository.updateSubtaskTitle(subtaskId, newTitle);
    await loadGoals();
  }

  Future<void> deleteSubtask(String subtaskId) async {
    await _repository.deleteSubtask(subtaskId);
    await loadGoals();
  }
}

final goalsProvider =
    StateNotifierProvider<GoalsNotifier, AsyncValue<List<Goal>>>((ref) {
  final repo = ref.watch(goalRepositoryProvider);
  return GoalsNotifier(repo);
});
