import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/database_service.dart';
import '../../../core/database/tables.dart';
import '../../../core/utils/date_utils.dart';
import '../domain/goal_effort_log.dart';

class GoalEffortRepository {
  final DatabaseService _dbService;

  GoalEffortRepository([DatabaseService? dbService])
      : _dbService = dbService ?? DatabaseService.instance;

  Future<List<GoalEffortLog>> getAllLogs() async {
    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT
        e.*,
        g.title AS goal_title,
        g.color AS goal_color,
        t.title AS task_title
      FROM ${AppTables.goalEffortLogs} e
      LEFT JOIN ${AppTables.goals} g ON g.id = e.goal_id
      LEFT JOIN ${AppTables.tasks} t ON t.id = e.task_id
      ORDER BY e.date_iso DESC, e.created_at DESC
    ''');
    return rows.map((r) => GoalEffortLog.fromMap(r)).toList();
  }

  Future<void> insertLog(GoalEffortLog log) async {
    final db = await _dbService.database;
    await db.insert(
      AppTables.goalEffortLogs,
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteLog(String id) async {
    final db = await _dbService.database;
    await db.delete(
      AppTables.goalEffortLogs,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

final goalEffortRepositoryProvider = Provider<GoalEffortRepository>((ref) {
  return GoalEffortRepository();
});

class GoalEffortNotifier
    extends StateNotifier<AsyncValue<List<GoalEffortLog>>> {
  final GoalEffortRepository _repository;

  GoalEffortNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadLogs();
  }

  Future<void> loadLogs() async {
    try {
      final logs = await _repository.getAllLogs();
      if (mounted) state = AsyncValue.data(logs);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  Future<GoalEffortLog> addEffort({
    String? goalId,
    String? taskId,
    required String effortNote,
    String categoryTag = 'Studied',
    String? dateIso,
  }) async {
    final now = DateTime.now();
    final entry = GoalEffortLog(
      id: const Uuid().v4(),
      goalId: goalId,
      taskId: taskId,
      effortNote: effortNote.trim(),
      categoryTag: categoryTag,
      dateIso: dateIso ?? AppDateUtils.todayIso,
      createdAt: now,
    );
    await _repository.insertLog(entry);
    await loadLogs();
    return entry;
  }

  Future<void> deleteEffort(String id) async {
    await _repository.deleteLog(id);
    await loadLogs();
  }
}

final goalEffortLogsProvider =
    StateNotifierProvider<GoalEffortNotifier, AsyncValue<List<GoalEffortLog>>>(
  (ref) {
    final repo = ref.watch(goalEffortRepositoryProvider);
    return GoalEffortNotifier(repo);
  },
);

final goalEffortLogsForGoalProvider =
    Provider.family<List<GoalEffortLog>, String>((ref, goalId) {
  final all = ref.watch(goalEffortLogsProvider).valueOrNull ?? const [];
  return all.where((e) => e.goalId == goalId).toList();
});
