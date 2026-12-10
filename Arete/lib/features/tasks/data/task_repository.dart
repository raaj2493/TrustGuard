import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../../core/database/database_service.dart';
import '../../../core/database/tables.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/utils/date_utils.dart';
import '../../goals/data/goal_repository.dart';
import '../../notifications/data/notification_providers.dart';
import '../../reminders/data/reminder_repository.dart';
import '../domain/task_model.dart';

class TaskCompletionHistoryGroup {
  final String dateIso;
  final String headerLabel;
  final List<Task> tasks;

  const TaskCompletionHistoryGroup({
    required this.dateIso,
    required this.headerLabel,
    required this.tasks,
  });
}

class TaskRepository {
  final DatabaseService _dbService;

  TaskRepository([DatabaseService? dbService])
      : _dbService = dbService ?? DatabaseService.instance;

  Future<List<Task>> getAllTasks() async {
    final db = await _dbService.database;
    final results = await db.rawQuery('''
      SELECT 
        t.*,
        g.title AS goal_title,
        g.color AS goal_color
      FROM ${AppTables.tasks} t
      LEFT JOIN ${AppTables.goals} g ON g.id = t.goal_id
      ORDER BY t.is_completed ASC, t.created_at DESC
    ''');
    return results.map((row) => Task.fromMap(row)).toList();
  }

  Future<List<Task>> getTodayTasks() async {
    final db = await _dbService.database;
    final today = AppDateUtils.todayIso;

    final results = await db.rawQuery('''
      SELECT 
        t.*,
        g.title AS goal_title,
        g.color AS goal_color
      FROM ${AppTables.tasks} t
      LEFT JOIN ${AppTables.goals} g ON g.id = t.goal_id
      WHERE (
        t.is_completed = 0 AND (
          t.is_daily_target = 1 OR t.due_date IS NULL OR t.due_date = '' OR t.due_date <= ?
        )
      ) OR (
        t.is_completed = 1 AND COALESCE(NULLIF(t.completed_date, ''), substr(t.completed_at, 1, 10)) = ?
      )
      ORDER BY t.is_completed ASC, t.is_daily_target DESC, t.created_at DESC
    ''', [today, today]);

    return results.map((row) => Task.fromMap(row)).toList();
  }

  Future<List<Task>> getTasksByGoal(String goalId) async {
    final db = await _dbService.database;
    final results = await db.rawQuery('''
      SELECT 
        t.*,
        g.title AS goal_title,
        g.color AS goal_color
      FROM ${AppTables.tasks} t
      LEFT JOIN ${AppTables.goals} g ON g.id = t.goal_id
      WHERE t.goal_id = ?
      ORDER BY t.is_completed ASC, t.created_at ASC
    ''', [goalId]);
    return results.map((row) => Task.fromMap(row)).toList();
  }

  Future<void> createTask(Task task) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert(
        AppTables.tasks,
        task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (task.goalId != null && task.goalId!.isNotEmpty) {
        try {
          final existing = await txn.query(
            AppTables.goalSubtasks,
            where: 'linked_task_id = ?',
            whereArgs: [task.id],
            limit: 1,
          );
          if (existing.isEmpty) {
            final maxOrderRes = await txn.rawQuery(
              'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM ${AppTables.goalSubtasks} WHERE goal_id = ?',
              [task.goalId],
            );
            final nextOrder =
                (maxOrderRes.first['next_order'] as num?)?.toInt() ?? 0;
            final nowIso = DateTime.now().toIso8601String();
            await txn.insert(
              AppTables.goalSubtasks,
              {
                'id': 'sub_${task.id}',
                'goal_id': task.goalId,
                'title': task.title,
                'is_completed': task.isCompleted ? 1 : 0,
                'completed_at': task.completedAt?.toIso8601String(),
                'sort_order': nextOrder,
                'linked_task_id': task.id,
                'created_at': nowIso,
                'updated_at': nowIso,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        } catch (_) {}
      }
    });
  }

  Future<void> updateTask(Task task) async {
    final db = await _dbService.database;
    await db.update(
      AppTables.tasks,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<void> toggleTaskCompletion(
    String id, {
    DateTime? completionTimestamp,
  }) async {
    final db = await _dbService.database;
    final current = await db.query(
      AppTables.tasks,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (current.isEmpty) return;

    final row = current.first;
    final isCompleted = (row['is_completed'] as int? ?? 0) == 1;
    final newCompleted = !isCompleted;
    final now = completionTimestamp ?? DateTime.now();
    final todayIso = AppDateUtils.toIsoDate(now);

    final updates = <String, Object?>{
      'is_completed': newCompleted ? 1 : 0,
      'completed_at': newCompleted ? now.toIso8601String() : null,
      'completed_date': newCompleted ? todayIso : null,
      'updated_at': now.toIso8601String(),
    };

    if (!newCompleted) {
      final existingDue = (row['due_date'] as String?)?.trim();
      final existingOrig = (row['original_due_date'] as String?)?.trim();
      if (existingDue != null &&
          existingDue.isNotEmpty &&
          existingDue.compareTo(todayIso) < 0) {
        updates['original_due_date'] =
            (existingOrig != null && existingOrig.isNotEmpty)
                ? existingOrig
                : existingDue;
        updates['due_date'] = todayIso;
      }
    }

    await db.transaction((txn) async {
      await txn.update(
        AppTables.tasks,
        updates,
        where: 'id = ?',
        whereArgs: [id],
      );

      // Sync completion state back to any linked Goal Subtask
      try {
        await txn.update(
          AppTables.goalSubtasks,
          {
            'is_completed': newCompleted ? 1 : 0,
            'completed_at': newCompleted ? now.toIso8601String() : null,
            'updated_at': now.toIso8601String(),
          },
          where: 'linked_task_id = ?',
          whereArgs: [id],
        );
      } catch (_) {}
    });
  }

  /// Automatically rolls any uncompleted task scheduled before [targetDateIso]
  /// (or created before [targetDateIso] with no due date) forward to [targetDateIso]
  /// in-place, preserving `original_due_date` and creating zero duplicate rows.
  Future<int> autoCarryForwardPastPendingTasks({String? targetDateIso}) async {
    final db = await _dbService.database;
    final todayIso = targetDateIso ?? AppDateUtils.todayIso;
    final nowIso = DateTime.now().toIso8601String();
    return db.rawUpdate(
      '''
      UPDATE ${AppTables.tasks}
      SET original_due_date = COALESCE(
            NULLIF(original_due_date, ''),
            NULLIF(due_date, ''),
            substr(created_at, 1, 10)
          ),
          due_date = ?,
          updated_at = ?
      WHERE is_completed = 0
        AND (
          (due_date IS NOT NULL AND due_date != '' AND due_date < ?)
          OR ((due_date IS NULL OR due_date = '') AND substr(created_at, 1, 10) < ?)
        )
      ''',
      [todayIso, nowIso, todayIso, todayIso],
    );
  }

  Future<void> carryForwardTasksToToday(
    List<String> ids, {
    String? targetDateIso,
  }) async {
    if (ids.isEmpty) return;
    final db = await _dbService.database;
    final todayIso = targetDateIso ?? AppDateUtils.todayIso;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final id in ids) {
        await txn.rawUpdate(
          '''
          UPDATE ${AppTables.tasks}
          SET original_due_date = COALESCE(
                NULLIF(original_due_date, ''),
                NULLIF(due_date, ''),
                substr(created_at, 1, 10)
              ),
              due_date = ?,
              is_daily_target = 1,
              updated_at = ?
          WHERE id = ? AND is_completed = 0
          ''',
          [todayIso, nowIso, id],
        );
      }
    });
  }

  Future<void> deleteTask(String id) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.delete(
        AppTables.tasks,
        where: 'id = ?',
        whereArgs: [id],
      );
      try {
        await txn.update(
          AppTables.goalSubtasks,
          {
            'linked_task_id': null,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'linked_task_id = ?',
          whereArgs: [id],
        );
      } catch (_) {}
    });
  }

  Future<int> getCompletedCountBetween(DateTime start, DateTime end) async {
    final db = await _dbService.database;
    final startStr = start.toIso8601String();
    final endStr = end.toIso8601String();

    final result = await db.rawQuery('''
      SELECT COUNT(*) as count 
      FROM ${AppTables.tasks} 
      WHERE is_completed = 1 AND completed_at >= ? AND completed_at <= ?
    ''', [startStr, endStr]);

    return Sqflite.firstIntValue(result) ?? 0;
  }
}

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository();
});

class TasksNotifier extends StateNotifier<AsyncValue<List<Task>>> {
  final TaskRepository _repository;
  final Ref _ref;

  TasksNotifier(this._repository, this._ref)
      : super(const AsyncValue.loading()) {
    loadTasks();
  }

  Future<void> loadTasks() async {
    try {
      final smartDailyEnabled =
          _ref.read(appSettingsProvider).smartDailyTaskManagementEnabled;
      if (smartDailyEnabled) {
        await _repository.autoCarryForwardPastPendingTasks();
      }
      final tasks = await _repository.getAllTasks();
      if (mounted) state = AsyncValue.data(tasks);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  void _syncAlerts() {
    try {
      final notifService = _ref.read(notificationServiceProvider);
      final notifPrefs = _ref.read(notificationPreferencesProvider);
      state.whenData((tasks) {
        notifService.syncTasksAlerts(tasks, notifPrefs);
      });
    } catch (_) {}
  }

  Future<void> addTask(Task task) async {
    await _repository.createTask(task);
    await loadTasks();
    _ref.invalidate(goalsProvider);
    _syncAlerts();
  }

  Future<void> updateTask(Task task) async {
    await _repository.updateTask(task);
    await loadTasks();
    _ref.invalidate(goalsProvider);
    _syncAlerts();
  }

  Future<void> toggleTask(String id) async {
    await _repository.toggleTaskCompletion(id);
    await loadTasks();
    _ref.invalidate(goalsProvider);
    _syncAlerts();
  }

  Future<void> deleteTask(String id) async {
    await _repository.deleteTask(id);
    await ReminderRepository().deleteRemindersForTarget('task', id);
    await loadTasks();
    _ref.invalidate(goalsProvider);
    _syncAlerts();
  }

  Future<int> carryForwardToToday(List<String> taskIds) async {
    if (taskIds.isEmpty) return 0;
    await _repository.carryForwardTasksToToday(taskIds);
    try {
      final prefs = _ref.read(sharedPreferencesProvider);
      final key = 'tasks_carried_forward_${AppDateUtils.todayIso}';
      final existing = prefs?.getStringList(key) ?? const <String>[];
      final merged = {...existing, ...taskIds}.toList();
      await prefs?.setStringList(key, merged);
    } catch (_) {}
    await loadTasks();
    _ref.invalidate(goalsProvider);
    _syncAlerts();
    return taskIds.length;
  }
}

final carriedForwardIdsTodayProvider = Provider<Set<String>>((ref) {
  final today = AppDateUtils.todayIso;
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  Set<String> manual = const <String>{};
  try {
    final prefs = ref.watch(sharedPreferencesProvider);
    final key = 'tasks_carried_forward_$today';
    manual = (prefs?.getStringList(key) ?? const <String>[]).toSet();
  } catch (_) {}

  final autoCarried = tasks
      .where((t) => t.isCarriedForwardForDate(today, manualIds: manual))
      .map((t) => t.id);
  return {...manual, ...autoCarried};
});

final completedTodayTasksProvider = Provider<List<Task>>((ref) {
  final today = AppDateUtils.todayIso;
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  final list = tasks.where((t) => t.isCompletedOnDate(today)).toList();
  list.sort((a, b) {
    final aTime = a.completedAt ?? a.updatedAt;
    final bTime = b.completedAt ?? b.updatedAt;
    return bTime.compareTo(aTime);
  });
  return list;
});

final completedYesterdayTasksProvider = Provider<List<Task>>((ref) {
  final yesterday = AppDateUtils.toIsoDate(
    DateTime.now().subtract(const Duration(days: 1)),
  );
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  final list = tasks.where((t) => t.isCompletedOnDate(yesterday)).toList();
  list.sort((a, b) {
    final aTime = a.completedAt ?? a.updatedAt;
    final bTime = b.completedAt ?? b.updatedAt;
    return bTime.compareTo(aTime);
  });
  return list;
});

/// Pending tasks that were carried forward from an earlier date into today.
final carriedForwardPendingTasksProvider = Provider<List<Task>>((ref) {
  final today = AppDateUtils.todayIso;
  final carriedIds = ref.watch(carriedForwardIdsTodayProvider);
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  return tasks
      .where(
        (t) =>
            !t.isCompleted &&
            t.isCarriedForwardForDate(today, manualIds: carriedIds),
      )
      .toList();
});

/// Today's newly scheduled / fresh pending tasks (excluding carried-forward & future tasks).
final todayFreshPendingTasksProvider = Provider<List<Task>>((ref) {
  final today = AppDateUtils.todayIso;
  final carriedIds = ref.watch(carriedForwardIdsTodayProvider);
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  return tasks.where((t) {
    if (t.isCompleted) return false;
    if (t.isCarriedForwardForDate(today, manualIds: carriedIds)) return false;
    if (t.dueDate != null &&
        t.dueDate!.isNotEmpty &&
        t.dueDate!.compareTo(today) > 0) {
      return false;
    }
    return true;
  }).toList();
});

/// Pending tasks explicitly scheduled for a future calendar date (`dueDate > today`).
final upcomingPendingTasksProvider = Provider<List<Task>>((ref) {
  final today = AppDateUtils.todayIso;
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  final list = tasks
      .where(
        (t) =>
            !t.isCompleted &&
            t.dueDate != null &&
            t.dueDate!.isNotEmpty &&
            t.dueDate!.compareTo(today) > 0,
      )
      .toList();
  list.sort((a, b) => (a.dueDate ?? '').compareTo(b.dueDate ?? ''));
  return list;
});

String _formatHistoryDateHeader(String dateIso, String todayIso, String yesterdayIso) {
  if (dateIso == todayIso) return 'Today • $dateIso';
  if (dateIso == yesterdayIso) return 'Yesterday • $dateIso';
  final parsed = DateTime.tryParse(dateIso);
  if (parsed == null) return dateIso;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final wd = weekdays[(parsed.weekday - 1).clamp(0, 6)];
  final m = months[(parsed.month - 1).clamp(0, 11)];
  return '$wd, $m ${parsed.day}, ${parsed.year}';
}

/// Historical completed tasks (strictly prior to today), organized by actual completion date descending.
final historicalCompletedTasksByDateProvider =
    Provider<List<TaskCompletionHistoryGroup>>((ref) {
  final today = AppDateUtils.todayIso;
  final yesterday = AppDateUtils.toIsoDate(
    DateTime.now().subtract(const Duration(days: 1)),
  );
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  final grouped = <String, List<Task>>{};
  for (final task in tasks) {
    if (!task.isCompleted) continue;
    final dateIso = task.effectiveCompletedDateIso;
    if (dateIso == null || dateIso == today) continue;
    grouped.putIfAbsent(dateIso, () => <Task>[]).add(task);
  }
  final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
  return sortedDates.map((dateIso) {
    final items = grouped[dateIso]!
      ..sort((a, b) {
        final aTime = a.completedAt ?? a.updatedAt;
        final bTime = b.completedAt ?? b.updatedAt;
        return bTime.compareTo(aTime);
      });
    return TaskCompletionHistoryGroup(
      dateIso: dateIso,
      headerLabel: _formatHistoryDateHeader(dateIso, today, yesterday),
      tasks: items,
    );
  }).toList();
});

/// Total count of historical completed tasks from days before today.
final historicalCompletedCountProvider = Provider<int>((ref) {
  final groups = ref.watch(historicalCompletedTasksByDateProvider);
  return groups.fold<int>(0, (sum, g) => sum + g.tasks.length);
});

/// Unfinished tasks scheduled before today (used when classic manual carry-forward mode is active).
final unfinishedPastTasksProvider = Provider<List<Task>>((ref) {
  final today = AppDateUtils.todayIso;
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
  return tasks.where((t) {
    if (t.isCompleted) return false;
    if (t.dueDate != null && t.dueDate!.compareTo(today) < 0) return true;
    final createdIso = AppDateUtils.toIsoDate(t.createdAt);
    if (t.dueDate == null &&
        createdIso.compareTo(today) < 0 &&
        !t.isDailyTarget) {
      return true;
    }
    return false;
  }).toList();
});

final tasksProvider =
    StateNotifierProvider<TasksNotifier, AsyncValue<List<Task>>>((ref) {
  final repo = ref.watch(taskRepositoryProvider);
  final notifier = TasksNotifier(repo, ref);
  ref.listen<bool>(
    appSettingsProvider.select((s) => s.smartDailyTaskManagementEnabled),
    (prev, next) {
      if (prev != next) {
        notifier.loadTasks();
      }
    },
  );
  return notifier;
});

final todayTasksProvider = Provider<List<Task>>((ref) {
  final tasksState = ref.watch(tasksProvider);
  final smartDailyEnabled = ref.watch(
    appSettingsProvider.select((s) => s.smartDailyTaskManagementEnabled),
  );
  final carriedIds = ref.watch(carriedForwardIdsTodayProvider);
  final today = AppDateUtils.todayIso;

  return tasksState.maybeWhen(
    data: (tasks) {
      final filtered = tasks.where((t) {
        if (smartDailyEnabled) {
          if (t.isCompleted) {
            // Only tasks actually completed TODAY belong in Today's dashboard.
            return t.isCompletedOnDate(today);
          }
          // Pending tasks: daily targets, carried-forward tasks, unscheduled tasks,
          // and tasks due today or earlier. Future-dated non-daily tasks wait until their date.
          if (t.isDailyTarget) return true;
          if (t.dueDate == null || t.dueDate!.isEmpty) return true;
          return t.dueDate!.compareTo(today) <= 0;
        }

        // Classic behavior when smartDailyTaskManagementEnabled is toggled OFF
        if (t.isDailyTarget) return true;
        if (t.dueDate == today) return true;
        if (!t.isCompleted) return true;
        if (t.isCompleted && t.completedAt != null) {
          final completedIso = AppDateUtils.toIsoDate(t.completedAt!);
          if (completedIso == today) return true;
        }
        return false;
      }).toList();

      filtered.sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        if (smartDailyEnabled && !a.isCompleted && !b.isCompleted) {
          final aCarried =
              a.isCarriedForwardForDate(today, manualIds: carriedIds);
          final bCarried =
              b.isCarriedForwardForDate(today, manualIds: carriedIds);
          if (aCarried != bCarried) {
            return aCarried ? -1 : 1;
          }
        }
        if (a.isDailyTarget != b.isDailyTarget) {
          return a.isDailyTarget ? -1 : 1;
        }
        if (a.dueDate != null && b.dueDate != null) {
          final dateComp = a.dueDate!.compareTo(b.dueDate!);
          if (dateComp != 0) return dateComp;
        }
        return b.createdAt.compareTo(a.createdAt);
      });

      return filtered;
    },
    orElse: () => [],
  );
});

class TaskVelocityStats {
  final int completedToday;
  final int activeCount;
  final int totalToday;
  final double completionRate;
  final double sevenDayAvg;
  final String velocityLabel;

  const TaskVelocityStats({
    required this.completedToday,
    required this.activeCount,
    required this.totalToday,
    required this.completionRate,
    required this.sevenDayAvg,
    required this.velocityLabel,
  });
}

final taskVelocityStatsProvider = Provider<TaskVelocityStats>((ref) {
  final todayTasks = ref.watch(todayTasksProvider);
  final allTasksAsync = ref.watch(tasksProvider);

  final completedToday = todayTasks.where((t) => t.isCompleted).length;
  final totalToday = todayTasks.length;
  final activeCount = todayTasks.where((t) => !t.isCompleted).length;
  final completionRate = totalToday > 0 ? (completedToday / totalToday) : 0.0;

  double sevenDayAvg = 0.0;
  allTasksAsync.whenData((tasks) {
    final now = DateTime.now();
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final completedLast7Days = tasks.where((t) {
      if (!t.isCompleted || t.completedAt == null) return false;
      return t.completedAt!.isAfter(sevenDaysAgo);
    }).length;
    sevenDayAvg = double.parse((completedLast7Days / 7.0).toStringAsFixed(1));
  });

  String label;
  if (totalToday == 0) {
    label = 'Clean Slate';
  } else if (completedToday == totalToday && completedToday > 0) {
    label = '⚡ 100% Velocity • Target Achieved';
  } else if (completionRate >= 0.66) {
    label = '🔥 High Velocity • Finishing Strong';
  } else if (completionRate > 0) {
    label = '🌱 In Motion • Step by Step';
  } else {
    label = '⚡ Ready for Sprint • Let’s Focus';
  }

  return TaskVelocityStats(
    completedToday: completedToday,
    activeCount: activeCount,
    totalToday: totalToday,
    completionRate: completionRate,
    sevenDayAvg: sevenDayAvg,
    velocityLabel: label,
  );
});
