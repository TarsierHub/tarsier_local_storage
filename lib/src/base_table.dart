import 'dart:async';

import 'package:sqflite_common/sqlite_api.dart' as sql;

import 'base_table_model.dart';
import 'tarsier_local_storage_base.dart';

/// Abstract class for defining a base table for database operations.
///
/// This class provides common CRUD (Create, Read, Update, Delete)
/// operations and a framework for creating dynamic tables in the database.
///
/// To use this class:
/// - Extend it and define a concrete implementation for your table.
/// - Implement the `fromMap` and `toMap` functions for converting objects to/from the database format.
///
/// Example:
/// ```dart
/// class UserTable extends BaseTable<User> {
///   UserTable()
///       : super(
///           tableName: User.tableName,
///           schema: User.schema,
///           fromMap: (map) => User.fromMap(map),
///           toMap: (user) => user.toMap(),
///         );
/// }
/// ```
abstract class BaseTable<T extends BaseTableModel> {
  /// The name of the table in the database.
  final String tableName;

  /// The schema of the table, where the key is the column name, and the value is its SQL type definition.
  final Map<String, String> schema;

  /// Function to convert a map from the database into a model object.
  final T Function(Map<String, dynamic>) fromMap;

  /// Function to convert a model object into a map for the database.
  final Map<String, dynamic> Function(T) toMap;

  /// The primary key column used by [get], [update], [delete] and [all].
  /// Defaults to `'id'`.
  final String primaryKey;

  /// Constructor for the `BaseTable`.
  ///
  /// - [tableName]: The name of the table in the database.
  /// - [schema]: A map defining the schema of the table.
  /// - [fromMap]: A function to map database rows to model objects.
  /// - [toMap]: A function to map model objects to database rows.
  /// - [primaryKey]: The primary key column. Defaults to `'id'`.
  BaseTable({
    required this.tableName,
    required this.schema,
    required this.fromMap,
    required this.toMap,
    this.primaryKey = 'id',
  });

  String get _quotedTable => _quote(tableName);

  String get _primaryKeyClause => '${_quote(primaryKey)} = ?';

  /// Creates the table in the database if it does not exist.
  ///
  /// This method dynamically generates the `CREATE TABLE IF NOT EXISTS` SQL
  /// based on the table schema and executes it.
  ///
  /// - [db]: The database instance.
  Future<void> createTable(sql.Database db) async {
    final columns = schema.entries.map((e) => '${e.key} ${e.value}').join(', ');
    await db.execute('CREATE TABLE IF NOT EXISTS $_quotedTable ($columns)');
  }

  /// Drops the table and all of its rows.
  Future<void> dropTable() async {
    final db = await getDatabase();
    await db.execute('DROP TABLE IF EXISTS $_quotedTable');
  }

  /// Inserts a model object into the database.
  ///
  /// - [data]: The model object to be inserted.
  ///
  /// Returns the ID of the inserted row.
  Future<int> createObject(T data) async {
    return await create(toMap(data));
  }

  /// Inserts a map of data into the database.
  ///
  /// A row with the same primary key is replaced.
  ///
  /// - [data]: A map representing the row to be inserted.
  ///
  /// Returns the ID of the inserted row.
  Future<int> create(Map<String, dynamic> data) async {
    final db = await getDatabase();
    return db.insert(
      tableName,
      data,
      conflictAlgorithm: sql.ConflictAlgorithm.replace,
    );
  }

  /// Inserts many model objects in a single transaction.
  ///
  /// Much faster than calling [createObject] in a loop. Returns the IDs of
  /// the inserted rows, in order.
  Future<List<int>> createObjects(
    Iterable<T> items, {
    sql.ConflictAlgorithm conflictAlgorithm = sql.ConflictAlgorithm.replace,
  }) {
    return createMany(items.map(toMap), conflictAlgorithm: conflictAlgorithm);
  }

  /// Inserts many rows in a single transaction.
  ///
  /// Returns the IDs of the inserted rows, in order.
  Future<List<int>> createMany(
    Iterable<Map<String, dynamic>> rows, {
    sql.ConflictAlgorithm conflictAlgorithm = sql.ConflictAlgorithm.replace,
  }) async {
    final db = await getDatabase();
    return db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(tableName, row, conflictAlgorithm: conflictAlgorithm);
      }
      final results = await batch.commit();
      return [for (final id in results) id as int];
    });
  }

  /// Retrieves all rows from the table, ordered by the primary key.
  ///
  /// Returns a list of model objects.
  Future<List<T>> all() async {
    final db = await getDatabase();
    final data = await db.query(
      tableName,
      orderBy: schema.containsKey(primaryKey) ? _quote(primaryKey) : null,
    );
    return data.map(fromMap).toList();
  }

  /// Retrieves rows matching an SQL `WHERE` clause.
  ///
  /// - [where]: The clause without the `WHERE` keyword, using `?` placeholders.
  /// - [whereArgs]: The values for the placeholders.
  /// - [orderBy]: An SQL `ORDER BY` expression, such as `'name DESC'`.
  /// - [limit] and [offset]: Paging.
  ///
  /// ```dart
  /// final page = await userTable.query(
  ///   where: 'name LIKE ?',
  ///   whereArgs: ['J%'],
  ///   orderBy: 'name',
  ///   limit: 20,
  ///   offset: 40,
  /// );
  /// ```
  Future<List<T>> query({
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
    int? offset,
    bool? distinct,
  }) async {
    final db = await getDatabase();
    final data = await db.query(
      tableName,
      distinct: distinct,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    return data.map(fromMap).toList();
  }

  /// Retrieves rows whose columns equal the given values.
  ///
  /// A `null` value matches `NULL` columns.
  ///
  /// ```dart
  /// final admins = await userTable.where({'role': 'admin'});
  /// ```
  Future<List<T>> where(
    Map<String, Object?> conditions, {
    String? orderBy,
    int? limit,
    int? offset,
  }) {
    final (clause, args) = _equalityClause(conditions);
    return query(
      where: clause,
      whereArgs: args,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
  }

  /// Retrieves the first row matching [where], or `null` if there is none.
  Future<T?> first({
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    final rows = await query(
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Retrieves a single row by a specific column value.
  ///
  /// - [value]: The value to match.
  /// - [columnName]: The column to filter by. Defaults to `'id'`, which
  ///   means the [primaryKey].
  ///
  /// Returns the matching model object or `null` if no match is found.
  Future<T?> get(dynamic value, {String columnName = 'id'}) async {
    final column = columnName == 'id' ? primaryKey : columnName;
    final db = await getDatabase();
    final data = await db.query(
      tableName,
      where: '${_quote(column)} = ?',
      whereArgs: [value],
      limit: 1,
    );
    if (data.isNotEmpty) {
      return fromMap(data.first);
    }
    return null;
  }

  /// Counts the rows, optionally only those matching [where].
  Future<int> count({String? where, List<Object?>? whereArgs}) async {
    final db = await getDatabase();
    final filter = where == null ? '' : ' WHERE $where';
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM $_quotedTable$filter',
      whereArgs,
    );
    return (result.first.values.first as num?)?.toInt() ?? 0;
  }

  /// Updates a row with a new model object.
  ///
  /// - [id]: The ID of the row to update.
  /// - [item]: The new data as a model object.
  ///
  /// Returns the number of rows affected.
  Future<int> updateObject(int id, T item) async {
    return update(id, toMap(item));
  }

  /// Updates a row with new data.
  ///
  /// - [id]: The ID of the row to update.
  /// - [data]: A map of the new data.
  ///
  /// Returns the number of rows affected.
  Future<int> update(int id, Map<String, dynamic> data) async {
    final db = await getDatabase();
    return db.update(
      tableName,
      data,
      where: _primaryKeyClause,
      whereArgs: [id],
    );
  }

  /// Updates every row matching [where] with [data].
  ///
  /// Returns the number of rows affected.
  Future<int> updateWhere(
    Map<String, dynamic> data, {
    required String where,
    List<Object?>? whereArgs,
  }) async {
    final db = await getDatabase();
    return db.update(tableName, data, where: where, whereArgs: whereArgs);
  }

  /// Deletes a row by its ID.
  ///
  /// - [id]: The ID of the row to delete.
  Future<void> delete(int id) async {
    final db = await getDatabase();
    await db.delete(tableName, where: _primaryKeyClause, whereArgs: [id]);
  }

  /// Deletes every row matching [where].
  ///
  /// Returns the number of rows deleted.
  Future<int> deleteWhere({
    required String where,
    List<Object?>? whereArgs,
  }) async {
    final db = await getDatabase();
    return db.delete(tableName, where: where, whereArgs: whereArgs);
  }

  /// Deletes every row of the table and returns how many were deleted.
  Future<int> clear() async {
    final db = await getDatabase();
    return db.delete(tableName);
  }

  /// Checks if a row exists in the table.
  ///
  /// - [conditions]: A map where the key is the column name, and the value is
  ///   the value to match. An empty map checks whether the table has any row.
  /// - [forceString]: Compares columns and values as text, so `1` matches
  ///   `'1'`.
  ///
  /// Returns `true` if a matching row exists, otherwise `false`.
  Future<bool> exists(
    Map<String, dynamic> conditions, {
    bool forceString = false,
  }) async {
    final db = await getDatabase();
    final (clause, args) = _equalityClause(
      conditions,
      forceString: forceString,
    );

    final result = await db.query(
      tableName,
      columns: const ['1'],
      where: clause,
      whereArgs: args,
      limit: 1,
    );

    return result.isNotEmpty;
  }

  /// Retrieves the database instance from `TarsierLocalStorage`.
  ///
  /// Returns the initialized [sql.Database] instance.
  Future<sql.Database> getDatabase() async {
    return await TarsierLocalStorage().database;
  }

  /// Builds `a = ? AND b IS NULL ...` from [conditions].
  static (String?, List<Object?>?) _equalityClause(
    Map<String, Object?> conditions, {
    bool forceString = false,
  }) {
    if (conditions.isEmpty) return (null, null);
    final parts = <String>[];
    final args = <Object?>[];
    conditions.forEach((column, value) {
      final name = _quote(column);
      if (value == null) {
        parts.add('$name IS NULL');
      } else if (forceString) {
        parts.add('CAST($name AS TEXT) = ?');
        args.add(value.toString());
      } else {
        parts.add('$name = ?');
        args.add(value);
      }
    });
    return (parts.join(' AND '), args);
  }

  /// Quotes an SQL identifier, so reserved words such as `order` work.
  static String _quote(String identifier) =>
      '"${identifier.replaceAll('"', '""')}"';
}
