// ignore_for_file: avoid_print
import 'package:tarsier_local_storage/tarsier_local_storage.dart';

/// A complete tour of the API. See `example/flutter_example` for a full app.
Future<void> main() async {
  final storage = TarsierLocalStorage();

  // A relative name is stored in the platform databases directory.
  await storage.initialize(
    'sample.db',
    tables: [UserTable()], // Table classes extended from BaseTable
    version: 1, // Bump it and use onUpgrade to migrate the schema
    foreignKeys: true,
  );
  print('Database: ${storage.databasePath}');

  final userTable = UserTable();

  // Insert many rows in one transaction.
  await userTable.createObjects([
    for (var i = 1; i <= 5; i++)
      User(
        id: i,
        name: 'Name $i',
        email: 'name$i@example.com',
        createdAt: DateTime.now(),
      ),
  ]);

  // Read.
  print('All users: ${(await userTable.all()).length}');
  print('User #2: ${(await userTable.get(2))?.name}');
  print(
    'Count with id > 2: '
    '${await userTable.count(where: 'id > ?', whereArgs: [2])}',
  );
  final page = await userTable.query(orderBy: 'id DESC', limit: 2);
  print('Last two: ${page.map((u) => u.name).toList()}');
  final byName = await userTable.where({'name': 'Name 3'});
  print('Named "Name 3": ${byName.map((u) => u.id).toList()}');

  // Update and delete.
  await userTable.updateObject(
    1,
    User(
      id: 1,
      name: 'Renamed',
      email: 'renamed@example.com',
      createdAt: DateTime.now(),
    ),
  );
  await userTable.deleteWhere(where: 'id = ?', whereArgs: [5]);

  // Back up the database (native platforms only).
  final backupPath = await storage.backup(
    backupDirectory: 'backup',
    archive: true,
    onStatusChanged: (status) => print('Backup: ${status.name}'),
  );

  // Change the data, then restore the backup.
  await userTable.clear();
  print('Users after clear: ${await userTable.count()}');

  await storage.restore(
    backupPath: backupPath,
    onStatusChanged: (status) => print('Restore: ${status.name}'),
  );
  print('Users after restore: ${await userTable.count()}');

  await storage.close();
}

/// The `users` table.
class UserTable extends BaseTable<User> {
  /// Creates the table definition.
  UserTable()
    : super(
        tableName: User.tableName,
        schema: User.schema,
        fromMap: User.fromMap,
        toMap: (user) => user.toMap(),
      );
}

/// A row of the `users` table.
class User extends BaseTableModel {
  /// The primary key.
  final int? id;

  /// The display name.
  final String name;

  /// The e-mail address.
  final String email;

  /// When the user was created.
  final DateTime createdAt;

  /// Creates a user.
  User({
    this.id,
    required this.name,
    required this.email,
    required this.createdAt,
  });

  /// Creates a user from a database row.
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as int?,
      name: map['name'] as String,
      email: map['email'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// The table name.
  static const String tableName = 'users';

  /// The table columns and their SQL definitions.
  static Map<String, String> get schema => {
    'id': 'INTEGER PRIMARY KEY',
    'name': 'TEXT',
    'email': 'TEXT',
    'created_at': 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP',
  };
}
