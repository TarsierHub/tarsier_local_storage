import 'dart:async';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common/sqlite_api.dart';

import 'base_table.dart';
import 'database/database_factory.dart';
import 'enums/backup_restore_status.dart';
import 'io/file_ops.dart' as fs;
import 'logger/logger.dart';

/// Signature of the callbacks invoked when the database [Database] version
/// changes (see [TarsierLocalStorage.initialize]).
typedef DatabaseVersionChangeCallback =
    FutureOr<void> Function(Database db, int oldVersion, int newVersion);

/// A local storage manager class for handling database operations.
///
/// This class provides methods for initializing, opening, and managing
/// a local SQLite database. It supports creating tables dynamically
/// based on the provided list of [BaseTable] objects.
///
/// The connection is shared: every `TarsierLocalStorage()` instance (and every
/// [BaseTable]) works on the same database once it has been initialized.
///
/// Platform support:
/// - Android / iOS: `sqflite` plugin.
/// - Windows / Linux / macOS: `sqflite_common_ffi`.
/// - Web: `sqflite_common_ffi_web` (IndexedDB). Backup and restore are not
///   available on the web.
class TarsierLocalStorage {
  /// Creates a handle to the shared local storage.
  TarsierLocalStorage();

  /// Overrides the SQLite [DatabaseFactory] used to open databases.
  ///
  /// Leave `null` (the default) to select the factory for the current
  /// platform automatically. Set it before calling [init], for example to use
  /// `databaseFactoryFfi` in tests, or an encrypted factory.
  static DatabaseFactory? databaseFactoryOverride;

  static DatabaseFactory? _platformFactory;
  static Database? _database;
  static Future<Database>? _pending;
  static String? _databasePath;
  static _StorageConfig? _config;

  static DatabaseFactory get _factory =>
      databaseFactoryOverride ??
      (_platformFactory ??= createPlatformDatabaseFactory());

  /// The resolved path of the database, or `null` before it is opened.
  ///
  /// Relative names are resolved against the platform databases directory
  /// (the same rule sqflite applies), so this is where the data really lives.
  String? get databasePath => _databasePath;

  /// Whether the shared database is open.
  bool get isInitialized => _database?.isOpen ?? false;

  /// Returns the initialized database instance.
  ///
  /// If the database was closed, it is reopened with its last configuration.
  /// If it was never initialized, it is created with the default file name
  /// `'data.db'` and no predefined tables.
  Future<Database> get database {
    final db = _database;
    if (db != null && db.isOpen) return Future.value(db);
    final config = _config;
    if (config != null) return _ensureOpen(config);
    Logger.warn('TarsierLocalStorage used before init(); opening "data.db".');
    return init('data.db');
  }

  /// Initializes the database.
  ///
  /// This method sets up the database connection and creates the specified
  /// tables if they do not already exist. Tables added to [tables] in a later
  /// release of your app are created automatically the next time it opens.
  ///
  /// - [databaseFile]: The path to the database file. A relative name is
  ///   stored in the platform databases directory.
  /// - [tables]: A list of tables to initialize in the database.
  ///
  /// Returns the initialized [Database] instance. Calling it again while the
  /// database is open returns the already opened instance.
  ///
  /// Use [initialize] for schema versions, migrations and foreign keys.
  Future<Database> init(
    String databaseFile, [
    List<BaseTable> tables = const [],
  ]) => initialize(databaseFile, tables: tables);

  /// Initializes the database with full control over its configuration.
  ///
  /// - [databaseFile]: The path to the database file (see [init]).
  /// - [tables]: Tables to create when they do not exist yet.
  /// - [version]: The schema version. Increase it to run [onUpgrade].
  /// - [onUpgrade]: Runs when [version] is higher than the stored version,
  ///   after any missing tables were created. Use it for `ALTER TABLE` and
  ///   data migrations.
  /// - [onDowngrade]: Runs when [version] is lower than the stored version.
  /// - [foreignKeys]: Enables `PRAGMA foreign_keys` on every connection.
  ///
  /// Concurrent calls share a single open operation.
  Future<Database> initialize(
    String databaseFile, {
    List<BaseTable> tables = const [],
    int version = 1,
    DatabaseVersionChangeCallback? onUpgrade,
    DatabaseVersionChangeCallback? onDowngrade,
    bool foreignKeys = false,
  }) {
    final db = _database;
    if (db != null && db.isOpen) return Future.value(db);
    return _ensureOpen(
      _StorageConfig(
        path: databaseFile,
        tables: List.unmodifiable(tables),
        version: version,
        onUpgrade: onUpgrade,
        onDowngrade: onDowngrade,
        foreignKeys: foreignKeys,
      ),
    );
  }

  /// Opens the database file or creates it if it doesn't exist.
  ///
  /// Unlike [init], this does not register the database as the shared
  /// instance used by [BaseTable].
  ///
  /// - [databaseFile]: The path to the database file.
  /// - [tables]: A list of tables to initialize in the database.
  /// - [delete]: Deletes the existing database first.
  ///
  /// Returns the [Database] instance.
  Future<Database> open(
    String databaseFile,
    List<BaseTable> tables, {
    bool delete = false,
  }) async {
    final config = _StorageConfig(path: databaseFile, tables: tables);
    if (delete) {
      await _factory.deleteDatabase(await _resolvePath(databaseFile));
    }
    return _openWith(config);
  }

  /// Runs [action] inside a transaction on the shared database.
  ///
  /// Every statement in [action] must use the given [Transaction], not the
  /// database itself, or the call deadlocks.
  Future<R> transaction<R>(
    Future<R> Function(Transaction txn) action, {
    bool? exclusive,
  }) async => (await database).transaction(action, exclusive: exclusive);

  /// Runs a raw `SELECT` statement and returns its rows.
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async => (await database).rawQuery(sql, arguments);

  /// Executes a raw SQL statement that returns no rows.
  Future<void> execute(String sql, [List<Object?>? arguments]) async =>
      (await database).execute(sql, arguments);

  /// Closes the shared database.
  ///
  /// Its configuration is kept, so the next access (or [BaseTable] call)
  /// reopens it.
  Future<void> close() async {
    final pending = _pending;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {
        // The open failed: there is nothing to close.
      }
    }
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) await db.close();
  }

  /// Closes and permanently deletes the shared database.
  Future<void> deleteDatabase() async {
    final config = _config;
    final path =
        _databasePath ??
        (config == null ? null : await _resolvePath(config.path));
    await close();
    _config = null;
    _databasePath = null;
    if (path != null) await _factory.deleteDatabase(path);
  }

  /// Backs up the SQLite database to a specified directory.
  ///
  /// - [backupDirectory]: Target directory for the backup file.
  /// - [archive]: Whether to compress the backup into a `.zip` archive.
  /// - [extension]: Custom file extension for the backup (default: `.bk`).
  /// - [onStatusChanged]: Callback to track the backup progress.
  ///
  /// Returns the path of the written backup file
  /// (`<name><extension>`, plus `.zip` when [archive] is `true`).
  ///
  /// Not supported on the web.
  Future<String> backup({
    required String backupDirectory,
    bool archive = false,
    String extension = '.bk',
    void Function(BackupStatus status)? onStatusChanged,
  }) async {
    try {
      final path = _databasePath;
      if (path == null || !await fs.fileExists(path)) {
        throw Exception('Database file not found.');
      }

      // Flush the write-ahead log, if any, so the file holds every commit.
      await _checkpoint();

      onStatusChanged?.call(BackupStatus.creatingBackupDirectory);
      await fs.ensureDirectory(backupDirectory);

      var backupPath = p.join(
        backupDirectory,
        '${p.basenameWithoutExtension(path)}$extension',
      );

      onStatusChanged?.call(BackupStatus.writingBackupFile);
      final bytes = await fs.readFileBytes(path);

      if (archive) {
        onStatusChanged?.call(BackupStatus.creatingArchive);
        final zip = Archive()
          ..addFile(ArchiveFile(p.basename(backupPath), bytes.length, bytes));
        backupPath = '$backupPath.zip';
        await fs.writeFileBytes(backupPath, ZipEncoder().encode(zip));
      } else {
        await fs.writeFileBytes(backupPath, bytes);
      }

      onStatusChanged?.call(BackupStatus.completed);
      return backupPath;
    } catch (e) {
      onStatusChanged?.call(BackupStatus.failed);
      throw Exception('Backup failed: $e');
    }
  }

  /// Restores the SQLite database from a backup file.
  ///
  /// The current database is closed, replaced with the backup and reopened,
  /// so the shared connection sees the restored data immediately. The backup
  /// is checked to be a valid SQLite file before anything is overwritten.
  ///
  /// - [backupPath]: Path to the backup file (.bk or .zip).
  /// - [onStatusChanged]: Callback to track the restore progress.
  ///
  /// Not supported on the web.
  Future<void> restore({
    required String backupPath,
    void Function(RestoreStatus status)? onStatusChanged,
  }) async {
    try {
      onStatusChanged?.call(RestoreStatus.readingBackupFile);

      final target = _databasePath;
      if (target == null) {
        throw Exception('Database is not initialized.');
      }
      if (!await fs.fileExists(backupPath)) {
        throw Exception('Backup file not found.');
      }

      var bytes = await fs.readFileBytes(backupPath);

      if (p.extension(backupPath).toLowerCase() == '.zip') {
        onStatusChanged?.call(RestoreStatus.decodingArchive);
        bytes = _firstFileIn(ZipDecoder().decodeBytes(bytes));
      }

      if (!_isSqliteFile(bytes)) {
        throw Exception('The backup is not a valid SQLite database.');
      }

      onStatusChanged?.call(RestoreStatus.restoringDatabase);
      final wasOpen = isInitialized;
      await close();
      await fs.replaceDatabaseFile(target, bytes);

      final config = _config;
      if (wasOpen && config != null) await _ensureOpen(config);

      onStatusChanged?.call(RestoreStatus.completed);
    } catch (e) {
      onStatusChanged?.call(RestoreStatus.failed);
      throw Exception('Restore failed: $e');
    }
  }

  // ---------------------------------------------------------------------------

  Future<Database> _ensureOpen(_StorageConfig config) {
    return _pending ??= () async {
      try {
        final db = await _openWith(config);
        _config = config;
        _database = db;
        return db;
      } finally {
        _pending = null;
      }
    }();
  }

  Future<Database> _openWith(_StorageConfig config) async {
    final path = await _resolvePath(config.path);
    _databasePath = path;
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: config.version,
        onConfigure: config.foreignKeys
            ? (db) => db.execute('PRAGMA foreign_keys = ON')
            : null,
        onCreate: (db, version) => _ensureTables(db, config.tables),
        onUpgrade: (db, oldVersion, newVersion) async {
          await _ensureTables(db, config.tables);
          await config.onUpgrade?.call(db, oldVersion, newVersion);
        },
        onDowngrade: config.onDowngrade == null
            ? null
            : (db, oldVersion, newVersion) async =>
                  config.onDowngrade!(db, oldVersion, newVersion),
        // Creates tables registered after the database was first created.
        onOpen: (db) => _ensureTables(db, config.tables),
      ),
    );
  }

  /// Resolves [path] the way sqflite does, so [databasePath] is accurate.
  Future<String> _resolvePath(String path) async {
    if (path == inMemoryDatabasePath || path.startsWith('file:')) return path;
    if (p.isRelative(path)) {
      path = p.join(await _factory.getDatabasesPath(), path);
    }
    return p.normalize(path);
  }

  static Future<void> _ensureTables(Database db, List<BaseTable> tables) async {
    if (tables.isEmpty) return;
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final existing = {
      for (final row in rows) (row['name'] as String).toLowerCase(),
    };
    for (final table in tables) {
      if (!existing.contains(table.tableName.toLowerCase())) {
        await table.createTable(db);
      }
    }
  }

  static Future<void> _checkpoint() async {
    final db = _database;
    if (db == null || !db.isOpen) return;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // Not in WAL mode or not supported: the file is already complete.
    }
  }

  static Uint8List _firstFileIn(Archive archive) {
    for (final file in archive.files) {
      if (file.isFile) return file.content;
    }
    throw Exception('The backup archive is empty.');
  }

  /// The 16-byte header every SQLite 3 database file starts with.
  static const _sqliteHeader = 'SQLite format 3\u0000';

  static bool _isSqliteFile(List<int> bytes) {
    if (bytes.length < _sqliteHeader.length) return false;
    for (var i = 0; i < _sqliteHeader.length; i++) {
      if (bytes[i] != _sqliteHeader.codeUnitAt(i)) return false;
    }
    return true;
  }
}

/// How the shared database was opened, kept to reopen it after a restore.
class _StorageConfig {
  const _StorageConfig({
    required this.path,
    required this.tables,
    this.version = 1,
    this.onUpgrade,
    this.onDowngrade,
    this.foreignKeys = false,
  });

  final String path;
  final List<BaseTable> tables;
  final int version;
  final DatabaseVersionChangeCallback? onUpgrade;
  final DatabaseVersionChangeCallback? onDowngrade;
  final bool foreignKeys;
}
