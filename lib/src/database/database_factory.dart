// Selects the right SQLite database factory for the current platform.
//
// - Android / iOS: the `sqflite` plugin.
// - Windows / Linux / macOS (and `flutter test` on any host): `sqflite_common_ffi`.
// - Web: `sqflite_common_ffi_web` (IndexedDB backed).
export 'database_factory_stub.dart'
    if (dart.library.io) 'database_factory_io.dart'
    if (dart.library.js_interop) 'database_factory_web.dart';
