import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Offline-first local SQLite database for HealthMate.
///
/// Uses native SQLite on Android/iOS and `sqflite_common_ffi` on Desktop
/// (Windows/Linux/macOS) so the app runs cleanly everywhere.
class AppDatabase {
  AppDatabase._(this._db);

  static const String _dbName = 'healthmate_vku.db';
  static const int _dbVersion = 1;

  final Database _db;

  Database get db => _db;

  static Future<AppDatabase> open() async {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      final dir = await factory.getDatabasesPath();
      await Directory(dir).create(recursive: true);
      final dbPath = p.join(dir, _dbName);
      final db = await factory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: _dbVersion,
          onCreate: _onCreate,
        ),
      );
      return AppDatabase._(db);
    }

    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _dbName);
    final db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: _onCreate,
    );
    return AppDatabase._(db);
  }

  /// Opens an isolated in-memory database for automated Unit/Integration tests.
  static Future<AppDatabase> inMemory({
    required DatabaseFactory factory,
  }) async {
    final db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onCreate: _onCreate,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profiles (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        full_name TEXT NOT NULL,
        height_cm REAL NOT NULL DEFAULT 170,
        weight_kg REAL NOT NULL DEFAULT 65,
        target_weight_kg REAL NOT NULL DEFAULT 63,
        daily_water_goal_ml INTEGER NOT NULL DEFAULT 2200,
        daily_calorie_goal INTEGER NOT NULL DEFAULT 2000,
        daily_sleep_goal_hours REAL NOT NULL DEFAULT 7.5,
        onboarding_completed INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE water_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        amount_ml INTEGER NOT NULL,
        logged_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_water_logs_user_date ON water_logs(user_id, logged_at)',
    );

    await db.execute('''
      CREATE TABLE sleep_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        duration_hours REAL NOT NULL,
        quality INTEGER NOT NULL DEFAULT 4,
        bedtime TEXT NOT NULL,
        wake_time TEXT NOT NULL,
        logged_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_sleep_logs_user_date ON sleep_logs(user_id, logged_at)',
    );

    await db.execute('''
      CREATE TABLE weight_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        note TEXT,
        logged_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_weight_logs_user_date ON weight_logs(user_id, logged_at)',
    );

    await db.execute('''
      CREATE TABLE workout_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        activity_type TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        calories_burned INTEGER NOT NULL,
        note TEXT,
        logged_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_workout_logs_user_date ON workout_logs(user_id, logged_at)',
    );

    await db.execute('''
      CREATE TABLE meal_logs (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        meal_type TEXT NOT NULL,
        calories INTEGER NOT NULL,
        protein_g REAL NOT NULL DEFAULT 0,
        carbs_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL DEFAULT 0,
        source TEXT NOT NULL DEFAULT 'manual',
        barcode TEXT,
        logged_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_meal_logs_user_date ON meal_logs(user_id, logged_at)',
    );

    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        table_name TEXT NOT NULL,
        record_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_sync_queue_created ON sync_queue(created_at)',
    );
  }

  Future<void> close() => _db.close();
}
