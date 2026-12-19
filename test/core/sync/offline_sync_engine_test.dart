import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeConnectivity implements ConnectivityService {
  _FakeConnectivity({required this.online});

  bool online;
  final _controller = StreamController<bool>.broadcast();

  void setOnline(bool value) {
    online = value;
    _controller.add(value);
  }

  @override
  Future<bool> get isOnline async => online;

  @override
  Stream<bool> get onStatusChanged => _controller.stream;
}

class _FakeSyncTransport implements SyncTransport {
  _FakeSyncTransport({this.activeUserId = 'u-1'});

  final List<String> replayedIds = [];
  final Map<String, List<Map<String, dynamic>>> remoteTables = {};
  String? activeUserId;
  bool shouldFail = false;

  @override
  bool get isReady => activeUserId != null;

  @override
  String? get currentUserId => activeUserId;

  @override
  Future<void> upsertRow(String tableName, Map<String, dynamic> payload) async {
    if (shouldFail) throw Exception('Simulated 503');
    replayedIds.add('$tableName:${payload['id']}');
  }

  @override
  Future<void> softDeleteRow(
    String tableName,
    String recordId,
    Map<String, dynamic> payload,
  ) async {
    if (shouldFail) throw Exception('Simulated 503');
    replayedIds.add('delete:$tableName:$recordId');
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTableRows(
    String tableName,
    String userId,
  ) async {
    if (shouldFail) throw Exception('Simulated 503');
    final rows = remoteTables[tableName] ?? const [];
    return rows.where((r) => r['user_id'] == userId).toList();
  }
}

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late HealthLocalDataSource local;
  late NutritionLocalDataSource nutritionLocal;
  late _FakeConnectivity connectivity;
  late _FakeSyncTransport transport;
  late OfflineSyncEngine engine;

  setUp(() async {
    db = await AppDatabase.inMemory(factory: databaseFactoryFfi);
    local = HealthLocalDataSource(db);
    nutritionLocal = NutritionLocalDataSource(db);
    connectivity = _FakeConnectivity(online: false);
    transport = _FakeSyncTransport(activeUserId: 'u-1');
    engine = OfflineSyncEngine(
      database: db,
      connectivity: connectivity,
      transport: transport,
    );
  });

  tearDown(() async {
    await engine.dispose();
    await db.close();
  });

  test('Offline writes stay queued while offline, then replay FIFO when online',
      () async {
    await local.insertWaterLog(
      WaterLog(
        id: 'w-1',
        userId: 'u-1',
        amountMl: 250,
        loggedAt: DateTime(2026, 12, 15, 8, 0),
      ),
    );
    await local.insertWaterLog(
      WaterLog(
        id: 'w-2',
        userId: 'u-1',
        amountMl: 500,
        loggedAt: DateTime(2026, 12, 15, 10, 0),
      ),
    );

    final offlineReport = await engine.syncNow();
    expect(offlineReport.skippedOffline, isTrue);
    expect(offlineReport.remainingCount, 2);
    expect(transport.replayedIds, isEmpty);

    connectivity.setOnline(true);
    final onlineReport = await engine.syncNow();
    expect(onlineReport.skippedOffline, isFalse);
    expect(onlineReport.pushedCount, 2);
    expect(onlineReport.failedCount, 0);
    expect(onlineReport.remainingCount, 0);
    expect(transport.replayedIds, ['water_logs:w-1', 'water_logs:w-2']);

    final logs = await local.getRecentWaterLogs('u-1');
    expect(logs.every((l) => l.isSynced), isTrue);
  });

  test('Failed sync preserves queue entry and increments retry_count', () async {
    await local.insertWaterLog(
      WaterLog(
        id: 'w-fail',
        userId: 'u-1',
        amountMl: 300,
        loggedAt: DateTime(2026, 12, 15, 9, 0),
      ),
    );

    connectivity.setOnline(true);
    transport.shouldFail = true;

    final report = await engine.syncNow();
    expect(report.failedCount, 1);
    expect(report.remainingCount, 1);

    final queueRows = await db.db.query('sync_queue');
    expect(queueRows.first['retry_count'], 1);
    expect(queueRows.first['last_error'], contains('Simulated 503'));
  });

  test('Guest offline writes and deletes are never enqueued to sync_queue',
      () async {
    await local.insertWaterLog(
      WaterLog(
        id: 'guest-w-1',
        userId: kOfflineGuestUserId,
        amountMl: 250,
        loggedAt: DateTime(2026, 12, 19, 8, 0),
      ),
    );
    await local.softDelete(tableName: 'water_logs', recordId: 'guest-w-1');

    await nutritionLocal.insertMeal(
      MealLog(
        id: 'guest-m-1',
        userId: kOfflineGuestUserId,
        name: 'Cơm tấm',
        mealType: MealType.lunch,
        calories: 550,
        proteinG: 28,
        carbsG: 65,
        fatG: 18,
        source: 'manual',
        loggedAt: DateTime(2026, 12, 19, 12, 0),
      ),
    );
    await nutritionLocal.softDeleteMeal('guest-m-1');

    final queueRows = await db.db.query('sync_queue');
    expect(queueRows, isEmpty);
    expect(await engine.getPendingCount(userId: kOfflineGuestUserId), 0);
  });

  test('Legacy stuck guest rows in sync_queue are purged without hitting cloud',
      () async {
    // Simulate a legacy row created by an older app build in Guest mode.
    await db.db.insert('sync_queue', {
      'table_name': 'meal_logs',
      'record_id': 'legacy-guest-meal',
      'operation': 'upsert',
      'payload_json': jsonEncode({
        'id': 'legacy-guest-meal',
        'user_id': kOfflineGuestUserId,
        'name': 'Phở bò',
        'meal_type': 'breakfast',
        'calories': 450,
      }),
      'created_at': DateTime.now().toIso8601String(),
      'retry_count': 4,
      'last_error': 'PostgrestException 42501',
    });

    await local.insertWaterLog(
      WaterLog(
        id: 'real-w-1',
        userId: 'u-1',
        amountMl: 300,
        loggedAt: DateTime(2026, 12, 19, 9, 0),
      ),
    );

    connectivity.setOnline(true);
    final report = await engine.syncNow();

    expect(report.pushedCount, 1);
    expect(report.failedCount, 0);
    expect(report.remainingCount, 0);
    expect(transport.replayedIds, ['water_logs:real-w-1']);
    expect(await db.db.query('sync_queue'), isEmpty);
  });

  test('Multi-account switch skips foreign-user queue rows to avoid RLS 403',
      () async {
    await local.insertWaterLog(
      WaterLog(
        id: 'u1-w-1',
        userId: 'u-1',
        amountMl: 250,
        loggedAt: DateTime(2026, 12, 19, 8, 0),
      ),
    );
    await local.insertWaterLog(
      WaterLog(
        id: 'u2-w-1',
        userId: 'u-2',
        amountMl: 400,
        loggedAt: DateTime(2026, 12, 19, 9, 0),
      ),
    );

    connectivity.setOnline(true);
    transport.activeUserId = 'u-2';

    final report = await engine.syncNow();
    expect(report.pushedCount, 1);
    expect(report.failedCount, 0);
    expect(report.remainingCount, 0);
    expect(transport.replayedIds, ['water_logs:u2-w-1']);

    // u-1's row remains safely queued for when u-1 signs back in.
    final remaining = await db.db.query('sync_queue');
    expect(remaining.length, 1);
    expect(remaining.first['record_id'], 'u1-w-1');
  });

  test('Pull sync merges cloud logs into SQLite and protects pending local rows',
      () async {
    final nowLocal = DateTime(2026, 12, 19, 12, 0);
    final cloudTimeUtc = nowLocal.toUtc().toIso8601String();

    transport.remoteTables['meal_logs'] = [
      {
        'id': 'cloud-m-1',
        'user_id': 'u-1',
        'name': 'Bún bò Huế',
        'meal_type': 'lunch',
        'calories': 520,
        'protein_g': 29,
        'carbs_g': 62,
        'fat_g': 15,
        'source': 'manual',
        'barcode': null,
        'logged_at': cloudTimeUtc,
        'is_deleted': false,
        'updated_at': cloudTimeUtc,
      },
    ];
    transport.remoteTables['water_logs'] = [
      {
        'id': 'cloud-w-1',
        'user_id': 'u-1',
        'amount_ml': 350,
        'logged_at': cloudTimeUtc,
        'is_deleted': false,
        'updated_at': cloudTimeUtc,
      },
    ];

    connectivity.setOnline(true);
    final report = await engine.syncNow(pullRemote: true);

    expect(report.pulledCount, 2);
    expect(report.failedCount, 0);

    final meals = await nutritionLocal.getMealsForDate(
      userId: 'u-1',
      date: nowLocal,
    );
    expect(meals.length, 1);
    expect(meals.first.name, 'Bún bò Huế');
    expect(meals.first.isSynced, isTrue);

    final waters = await local.getRecentWaterLogs('u-1');
    expect(waters.length, 1);
    expect(waters.first.amountMl, 350);
    expect(waters.first.isSynced, isTrue);

    // Second sync with unchanged remote timestamps should pull 0 rows.
    final secondReport = await engine.syncNow(pullRemote: true);
    expect(secondReport.pulledCount, 0);
  });

  test('user_profiles queued offline replays cleanly without is_synced error',
      () async {
    await db.db.insert('sync_queue', {
      'table_name': 'user_profiles',
      'record_id': 'u-1',
      'operation': 'upsert',
      'payload_json': jsonEncode({
        'id': 'u-1',
        'email': 'sv@vku.udn.vn',
        'full_name': 'Sinh viên VKU',
        'height_cm': 172.0,
        'weight_kg': 66.0,
        'target_weight_kg': 63.0,
        'daily_water_goal_ml': 2300,
        'daily_calorie_goal': 2000,
        'daily_sleep_goal_hours': 7.5,
        'onboarding_completed': true,
        'updated_at': DateTime.now().toIso8601String(),
      }),
      'created_at': DateTime.now().toIso8601String(),
      'retry_count': 0,
    });

    connectivity.setOnline(true);
    final report = await engine.syncNow(pullRemote: false);

    expect(report.pushedCount, 1);
    expect(report.failedCount, 0);
    expect(transport.replayedIds, ['user_profiles:u-1']);
  });

  test('SyncCubit.scheduleAutoSync auto-pushes mutations when online', () async {
    connectivity.setOnline(true);
    final cubit = SyncCubit(engine);
    final wiredLocal = HealthLocalDataSource(
      db,
      onMutationQueued: cubit.scheduleAutoSync,
    );

    await wiredLocal.insertWaterLog(
      WaterLog(
        id: 'auto-w-1',
        userId: 'u-1',
        amountMl: 250,
        loggedAt: DateTime(2026, 12, 19, 10, 0),
      ),
    );

    // Wait past the 500ms debounce window.
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(transport.replayedIds, ['water_logs:auto-w-1']);
    expect(cubit.state.pendingCount, 0);
    await cubit.close();
  });
}
