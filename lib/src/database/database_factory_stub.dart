import 'package:sqflite_common/sqlite_api.dart';

/// Fallback used on platforms with neither `dart:io` nor JS interop.
DatabaseFactory createPlatformDatabaseFactory() =>
    throw UnsupportedError('TarsierLocalStorage: unsupported platform.');
