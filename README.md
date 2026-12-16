
<p align="center">
  <a href="https://pub.dev/packages/tarsier_local_storage">
    <img height="260" src="https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/logo.png">
  </a>
  <h1 align="center">Tarsier Local Storage</h1>
</p>

<p align="center">
  <a href="https://pub.dev/packages/tarsier_local_storage">
    <img src="https://img.shields.io/pub/v/tarsier_local_storage?label=pub.dev&labelColor=333940&logo=dart">
  </a>
  <a href="https://pub.dev/packages/tarsier_local_storage/score">
    <img src="https://img.shields.io/pub/points/tarsier_local_storage?color=2E8B57&label=pub%20points">
  </a>
  <a href="https://github.com/marianz-bonfire/tarsier_local_storage/actions/workflows/dart.yml">
    <img src="https://github.com/marianz-bonfire/tarsier_local_storage/actions/workflows/dart.yml/badge.svg">
  </a>
  <a href="https://tarsier-marianz.blogspot.com">
    <img src="https://img.shields.io/static/v1?label=website&message=tarsier-marianz&labelColor=135d34&logo=blogger&logoColor=white&color=fd3a13">
  </a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/tarsier_local_storage/latest/">Documentation</a> •
  <a href="https://github.com/marianz-bonfire/tarsier_local_storage/issues">Issues</a> •
  <a href="https://github.com/marianz-bonfire/tarsier_local_storage/tree/master/example">Example</a> •
  <a href="https://github.com/marianz-bonfire/tarsier_local_storage/blob/master/LICENSE">License</a> •
  <a href="https://pub.dev/packages/tarsier_local_storage">Pub.dev</a>
</p>


A simple and flexible library for managing SQLite databases in Dart and Flutter applications. It simplifies database operations with reusable abstractions for tables and models, making it easy to build scalable and maintainable applications.

## ✨ Features

- **Easy Database Management**: Initialize and manage SQLite databases effortlessly.
- **Dynamic Tables**: Define table schemas dynamically with support for CRUD operations.
- **Model Mapping**: Seamlessly map database rows to model objects.
- **Queries**: Filter, sort, page and count rows without writing SQL by hand.
- **Batch & Transactions**: Insert many rows at once and run atomic transactions.
- **Migrations**: Version your schema and migrate it with `onUpgrade`.
- **Cross-Platform**: Supports Android, iOS, macOS, Windows, Linux and Web.
- **Backup & Restore**: provides a simple and efficient way to backup and restore database.

## 🚀 Getting Started

Add the package to your `pubspec.yaml`:
```yaml
dependencies:
  tarsier_local_storage: ^1.1.0
```
Run the following command:
```bash
flutter pub get
```


## 📒 Usage
- ### Define a Model
Create a class that extends `BaseTableModel` to represent a database entity:
```dart
import 'package:tarsier_local_storage/tarsier_local_storage.dart';

class User extends BaseTableModel {
  final int? id;
  final String name;
  final DateTime createdAt;

  User({
    this.id,
    required this.name,
    required this.createdAt,
  });

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as int?,
      name: map['name'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.toIso8601String(),
    };
  }

  static const String tableName = 'users';

  static Map<String, String> get schema => {
        'id': 'INTEGER PRIMARY KEY',
        'name': 'TEXT',
        'created_at': 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP',
      };
}
```
- ### Define a Table
Create a table class by extending BaseTable:
```dart
import 'package:tarsier_local_storage/tarsier_local_storage.dart';

import 'user_model.dart';

class UserTable extends BaseTable<User> {
  UserTable()
      : super(
          tableName: User.tableName,
          schema: User.schema,
          fromMap: (map) => User.fromMap(map),
          toMap: (user) => user.toMap(),
        );
}
```
- ### Initialize the Database
Initialize the database and pass the table definitions:
```dart
void main() async {
  await TarsierLocalStorage().init('app.db', [
    UserTable(), // Table class extended by BaseTable
    ...          // Add more table class here
  ]);

  final userTable = UserTable();

  // Add a new user
  await userTable.createObject(
    User(id: 1, name: 'John Doe', createdAt: DateTime.now()),
  );
  // Or using Map on creating new user
  await userTable.create({
    'id': 2,
    'name': 'Jane Doe',
    'created_at': DateTime.now().toIso8601String(),
  });

  // Retrieve all users
  final users = await userTable.all();
  for (final user in users) {
    print(user.name);
  }
}
```

A relative name such as `'app.db'` is stored in the platform databases directory; pass an absolute
path to choose the location yourself. `storage.databasePath` tells you where the database lives.

- ### Query, Update and Delete

```dart
final userTable = UserTable();

final user = await userTable.get(1);                 // by primary key
final johns = await userTable.where({'name': 'John Doe'});
final page = await userTable.query(
  where: 'created_at > ?',
  whereArgs: ['2024-01-01'],
  orderBy: 'name',
  limit: 20,
  offset: 40,
);
final newest = await userTable.first(orderBy: 'created_at DESC');
final total = await userTable.count();
final hasJohn = await userTable.exists({'name': 'John Doe'});

await userTable.update(1, {'name': 'John Smith'});
await userTable.updateWhere({'name': 'Anonymous'}, where: 'name IS NULL');
await userTable.delete(1);
await userTable.deleteWhere(where: 'created_at < ?', whereArgs: ['2020-01-01']);
await userTable.clear(); // delete every row
```

Use a different primary key column by passing `primaryKey: 'uuid'` to the `BaseTable` constructor.

- ### Batch Inserts and Transactions

```dart
// One transaction for all rows: much faster than inserting in a loop.
await userTable.createObjects(usersToImport);

// Several statements that must succeed or fail together.
await storage.transaction((txn) async {
  await txn.insert('users', {'id': 3, 'name': 'Ann'});
  await txn.update('users', {'name': 'Bob'}, where: 'id = ?', whereArgs: [2]);
});

// Raw SQL when you need it.
final rows = await storage.rawQuery('SELECT name FROM users WHERE id > ?', [1]);
```

- ### Schema Versions and Migrations

Tables in the list are created when they don't exist yet, including tables you add in a later app
release. To change an existing table, bump `version` and migrate in `onUpgrade`:

```dart
await TarsierLocalStorage().initialize(
  'app.db',
  tables: [UserTable(), NoteTable()],
  version: 2,
  foreignKeys: true, // enables PRAGMA foreign_keys
  onUpgrade: (db, oldVersion, newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE users ADD COLUMN email TEXT');
    }
  },
);
```

- ### Closing and Deleting

```dart
await storage.close();          // reopened automatically on next use
await storage.deleteDatabase(); // closes and deletes the database
```

- ### Backup and Restore Functionality

This package provides a simple and efficient way to backup and restore an SQLite database in a Flutter application. It supports saving backups in a custom file format and optionally compressing them into .zip archives for storage efficiency.

  - ✅ Backup SQLite database to a specified directory
  - ✅ Restore database from a backup file (supports .zip and uncompressed files)
  - ✅ Supports progress tracking with callback functions
  - ✅ Efficient file handling with proper error management
  - ✅ Uses archive package for ZIP compression

1️⃣ Backup the Database
```dart
// Returns the path of the backup, e.g. /storage/emulated/0/backup/app.bk.zip
final backupPath = await storage.backup(
  backupDirectory: '/storage/emulated/0/backup',
  archive: true, // Set to false if you don't want ZIP compression
  extension: '.bk', // Custom file extension
  onStatusChanged: (status) => print('Backup Status: $status'),
);
```

2️⃣ Restore the Database

```dart
await storage.restore(
  backupPath: '/storage/emulated/0/backup/app.bk.zip',
  onStatusChanged: (status) => print('Restore Status: $status'),
);
```

The database is closed, replaced and reopened for you, so restored data is available right away.
The backup is checked to be a valid SQLite database before anything is overwritten.

3️⃣ Enum Status Callbacks

The backup and restore methods provide status updates via callbacks:

🔹 BackupStatus Enum

  - `creatingBackupDirectory` → Creating backup directory
  - `writingBackupFile` → Copying database file
  - `creatingArchive` → Compressing to ZIP (if enabled)
  - `completed` → Backup completed successfully
  - `failed` → Backup failed

🔹 RestoreStatus Enum

  - `readingBackupFile` → Reading backup file
  - `decodingArchive` → Extracting ZIP contents (if applicable)
  - `restoringDatabase` → Copying file to database location
  - `completed` → Restore completed successfully
  - `failed` → Restore failed

4️⃣ Error Handling

If the database file is missing or a backup file is corrupted, an exception will be thrown:
```dart
try {
  await storage.backup(backupDirectory: '/backup');
} catch (e) {
  print('Backup failed: $e');
}
```

📝 Notes

  - Ensure your app has **read/write** storage permissions if saving to external directories.
  - If using **ZIP** compression, the `.zip` file will replace the uncompressed backup.
  - Backup and restore work on Android, iOS, macOS, Windows and Linux. They are not available on the web.

## 🌐 Web Setup

On the web the database is stored in IndexedDB using
[sqflite_common_ffi_web](https://pub.dev/packages/sqflite_common_ffi_web). Copy its worker files
(`sqlite3.wasm` and `sqflite_sw.js`) into your app's `web/` folder once:

```bash
flutter pub add dev:sqflite_common_ffi_web
dart run sqflite_common_ffi_web:setup
```

## 📸 Example Screenshots

|       Home Screen         |          Notes Screen           |   Users Screen         |   Products  Screen         |   Categories Screen         |
| :------------------------: | :--------------------------------: | :--------------------------: | :--------------------------: | :--------------------------: |
| ![Home Screen][home-image] | ![Notes Screen][notes-image] | ![Users Screen][users-image] | ![Products Screen][products-image] | ![Categories Screen][categories-image] |

[home-image]: https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/home.png
[notes-image]: https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/notes.png
[users-image]: https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/users.png
[products-image]: https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/products.png
[categories-image]: https://raw.githubusercontent.com/marianz-bonfire/tarsier_local_storage/master/assets/categories.png



## 🎖️ License
This project is licensed under the [MIT License](https://mit-license.org/). See the LICENSE file for details.
## 🐞 Contributing
Contributions are welcome! Please submit a pull request or file an issue for any bugs or feature requests
on [GitHub](https://github.com/marianz-bonfire/tarsier_local_storage).