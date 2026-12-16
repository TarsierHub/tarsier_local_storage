// Provides `TarsierLocalStorage.databaseFile` (a `dart:io` File) on native
// platforms, without making the core library depend on `dart:io` on the web.
//
// The `dart:io` variant is the default so IDEs and the analyzer show the
// native signature.
export 'database_file_io.dart'
    if (dart.library.js_interop) 'database_file_web.dart';
