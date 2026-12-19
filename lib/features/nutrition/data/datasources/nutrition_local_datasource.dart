import 'dart:convert';

import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:sqflite/sqflite.dart';

class NutritionLocalDataSource {
  const NutritionLocalDataSource(
    this._database, {
    void Function()? onMutationQueued,
  }) : _onMutationQueued = onMutationQueued;

  final AppDatabase _database;
  final void Function()? _onMutationQueued;

  Database get _db => _database.db;

  Future<List<MealLog>> getMealsForDate({
    required String userId,
    required DateTime date,
  }) async {
    final rows = await _db.query(
      'meal_logs',
      where: 'user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?',
      whereArgs: [
        userId,
        AppDateUtils.startOfDay(date).toIso8601String(),
        AppDateUtils.endOfDay(date).toIso8601String(),
      ],
      orderBy: 'logged_at DESC',
    );

    return rows
        .map(
          (r) => MealLog(
            id: r['id']! as String,
            userId: r['user_id']! as String,
            name: r['name']! as String,
            mealType: MealType.fromCode(r['meal_type']! as String),
            calories: (r['calories']! as num).toInt(),
            proteinG: (r['protein_g']! as num).toDouble(),
            carbsG: (r['carbs_g']! as num).toDouble(),
            fatG: (r['fat_g']! as num).toDouble(),
            source: r['source']! as String,
            barcode: r['barcode'] as String?,
            loggedAt: DateTime.parse(r['logged_at']! as String),
            isSynced: (r['is_synced']! as num).toInt() == 1,
          ),
        )
        .toList();
  }

  Future<List<DailyTrendPoint>> getCalorieTrend({
    required String userId,
    DateTime? anchor,
    int days = 7,
  }) async {
    final dates = AppDateUtils.lastNDays(days, anchor: anchor);
    final points = <DailyTrendPoint>[];
    for (final day in dates) {
      final res = await _db.rawQuery(
        '''
        SELECT COALESCE(SUM(calories), 0) AS total
        FROM meal_logs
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

  Future<int> getBurnedCaloriesForDate({
    required String userId,
    required DateTime date,
  }) async {
    final res = await _db.rawQuery(
      '''
      SELECT COALESCE(SUM(calories_burned), 0) AS total
      FROM workout_logs
      WHERE user_id = ? AND is_deleted = 0 AND logged_at BETWEEN ? AND ?
      ''',
      [
        userId,
        AppDateUtils.startOfDay(date).toIso8601String(),
        AppDateUtils.endOfDay(date).toIso8601String(),
      ],
    );
    return (res.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<List<NutritionFacts>> getRecentUniqueFoods(String userId) async {
    final rows = await _db.query(
      'meal_logs',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'logged_at DESC',
      limit: 40,
    );
    final seen = <String>{};
    final result = <NutritionFacts>[];
    for (final r in rows) {
      final name = (r['name']! as String).trim();
      final key = name.toLowerCase();
      if (seen.add(key)) {
        result.add(
          NutritionFacts(
            name: name,
            calories: (r['calories']! as num).toInt(),
            proteinG: (r['protein_g']! as num).toDouble(),
            carbsG: (r['carbs_g']! as num).toDouble(),
            fatG: (r['fat_g']! as num).toDouble(),
            source: r['source']! as String,
            barcode: r['barcode'] as String?,
          ),
        );
        if (result.length >= 12) break;
      }
    }
    return result;
  }

  Future<void> insertMeal(MealLog meal) async {
    final now = DateTime.now().toIso8601String();
    await _db.insert(
      'meal_logs',
      {
        'id': meal.id,
        'user_id': meal.userId,
        'name': meal.name,
        'meal_type': meal.mealType.code,
        'calories': meal.calories,
        'protein_g': meal.proteinG,
        'carbs_g': meal.carbsG,
        'fat_g': meal.fatG,
        'source': meal.source,
        'barcode': meal.barcode,
        'logged_at': meal.loggedAt.toIso8601String(),
        'is_synced': 0,
        'is_deleted': 0,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (meal.userId != kOfflineGuestUserId) {
      await _db.insert('sync_queue', {
        'table_name': 'meal_logs',
        'record_id': meal.id,
        'operation': 'upsert',
        'payload_json': jsonEncode({
          'id': meal.id,
          'user_id': meal.userId,
          'name': meal.name,
          'meal_type': meal.mealType.code,
          'calories': meal.calories,
          'protein_g': meal.proteinG,
          'carbs_g': meal.carbsG,
          'fat_g': meal.fatG,
          'source': meal.source,
          'barcode': meal.barcode,
          'logged_at': meal.loggedAt.toIso8601String(),
          'is_deleted': false,
          'updated_at': now,
        }),
        'created_at': now,
        'retry_count': 0,
      });
      _onMutationQueued?.call();
    }
  }

  Future<void> softDeleteMeal(String mealId) async {
    final now = DateTime.now().toIso8601String();
    final existing = await _db.query(
      'meal_logs',
      columns: ['user_id'],
      where: 'id = ?',
      whereArgs: [mealId],
      limit: 1,
    );
    final ownerId =
        existing.isNotEmpty ? existing.first['user_id'] as String? : null;
    await _db.update(
      'meal_logs',
      {'is_deleted': 1, 'is_synced': 0, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [mealId],
    );
    if (ownerId != kOfflineGuestUserId) {
      await _db.insert('sync_queue', {
        'table_name': 'meal_logs',
        'record_id': mealId,
        'operation': 'delete',
        'payload_json': jsonEncode({
          'id': mealId,
          if (ownerId != null) 'user_id': ownerId,
          'is_deleted': true,
          'updated_at': now,
        }),
        'created_at': now,
        'retry_count': 0,
      });
      _onMutationQueued?.call();
    }
  }
}
