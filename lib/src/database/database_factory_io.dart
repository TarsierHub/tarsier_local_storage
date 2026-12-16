import 'dart:io' show Platform;

import 'package:sqflite/sqflite.dart' as plugin;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

/// Returns the sqflite plugin factory on Android/iOS and the FFI factory on
/// desktop hosts (Windows, Linux, macOS), which also covers `flutter test`.
///
/// The factory is returned directly instead of being assigned to sqflite's
/// global `databaseFactory`, so the app's own sqflite setup is left untouched.
DatabaseFactory createPlatformDatabaseFactory() {
  if (Platform.isAndroid || Platform.isIOS) {
    return plugin.databaseFactorySqflitePlugin;
  }
  ffi.sqfliteFfiInit();
  return ffi.databaseFactoryFfi;
}
