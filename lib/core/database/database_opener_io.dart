import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens SQLite using native `sqflite` on Android/iOS and `sqflite_common_ffi`
/// on Desktop (Windows/Linux/macOS).
Future<Database> openPlatformDatabase({
  required String dbName,
  required int version,
  required OnDatabaseCreateFn onCreate,
}) async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    final factory = databaseFactoryFfi;
    final dir = await factory.getDatabasesPath();
    await Directory(dir).create(recursive: true);
    final dbPath = p.join(dir, dbName);
    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: onCreate,
      ),
    );
  }

  final databasesPath = await getDatabasesPath();
  final dbPath = p.join(databasesPath, dbName);
  return openDatabase(
    dbPath,
    version: version,
    onCreate: onCreate,
  );
}
