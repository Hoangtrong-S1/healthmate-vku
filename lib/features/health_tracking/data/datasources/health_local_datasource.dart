import 'dart:convert';

import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:sqflite/sqflite.dart';

class HealthLocalDataSource {
  const HealthLocalDataSource(
    this._database, {
    void Function()? onMutationQueued,
  }) : _onMutationQueued = onMutationQueued;

  final AppDatabase _database;
  final void Function()? _onMutationQueued;

  Database get _db => _database.db;

  Future<void> _enqueueSync({
    required String tableName,
    required String recordId,
    required String operation,
    required Map<String, Object?> payload,
    String? userId,
  }) async {
    final ownerId = userId ?? payload['user_id'] as String?;
    if (ownerId == kOfflineGuestUserId) {
      return;
    }
    await _db.insert('sync_queue', {
      'table_name': tableName,
      'record_id': recordId,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
      'retry_count': 0,
    });
    _onMutationQueued?.call();
  }

  Future<int> getPendingSyncCount({String? userId}) async {
    if (userId == kOfflineGuestUserId) return 0;
    final rows = await _db.query('sync_queue', columns: ['payload_json']);
    int count = 0;
    for (final row in rows) {
      try {
        final decoded =
            jsonDecode(row['payload_json']! as String) as Map<String, dynamic>;
        final ownerId =
            (decoded['user_id'] as String?) ?? (decoded['id'] as String?);
        if (ownerId == kOfflineGuestUserId) continue;
        if (userId != null && ownerId != null && ownerId != userId) continue;
      } catch (_) {}
      count++;
    }
    return count;
  }

  Future<DailyHealthSummary> getDailySummary({
    required String userId,
    required DateTime date,
  }) async {
    final start = AppDateUtils.startOfDay(date).toIso8601String();
    final end = AppDateUtils.endOfDay(date).toIso8601String();

    final waterRows = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_ml), 0) AS total
      FROM water_logs
      WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
      ''',
      [userId, start, end],
    );

    final sleepRows = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(duration_hours), 0) AS total
      FROM sleep_logs
      WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
      ''',
      [userId, start, end],
    );

    final mealRows = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(calories), 0) AS total
      FROM meal_logs
      WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
      ''',
      [userId, start, end],
    );

    final workoutRows = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(duration_seconds), 0) AS secs,
             COALESCE(SUM(calories_burned), 0) AS kcal
      FROM workout_logs
      WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
      ''',
      [userId, start, end],
    );

    final weightRows = await _db.query(
      'weight_logs',
      columns: ['weight_kg'],
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 1,
    );

    final pending = await getPendingSyncCount(userId: userId);

    return DailyHealthSummary(
      date: AppDateUtils.startOfDay(date),
      waterMl: (waterRows.first['total'] as num?)?.toInt() ?? 0,
      sleepHours: (sleepRows.first['total'] as num?)?.toDouble() ?? 0.0,
      caloriesIntake: (mealRows.first['total'] as num?)?.toInt() ?? 0,
      workoutMinutes:
          (((workoutRows.first['secs'] as num?)?.toInt() ?? 0) / 60).round(),
      caloriesBurned: (workoutRows.first['kcal'] as num?)?.toInt() ?? 0,
      latestWeightKg: weightRows.isNotEmpty
          ? (weightRows.first['weight_kg'] as num?)?.toDouble()
          : null,
      pendingSyncCount: pending,
    );
  }

  Future<List<DailyTrendPoint>> getWaterTrend({
    required String userId,
    int days = 7,
  }) async {
    final dates = AppDateUtils.lastNDays(days);
    final points = <DailyTrendPoint>[];
    for (final day in dates) {
      final res = await _db.rawQuery(
        '''
        SELECT COALESCE(SUM(amount_ml), 0) AS total
        FROM water_logs
        WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
        ''',
        [
          userId,
          AppDateUtils.startOfDay(day).toIso8601String(),
          AppDateUtils.endOfDay(day).toIso8601String(),
        ],
      );
      points.add(
        DailyTrendPoint(
          date: day,
          value: (res.first['total'] as num?)?.toDouble() ?? 0,
        ),
      );
    }
    return points;
  }

  Future<List<DailyTrendPoint>> getSleepTrend({
    required String userId,
    int days = 7,
  }) async {
    final dates = AppDateUtils.lastNDays(days);
    final points = <DailyTrendPoint>[];
    for (final day in dates) {
      final res = await _db.rawQuery(
        '''
        SELECT COALESCE(SUM(duration_hours), 0) AS total
        FROM sleep_logs
        WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
        ''',
        [
          userId,
          AppDateUtils.startOfDay(day).toIso8601String(),
          AppDateUtils.endOfDay(day).toIso8601String(),
        ],
      );
      points.add(
        DailyTrendPoint(
          date: day,
          value: (res.first['total'] as num?)?.toDouble() ?? 0,
        ),
      );
    }
    return points;
  }

  Future<List<WaterLog>> getRecentWaterLogs(String userId) async {
    final rows = await _db.query(
      'water_logs',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 20,
    );
    return rows
        .map(
          (r) => WaterLog(
            id: r['id']! as String,
            userId: r['user_id']! as String,
            amountMl: (r['amount_ml']! as num).toInt(),
            loggedAt: DateTime.parse(r['logged_at']! as String),
            isSynced: (r['is_synced']! as num).toInt() == 1,
          ),
        )
        .toList();
  }

  Future<List<SleepLog>> getRecentSleepLogs(String userId) async {
    final rows = await _db.query(
      'sleep_logs',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 14,
    );
    return rows
        .map(
          (r) => SleepLog(
            id: r['id']! as String,
            userId: r['user_id']! as String,
            durationHours: (r['duration_hours']! as num).toDouble(),
            quality: (r['quality']! as num).toInt(),
            bedtime: DateTime.parse(r['bedtime']! as String),
            wakeTime: DateTime.parse(r['wake_time']! as String),
            loggedAt: DateTime.parse(r['logged_at']! as String),
            isSynced: (r['is_synced']! as num).toInt() == 1,
          ),
        )
        .toList();
  }

  Future<List<WeightLog>> getRecentWeightLogs(String userId) async {
    final rows = await _db.query(
      'weight_logs',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 20,
    );
    return rows
        .map(
          (r) => WeightLog(
            id: r['id']! as String,
            userId: r['user_id']! as String,
            weightKg: (r['weight_kg']! as num).toDouble(),
            note: r['note'] as String?,
            loggedAt: DateTime.parse(r['logged_at']! as String),
            isSynced: (r['is_synced']! as num).toInt() == 1,
          ),
        )
        .toList();
  }

  Future<List<WorkoutLog>> getRecentWorkouts(String userId) async {
    final rows = await _db.query(
      'workout_logs',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 25,
    );
    return rows
        .map(
          (r) => WorkoutLog(
            id: r['id']! as String,
            userId: r['user_id']! as String,
            activityType: r['activity_type']! as String,
            durationSeconds: (r['duration_seconds']! as num).toInt(),
            caloriesBurned: (r['calories_burned']! as num).toInt(),
            note: r['note'] as String?,
            loggedAt: DateTime.parse(r['logged_at']! as String),
            isSynced: (r['is_synced']! as num).toInt() == 1,
          ),
        )
        .toList();
  }

  Future<void> insertWaterLog(WaterLog log) async {
    final now = DateTime.now().toIso8601String();
    final row = {
      'id': log.id,
      'user_id': log.userId,
      'amount_ml': log.amountMl,
      'logged_at': log.loggedAt.toIso8601String(),
      'is_synced': 0,
      'is_deleted': 0,
      'updated_at': now,
    };
    await _db.insert('water_logs', row, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueSync(
      tableName: 'water_logs',
      recordId: log.id,
      operation: 'upsert',
      payload: {
        'id': log.id,
        'user_id': log.userId,
        'amount_ml': log.amountMl,
        'logged_at': log.loggedAt.toIso8601String(),
        'is_deleted': false,
        'updated_at': now,
      },
    );
  }

  Future<void> insertSleepLog(SleepLog log) async {
    final now = DateTime.now().toIso8601String();
    final row = {
      'id': log.id,
      'user_id': log.userId,
      'duration_hours': log.durationHours,
      'quality': log.quality,
      'bedtime': log.bedtime.toIso8601String(),
      'wake_time': log.wakeTime.toIso8601String(),
      'logged_at': log.loggedAt.toIso8601String(),
      'is_synced': 0,
      'is_deleted': 0,
      'updated_at': now,
    };
    await _db.insert('sleep_logs', row, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueSync(
      tableName: 'sleep_logs',
      recordId: log.id,
      operation: 'upsert',
      payload: {
        'id': log.id,
        'user_id': log.userId,
        'duration_hours': log.durationHours,
        'quality': log.quality,
        'bedtime': log.bedtime.toIso8601String(),
        'wake_time': log.wakeTime.toIso8601String(),
        'logged_at': log.loggedAt.toIso8601String(),
        'is_deleted': false,
        'updated_at': now,
      },
    );
  }

  Future<void> insertWeightLog(WeightLog log) async {
    final now = DateTime.now().toIso8601String();
    final row = {
      'id': log.id,
      'user_id': log.userId,
      'weight_kg': log.weightKg,
      'note': log.note,
      'logged_at': log.loggedAt.toIso8601String(),
      'is_synced': 0,
      'is_deleted': 0,
      'updated_at': now,
    };
    await _db.insert('weight_logs', row, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueSync(
      tableName: 'weight_logs',
      recordId: log.id,
      operation: 'upsert',
      payload: {
        'id': log.id,
        'user_id': log.userId,
        'weight_kg': log.weightKg,
        'note': log.note,
        'logged_at': log.loggedAt.toIso8601String(),
        'is_deleted': false,
        'updated_at': now,
      },
    );
  }

  Future<void> insertWorkoutLog(WorkoutLog log) async {
    final now = DateTime.now().toIso8601String();
    final row = {
      'id': log.id,
      'user_id': log.userId,
      'activity_type': log.activityType,
      'duration_seconds': log.durationSeconds,
      'calories_burned': log.caloriesBurned,
      'note': log.note,
      'logged_at': log.loggedAt.toIso8601String(),
      'is_synced': 0,
      'is_deleted': 0,
      'updated_at': now,
    };
    await _db.insert('workout_logs', row, conflictAlgorithm: ConflictAlgorithm.replace);
    await _enqueueSync(
      tableName: 'workout_logs',
      recordId: log.id,
      operation: 'upsert',
      payload: {
        'id': log.id,
        'user_id': log.userId,
        'activity_type': log.activityType,
        'duration_seconds': log.durationSeconds,
        'calories_burned': log.caloriesBurned,
        'note': log.note,
        'logged_at': log.loggedAt.toIso8601String(),
        'is_deleted': false,
        'updated_at': now,
      },
    );
  }

  Future<void> softDelete({
    required String tableName,
    required String recordId,
  }) async {
    const allowed = {
      'water_logs',
      'sleep_logs',
      'weight_logs',
      'workout_logs',
      'meal_logs',
    };
    if (!allowed.contains(tableName)) {
      throw ArgumentError('Unsupported table: $tableName');
    }
    final now = DateTime.now().toIso8601String();
    final existing = await _db.query(
      tableName,
      columns: ['user_id'],
      where: 'id = ?',
      whereArgs: [recordId],
      limit: 1,
    );
    final ownerId =
        existing.isNotEmpty ? existing.first['user_id'] as String? : null;
    await _db.update(
      tableName,
      {'is_deleted': 1, 'is_synced': 0, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [recordId],
    );
    await _enqueueSync(
      tableName: tableName,
      recordId: recordId,
      operation: 'delete',
      userId: ownerId,
      payload: {
        'id': recordId,
        if (ownerId != null) 'user_id': ownerId,
        'is_deleted': true,
        'updated_at': now,
      },
    );
  }
}
