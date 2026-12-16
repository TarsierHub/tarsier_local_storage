import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show SqfliteFfiWebOptions, createDatabaseFactoryFfiWeb;

/// IndexedDB name used to persist databases on the web.
const indexedDbName = 'tarsier_local_storage';

/// Returns the IndexedDB-backed SQLite factory used on the web.
///
/// The hosting app must ship `sqlite3.wasm` and `sqflite_sw.js` in its `web/`
/// folder (`dart run sqflite_common_ffi_web:setup`).
DatabaseFactory createPlatformDatabaseFactory() => createDatabaseFactoryFfiWeb(
  options: SqfliteFfiWebOptions(indexedDbName: indexedDbName),
);
