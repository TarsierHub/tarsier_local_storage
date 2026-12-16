import 'dart:io';

import 'package:tarsier_local_storage/src/tarsier_local_storage_base.dart';

/// Native-only access to the database file.
extension TarsierLocalStorageFile on TarsierLocalStorage {
  /// The resolved database file, or `null` before the database is opened.
  ///
  /// Relative names passed to [TarsierLocalStorage.init] are resolved against
  /// the platform databases directory, so this always points at the real file.
  File? get databaseFile {
    final path = databasePath;
    return path == null ? null : File(path);
  }
}
