## 1.1.0

### Fixed
* **Relative database names now point to the real database.** `init('app.db')` used to create an
  empty placeholder file in the working directory while sqflite stored the data in the platform
  databases directory, so `backup()` copied the empty file. It also failed on Android/iOS, where
  the working directory is not writable. The path is now resolved the way sqflite resolves it.
* `restore()` now closes the database, replaces the file (removing stale `-wal`/`-shm`/`-journal`
  files) and reopens it, so restored data is visible immediately and the open connection can no
  longer corrupt the restored file.
* `restore()` checks that the backup is a valid SQLite database before overwriting anything.
* `backup()` flushes the write-ahead log first, so the backup contains every committed change.
* Concurrent `init()` calls no longer open the database twice.
* `exists(..., forceString: true)` now compares values as text instead of wrapping them in quotes.
* Desktop no longer overwrites sqflite's global `databaseFactory`.
* Table names that are SQL keywords (such as `order`) now work.

### Added
* `TarsierLocalStorage.initialize()` with `version`, `onUpgrade`, `onDowngrade` and `foreignKeys`.
* Tables added to the table list in a later app version are created automatically when it opens.
* `TarsierLocalStorage`: `databasePath`, `isInitialized`, `close()`, `deleteDatabase()`,
  `transaction()`, `rawQuery()`, `execute()` and `databaseFactoryOverride`.
* `backup()` now returns the path of the backup file.
* `BaseTable`: `query()`, `where()`, `first()`, `count()`, `createObjects()`, `createMany()`,
  `updateWhere()`, `deleteWhere()`, `clear()`, `dropTable()` and a configurable `primaryKey`.
* Re-exports `Database`, `Transaction`, `Batch`, `ConflictAlgorithm`, `DatabaseExecutor`,
  `DatabaseFactory` and `inMemoryDatabasePath` from sqflite.
* macOS listed as a supported platform.

### Changed
* `createTable` uses `CREATE TABLE IF NOT EXISTS`.
* Platform-specific code is selected with conditional imports, so the library compiles cleanly
  for every platform.
* Requires Dart 3.8 / Flutter 3.32 or newer; supports the latest sqflite, sqflite_common_ffi,
  sqflite_common_ffi_web and archive releases. Upgraded to `flutter_lints` 6.
* Added a full test suite and a Flutter CI workflow.

## 1.0.6
- Updated dependency versions to latest stable releases
- Improved Dart 3 analysis and linting configuration
- Bumped compatibility with all Dart 3.x SDKs

## 1.0.5

* Finalized backup and restore operations
+ Added and tested a fully functional web sample
+ Added splash and image for web sample
+ Changed index DB name for web platform
+ Added logger class on the package that handles logging
* Modified README file to include enhancement

## 1.0.4

* Reconstructed pubspec file
+ Added `web` necessary files for sample
* Upgraded some dependencies and dev dependencies
* Refactored some codes`

## 1.0.3

+ Added `web` support
+ Required sdk `'3.2.1'` or higher
* Upgraded some dependencies and dev dependencies
* Modified `flutter_example`

## 1.0.2

+ Added topics
+ Required sdk `'3.0.0'` or higher
* Upgraded some dependencies
* Fixed some issue on reported warning

## 1.0.1

+ Added flutter example
+ Added example screenshots
* Added more information int the README file
* Fixed some issue on reported warning

## 1.0.0

- Support for SQLite database initialization and management.
- `BaseTable` abstraction for defining and managing database tables.
- `BaseTableModel` abstraction for defining data models.
- CRUD operations for tables and models.
- Cross-platform support for Android, iOS, Windows, and Linux.