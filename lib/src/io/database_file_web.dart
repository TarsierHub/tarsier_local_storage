import 'package:tarsier_local_storage/src/tarsier_local_storage_base.dart';

/// On the web the database lives in IndexedDB, so there is no file.
extension TarsierLocalStorageFile on TarsierLocalStorage {
  /// Always `null` on the web. Use [TarsierLocalStorage.databasePath] instead.
  Null get databaseFile => null;
}
