import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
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
  final List<String> replayedIds = [];
  bool shouldFail = false;

  @override
  bool get isReady => true;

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
}

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late HealthLocalDataSource local;
  late _FakeConnectivity connectivity;
  late _FakeSyncTransport transport;
  late OfflineSyncEngine engine;

  setUp(() async {
    db = await AppDatabase.inMemory(factory: databaseFactoryFfi);
    local = HealthLocalDataSource(db);
    connectivity = _FakeConnectivity(online: false);
    transport = _FakeSyncTransport();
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
}
