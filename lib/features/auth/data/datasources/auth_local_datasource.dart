import 'dart:convert';

import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/features/auth/data/models/user_profile_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

abstract class AuthLocalDataSource {
  Future<String?> getActiveUserId();
  Future<void> setActiveUserId(String? userId);
  Future<UserProfileModel?> getProfile(String userId);
  Future<void> saveProfile(UserProfileModel profile);
  Future<void> enqueueProfileSync(UserProfileModel profile);
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  const AuthLocalDataSourceImpl({
    required AppDatabase database,
    required SharedPreferences prefs,
  })  : _database = database,
        _prefs = prefs;

  static const _activeUserKey = 'healthmate_active_user_id';
  final AppDatabase _database;
  final SharedPreferences _prefs;

  @override
  Future<String?> getActiveUserId() async => _prefs.getString(_activeUserKey);

  @override
  Future<void> setActiveUserId(String? userId) async {
    if (userId == null) {
      await _prefs.remove(_activeUserKey);
    } else {
      await _prefs.setString(_activeUserKey, userId);
    }
  }

  @override
  Future<UserProfileModel?> getProfile(String userId) async {
    final rows = await _database.db.query(
      'user_profiles',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProfileModel.fromDbMap(rows.first);
  }

  @override
  Future<void> saveProfile(UserProfileModel profile) async {
    await _database.db.insert(
      'user_profiles',
      profile.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> enqueueProfileSync(UserProfileModel profile) async {
    if (profile.id == kOfflineGuestUserId) return;
    await _database.db.insert('sync_queue', {
      'table_name': 'user_profiles',
      'record_id': profile.id,
      'operation': 'upsert',
      'payload_json': jsonEncode(profile.toSupabaseMap()),
      'created_at': DateTime.now().toIso8601String(),
      'retry_count': 0,
    });
  }
}
