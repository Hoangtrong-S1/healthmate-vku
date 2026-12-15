import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class SyncTransport {
  bool get isReady;
  Future<void> upsertRow(String tableName, Map<String, dynamic> payload);
  Future<void> softDeleteRow(
    String tableName,
    String recordId,
    Map<String, dynamic> payload,
  );
}

class SupabaseSyncTransport implements SyncTransport {
  const SupabaseSyncTransport(this._client);

  final SupabaseClient? _client;

  @override
  bool get isReady => _client != null && _client.auth.currentSession != null;

  @override
  Future<void> upsertRow(String tableName, Map<String, dynamic> payload) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    await client.from(tableName).upsert(payload);
  }

  @override
  Future<void> softDeleteRow(
    String tableName,
    String recordId,
    Map<String, dynamic> payload,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    await client.from(tableName).update(payload).eq('id', recordId);
  }
}

class SyncReport extends Equatable {
  const SyncReport({
    required this.pushedCount,
    required this.failedCount,
    required this.remainingCount,
    required this.skippedOffline,
    required this.timestamp,
  });

  final int pushedCount;
  final int failedCount;
  final int remainingCount;
  final bool skippedOffline;
  final DateTime timestamp;

  @override
  List<Object?> get props =>
      [pushedCount, failedCount, remainingCount, skippedOffline, timestamp];
}

/// Ordered FIFO offline-first sync engine.
///
/// Reads mutations from SQLite `sync_queue`, replays them to Supabase via
/// [SyncTransport] when online, marks local records as `is_synced = 1`, and
/// preserves failed entries with retry counters so offline logs are never lost.
class OfflineSyncEngine {
  OfflineSyncEngine({
    required AppDatabase database,
    required ConnectivityService connectivity,
    required SyncTransport transport,
  })  : _database = database,
        _connectivity = connectivity,
        _transport = transport;

  final AppDatabase _database;
  final ConnectivityService _connectivity;
  final SyncTransport _transport;

  StreamSubscription<bool>? _connectivitySub;
  bool _syncing = false;

  void startListening({void Function(SyncReport report)? onSynced}) {
    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onStatusChanged.listen((online) async {
      if (online) {
        final report = await syncNow();
        onSynced?.call(report);
      }
    });
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
  }

  Future<int> getPendingCount() async {
    final rows =
        await _database.db.rawQuery('SELECT COUNT(*) AS cnt FROM sync_queue');
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }

  Future<SyncReport> syncNow() async {
    if (_syncing) {
      return SyncReport(
        pushedCount: 0,
        failedCount: 0,
        remainingCount: await getPendingCount(),
        skippedOffline: false,
        timestamp: DateTime.now(),
      );
    }

    final online = await _connectivity.isOnline;
    if (!online || !_transport.isReady) {
      return SyncReport(
        pushedCount: 0,
        failedCount: 0,
        remainingCount: await getPendingCount(),
        skippedOffline: true,
        timestamp: DateTime.now(),
      );
    }

    _syncing = true;
    int pushed = 0;
    int failed = 0;

    try {
      final items = await _database.db.query(
        'sync_queue',
        orderBy: 'id ASC',
        limit: 100,
      );

      for (final item in items) {
        final queueId = (item['id']! as num).toInt();
        final tableName = item['table_name']! as String;
        final recordId = item['record_id']! as String;
        final operation = item['operation']! as String;
        final retryCount = (item['retry_count']! as num).toInt();
        final payload =
            jsonDecode(item['payload_json']! as String) as Map<String, dynamic>;

        try {
          if (operation == 'delete') {
            await _transport.softDeleteRow(tableName, recordId, payload);
          } else {
            await _transport.upsertRow(tableName, payload);
          }

          await _database.db.update(
            tableName,
            {'is_synced': 1},
            where: 'id = ?',
            whereArgs: [recordId],
          );
          await _database.db.delete(
            'sync_queue',
            where: 'id = ?',
            whereArgs: [queueId],
          );
          pushed++;
        } catch (err) {
          failed++;
          await _database.db.update(
            'sync_queue',
            {
              'retry_count': retryCount + 1,
              'last_error': err.toString(),
            },
            where: 'id = ?',
            whereArgs: [queueId],
          );
        }
      }
    } finally {
      _syncing = false;
    }

    return SyncReport(
      pushedCount: pushed,
      failedCount: failed,
      remainingCount: await getPendingCount(),
      skippedOffline: false,
      timestamp: DateTime.now(),
    );
  }
}
