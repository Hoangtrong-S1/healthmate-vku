import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Opens SQLite in the browser via WebAssembly + IndexedDB (`sqflite_common_ffi_web`).
Future<Database> openPlatformDatabase({
  required String dbName,
  required int version,
  required OnDatabaseCreateFn onCreate,
}) async {
  return databaseFactoryFfiWeb.openDatabase(
    dbName,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: onCreate,
    ),
  );
}
