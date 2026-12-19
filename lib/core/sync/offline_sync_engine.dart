import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reserved local-only user ID for Offline Guest mode.
/// Rows belonging to this user are kept strictly in local SQLite and are
/// never pushed to Supabase (where RLS enforces `auth.uid() = user_id`).
const String kOfflineGuestUserId = '00000000-0000-0000-0000-000000000001';

abstract class SyncTransport {
  bool get isReady;
  String? get currentUserId;
  Future<void> upsertRow(String tableName, Map<String, dynamic> payload);
  Future<void> softDeleteRow(
    String tableName,
    String recordId,
    Map<String, dynamic> payload,
  );
  Future<List<Map<String, dynamic>>> fetchTableRows(
    String tableName,
    String userId,
  );
}

class SupabaseSyncTransport implements SyncTransport {
  const SupabaseSyncTransport(this._client);

  final SupabaseClient? _client;

  @override
  bool get isReady => _client != null && _client.auth.currentSession != null;

  @override
  String? get currentUserId => _client?.auth.currentUser?.id;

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
    final updateFields = <String, dynamic>{
      'is_deleted': payload['is_deleted'] ?? true,
      if (payload['updated_at'] != null) 'updated_at': payload['updated_at'],
    };
    await client.from(tableName).update(updateFields).eq('id', recordId);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTableRows(
    String tableName,
    String userId,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase client is not configured');
    }
    final rows = await client.from(tableName).select().eq('user_id', userId);
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }
}

class SyncReport extends Equatable {
  const SyncReport({
    required this.pushedCount,
    this.pulledCount = 0,
    required this.failedCount,
    required this.remainingCount,
    required this.skippedOffline,
    required this.timestamp,
  });

  final int pushedCount;
  final int pulledCount;
  final int failedCount;
  final int remainingCount;
  final bool skippedOffline;
  final DateTime timestamp;

  @override
  List<Object?> get props => [
        pushedCount,
        pulledCount,
        failedCount,
        remainingCount,
        skippedOffline,
        timestamp,
      ];
}

/// Ordered FIFO bidirectional offline-first sync engine.
///
/// 1. Filters out Offline Guest rows and foreign-account rows so Supabase RLS
///    never rejects queued entries with HTTP 403.
/// 2. Replays local SQLite `sync_queue` mutations to Supabase via
///    [SyncTransport], marks synced rows as `is_synced = 1`, and preserves
///    transient failures with retry counters.
/// 3. Pulls cloud changes for the authenticated user across all 5 health/meal
///    tables and merges them into local SQLite using Last-Write-Wins on
///    `updated_at`, without overwriting unpushed local mutations.
class OfflineSyncEngine {
  OfflineSyncEngine({
    required AppDatabase database,
    required ConnectivityService connectivity,
    required SyncTransport transport,
  })  : _database = database,
        _connectivity = connectivity,
        _transport = transport;

  static const List<String> _syncedLogTables = [
    'water_logs',
    'sleep_logs',
    'weight_logs',
    'workout_logs',
    'meal_logs',
  ];

  final AppDatabase _database;
  final ConnectivityService _connectivity;
  final SyncTransport _transport;

  StreamSubscription<bool>? _connectivitySub;
  bool _syncing = false;

  bool get hasCloudSession => _transport.isReady;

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

  Future<String?> _resolveOwnerUserId({
    required String tableName,
    required String recordId,
    required Map<String, dynamic> payload,
  }) async {
    final fromPayload = tableName == 'user_profiles'
        ? payload['id'] as String?
        : payload['user_id'] as String?;
    if (fromPayload != null && fromPayload.isNotEmpty) {
      return fromPayload;
    }
    if (!_syncedLogTables.contains(tableName)) {
      return null;
    }
    final localRows = await _database.db.query(
      tableName,
      columns: ['user_id'],
      where: 'id = ?',
      whereArgs: [recordId],
      limit: 1,
    );
    if (localRows.isEmpty) return null;
    return localRows.first['user_id'] as String?;
  }

  /// Removes any legacy Offline Guest mutations from `sync_queue`.
  Future<int> purgeGuestQueueItems() async {
    final items = await _database.db.query('sync_queue');
    int removed = 0;
    for (final item in items) {
      final queueId = (item['id']! as num).toInt();
      final tableName = item['table_name']! as String;
      final recordId = item['record_id']! as String;
      Map<String, dynamic> payload;
      try {
        payload =
            jsonDecode(item['payload_json']! as String) as Map<String, dynamic>;
      } catch (_) {
        payload = const {};
      }
      final ownerId = await _resolveOwnerUserId(
        tableName: tableName,
        recordId: recordId,
        payload: payload,
      );
      if (ownerId == kOfflineGuestUserId) {
        await _database.db.delete(
          'sync_queue',
          where: 'id = ?',
          whereArgs: [queueId],
        );
        removed++;
      }
    }
    return removed;
  }

  Future<int> getPendingCount({String? userId}) async {
    final targetUserId = userId ?? _transport.currentUserId;
    if (targetUserId == kOfflineGuestUserId) {
      return 0;
    }
    final items = await _database.db.query('sync_queue');
    int count = 0;
    for (final item in items) {
      final tableName = item['table_name']! as String;
      final recordId = item['record_id']! as String;
      Map<String, dynamic> payload;
      try {
        payload =
            jsonDecode(item['payload_json']! as String) as Map<String, dynamic>;
      } catch (_) {
        payload = const {};
      }
      final ownerId = await _resolveOwnerUserId(
        tableName: tableName,
        recordId: recordId,
        payload: payload,
      );
      if (ownerId == kOfflineGuestUserId) {
        continue;
      }
      if (targetUserId != null && ownerId != null && ownerId != targetUserId) {
        continue;
      }
      count++;
    }
    return count;
  }

  Future<SyncReport> syncNow({bool pullRemote = true}) async {
    final activeUserId = _transport.currentUserId;

    if (_syncing) {
      return SyncReport(
        pushedCount: 0,
        pulledCount: 0,
        failedCount: 0,
        remainingCount: await getPendingCount(userId: activeUserId),
        skippedOffline: false,
        timestamp: DateTime.now(),
      );
    }

    await purgeGuestQueueItems();

    final online = await _connectivity.isOnline;
    if (!online ||
        !_transport.isReady ||
        activeUserId == kOfflineGuestUserId) {
      return SyncReport(
        pushedCount: 0,
        pulledCount: 0,
        failedCount: 0,
        remainingCount: await getPendingCount(userId: activeUserId),
        skippedOffline: true,
        timestamp: DateTime.now(),
      );
    }

    _syncing = true;
    int pushed = 0;
    int pulled = 0;
    int failed = 0;

    try {
      final items = await _database.db.query(
        'sync_queue',
        orderBy: 'id ASC',
        limit: 200,
      );

      for (final item in items) {
        final queueId = (item['id']! as num).toInt();
        final tableName = item['table_name']! as String;
        final recordId = item['record_id']! as String;
        final operation = item['operation']! as String;
        final retryCount = (item['retry_count']! as num).toInt();
        final payload =
            jsonDecode(item['payload_json']! as String) as Map<String, dynamic>;

        final ownerId = await _resolveOwnerUserId(
          tableName: tableName,
          recordId: recordId,
          payload: payload,
        );

        if (ownerId == kOfflineGuestUserId) {
          await _database.db.delete(
            'sync_queue',
            where: 'id = ?',
            whereArgs: [queueId],
          );
          continue;
        }

        // Skip queued mutations belonging to a different account on this device.
        if (activeUserId != null &&
            ownerId != null &&
            ownerId != activeUserId) {
          continue;
        }

        try {
          if (operation == 'delete') {
            await _transport.softDeleteRow(tableName, recordId, payload);
          } else {
            await _transport.upsertRow(tableName, payload);
          }

          if (_syncedLogTables.contains(tableName)) {
            await _database.db.update(
              tableName,
              {'is_synced': 1},
              where: 'id = ?',
              whereArgs: [recordId],
            );
          }
          await _database.db.delete(
            'sync_queue',
            where: 'id = ?',
            whereArgs: [queueId],
          );
          pushed++;
        } catch (err) {
          // Drop unrecoverable orphan rows rejected by RLS when owner is unknown.
          if (err is PostgrestException &&
              err.code == '42501' &&
              ownerId == null) {
            await _database.db.delete(
              'sync_queue',
              where: 'id = ?',
              whereArgs: [queueId],
            );
            continue;
          }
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

      if (pullRemote &&
          activeUserId != null &&
          activeUserId != kOfflineGuestUserId) {
        pulled = await _pullRemoteTables(activeUserId);
      }
    } finally {
      _syncing = false;
    }

    return SyncReport(
      pushedCount: pushed,
      pulledCount: pulled,
      failedCount: failed,
      remainingCount: await getPendingCount(userId: activeUserId),
      skippedOffline: false,
      timestamp: DateTime.now(),
    );
  }

  Future<int> _pullRemoteTables(String userId) async {
    final pendingRows = await _database.db.query(
      'sync_queue',
      columns: ['table_name', 'record_id'],
    );
    final pendingKeys = pendingRows
        .map((r) => '${r['table_name']}:${r['record_id']}')
        .toSet();

    int pulled = 0;

    for (final table in _syncedLogTables) {
      List<Map<String, dynamic>> remoteRows;
      try {
        remoteRows = await _transport.fetchTableRows(table, userId);
      } catch (_) {
        continue;
      }

      for (final remote in remoteRows) {
        final recordId = remote['id'] as String?;
        if (recordId == null || recordId.isEmpty) continue;
        if (pendingKeys.contains('$table:$recordId')) continue;

        final remoteUpdatedAt =
            _parseUtc(remote['updated_at'] as String?) ??
                _parseUtc(remote['logged_at'] as String?);

        final localRows = await _database.db.query(
          table,
          columns: ['updated_at'],
          where: 'id = ?',
          whereArgs: [recordId],
          limit: 1,
        );

        if (localRows.isNotEmpty) {
          final localUpdatedAt =
              _parseUtc(localRows.first['updated_at'] as String?);
          if (localUpdatedAt != null &&
              remoteUpdatedAt != null &&
              !remoteUpdatedAt.isAfter(localUpdatedAt)) {
            continue;
          }
        }

        final localMap = _remoteRowToLocalMap(table, remote);
        if (localMap == null) continue;

        await _database.db.insert(
          table,
          localMap,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        pulled++;
      }
    }

    return pulled;
  }

  DateTime? _parseUtc(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  String _toLocalIso(Object? raw, {required String fallback}) {
    if (raw is String && raw.isNotEmpty) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) {
        return parsed.toLocal().toIso8601String();
      }
    }
    return fallback;
  }

  int _toSqliteBool(Object? raw) {
    if (raw is bool) return raw ? 1 : 0;
    if (raw is num) return raw != 0 ? 1 : 0;
    return 0;
  }

  Map<String, Object?>? _remoteRowToLocalMap(
    String table,
    Map<String, dynamic> r,
  ) {
    final nowIso = DateTime.now().toIso8601String();
    final id = r['id'] as String?;
    final userId = r['user_id'] as String?;
    if (id == null || userId == null) return null;

    final loggedAt = _toLocalIso(r['logged_at'], fallback: nowIso);
    final updatedAt = _toLocalIso(r['updated_at'], fallback: loggedAt);
    final isDeleted = _toSqliteBool(r['is_deleted']);

    switch (table) {
      case 'water_logs':
        return {
          'id': id,
          'user_id': userId,
          'amount_ml': (r['amount_ml'] as num?)?.toInt() ?? 0,
          'logged_at': loggedAt,
          'is_synced': 1,
          'is_deleted': isDeleted,
          'updated_at': updatedAt,
        };
      case 'sleep_logs':
        return {
          'id': id,
          'user_id': userId,
          'duration_hours': (r['duration_hours'] as num?)?.toDouble() ?? 0.0,
          'quality': (r['quality'] as num?)?.toInt() ?? 4,
          'bedtime': _toLocalIso(r['bedtime'], fallback: loggedAt),
          'wake_time': _toLocalIso(r['wake_time'], fallback: loggedAt),
          'logged_at': loggedAt,
          'is_synced': 1,
          'is_deleted': isDeleted,
          'updated_at': updatedAt,
        };
      case 'weight_logs':
        return {
          'id': id,
          'user_id': userId,
          'weight_kg': (r['weight_kg'] as num?)?.toDouble() ?? 0.0,
          'note': r['note'] as String?,
          'logged_at': loggedAt,
          'is_synced': 1,
          'is_deleted': isDeleted,
          'updated_at': updatedAt,
        };
      case 'workout_logs':
        return {
          'id': id,
          'user_id': userId,
          'activity_type': r['activity_type'] as String? ?? 'Workout',
          'duration_seconds': (r['duration_seconds'] as num?)?.toInt() ?? 0,
          'calories_burned': (r['calories_burned'] as num?)?.toInt() ?? 0,
          'note': r['note'] as String?,
          'logged_at': loggedAt,
          'is_synced': 1,
          'is_deleted': isDeleted,
          'updated_at': updatedAt,
        };
      case 'meal_logs':
        return {
          'id': id,
          'user_id': userId,
          'name': r['name'] as String? ?? 'Bữa ăn',
          'meal_type': r['meal_type'] as String? ?? 'lunch',
          'calories': (r['calories'] as num?)?.toInt() ?? 0,
          'protein_g': (r['protein_g'] as num?)?.toDouble() ?? 0.0,
          'carbs_g': (r['carbs_g'] as num?)?.toDouble() ?? 0.0,
          'fat_g': (r['fat_g'] as num?)?.toDouble() ?? 0.0,
          'source': r['source'] as String? ?? 'manual',
          'barcode': r['barcode'] as String?,
          'logged_at': loggedAt,
          'is_synced': 1,
          'is_deleted': isDeleted,
          'updated_at': updatedAt,
        };
      default:
        return null;
    }
  }
}
