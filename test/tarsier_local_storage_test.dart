import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tarsier_local_storage/tarsier_local_storage.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  final storage = TarsierLocalStorage();
  final users = UserTable();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tarsier_test_');
    dbPath = p.join(tempDir.path, 'data.db');
    await storage.init(dbPath, [UserTable()]);
  });

  tearDown(() async {
    await storage.deleteDatabase();
    await tempDir.delete(recursive: true);
  });

  group('initialization', () {
    test('opens the database at the given path', () async {
      expect(storage.isInitialized, isTrue);
      expect((await storage.database).isOpen, isTrue);
      expect(storage.databasePath, p.normalize(dbPath));
      expect(await storage.databaseFile!.exists(), isTrue);
    });

    test('init returns the same instance while open', () async {
      final first = await storage.database;
      final second = await storage.init(dbPath, [UserTable()]);
      expect(identical(first, second), isTrue);
    });

    test('concurrent init calls share one open operation', () async {
      await storage.close();
      final results = await Future.wait([
        storage.init(dbPath, [UserTable()]),
        storage.init(dbPath, [UserTable()]),
        storage.database,
      ]);
      expect(identical(results[0], results[1]), isTrue);
      expect(identical(results[1], results[2]), isTrue);
    });

    test('reopens with the last configuration after close', () async {
      await users.create(_userMap(1));
      await storage.close();
      expect(storage.isInitialized, isFalse);
      expect(await users.count(), 1);
      expect(storage.isInitialized, isTrue);
    });

    test('creates tables added after the database was created', () async {
      await storage.close();
      await storage.init(dbPath, [UserTable(), NoteTable()]);
      final notes = NoteTable();
      await notes.createObject(Note(title: 'hello'));
      expect(await notes.count(), 1);
    });

    test('runs onUpgrade when the version increases', () async {
      await storage.close();
      final calls = <String>[];
      await storage.initialize(
        dbPath,
        tables: [UserTable()],
        version: 2,
        onUpgrade: (db, oldVersion, newVersion) async {
          calls.add('$oldVersion->$newVersion');
          await db.execute('ALTER TABLE users ADD COLUMN age INTEGER');
        },
      );
      expect(calls, ['1->2']);
      final columns = await storage.rawQuery('PRAGMA table_info(users)');
      expect(columns.map((c) => c['name']), contains('age'));
    });

    test('enables foreign keys when requested', () async {
      await storage.close();
      await storage.initialize(
        dbPath,
        tables: [UserTable()],
        foreignKeys: true,
      );
      final rows = await storage.rawQuery('PRAGMA foreign_keys');
      expect(rows.first.values.first, 1);
    });
  });

  group('CRUD', () {
    test('create, get, update and delete', () async {
      final id = await users.createObject(_user(1));
      expect(id, 1);

      final user = await users.get(1);
      expect(user?.name, 'Name 1');

      await users.updateObject(1, _user(1, name: 'Renamed'));
      expect((await users.get(1))?.name, 'Renamed');

      await users.delete(1);
      expect(await users.get(1), isNull);
    });

    test('get by another column', () async {
      await users.createObject(_user(1));
      final user = await users.get('name1@example.com', columnName: 'email');
      expect(user?.id, 1);
    });

    test('all is ordered by primary key', () async {
      await users.createObjects([_user(3), _user(1), _user(2)]);
      final all = await users.all();
      expect(all.map((u) => u.id), [1, 2, 3]);
    });

    test('createMany inserts in one transaction', () async {
      final ids = await users.createMany([_userMap(1), _userMap(2)]);
      expect(ids, [1, 2]);
      expect(await users.count(), 2);
    });

    test('query, where, first and count', () async {
      await users.createObjects([for (var i = 1; i <= 10; i++) _user(i)]);

      final page = await users.query(orderBy: 'id DESC', limit: 3, offset: 2);
      expect(page.map((u) => u.id), [8, 7, 6]);

      final match = await users.where({'name': 'Name 4'});
      expect(match.single.id, 4);

      final first = await users.first(where: 'id > ?', whereArgs: [5]);
      expect(first?.id, 6);

      expect(await users.count(where: 'id <= ?', whereArgs: [4]), 4);
    });

    test('updateWhere, deleteWhere and clear', () async {
      await users.createObjects([for (var i = 1; i <= 5; i++) _user(i)]);

      final updated = await users.updateWhere(
        {'name': 'Bulk'},
        where: 'id > ?',
        whereArgs: [3],
      );
      expect(updated, 2);
      expect((await users.where({'name': 'Bulk'})).length, 2);

      expect(await users.deleteWhere(where: 'id = ?', whereArgs: [1]), 1);
      expect(await users.clear(), 4);
      expect(await users.count(), 0);
    });

    test('exists', () async {
      expect(await users.exists({}), isFalse);
      await users.createObject(_user(7));
      expect(await users.exists({}), isTrue);
      expect(await users.exists({'id': 7}), isTrue);
      expect(await users.exists({'id': 8}), isFalse);
      expect(await users.exists({'id': '7'}, forceString: true), isTrue);
      expect(await users.exists({'email': null}), isFalse);
    });

    test('supports reserved words as table names', () async {
      final orders = OrderTable();
      await orders.createTable(await storage.database);
      await orders.create({'id': 1, 'total': 9.5});
      expect(await orders.count(), 1);
      await orders.dropTable();
    });

    test('transaction rolls back on error', () async {
      await expectLater(
        storage.transaction((txn) async {
          await txn.insert('users', _userMap(1));
          throw StateError('boom');
        }),
        throwsStateError,
      );
      expect(await users.count(), 0);
    });
  });

  group('backup and restore', () {
    late String backupDir;

    setUp(() => backupDir = p.join(tempDir.path, 'backup'));

    test('backup writes a copy of the database', () async {
      await users.createObject(_user(1));
      final statuses = <BackupStatus>[];

      final path = await storage.backup(
        backupDirectory: backupDir,
        onStatusChanged: statuses.add,
      );

      expect(path, p.join(backupDir, 'data.bk'));
      expect(await File(path).exists(), isTrue);
      expect(statuses.last, BackupStatus.completed);
    });

    test('restore from a plain backup', () async {
      await users.createObject(_user(1));
      final path = await storage.backup(backupDirectory: backupDir);

      await users.createObjects([_user(2), _user(3)]);
      expect(await users.count(), 3);

      final statuses = <RestoreStatus>[];
      await storage.restore(backupPath: path, onStatusChanged: statuses.add);

      expect(statuses.last, RestoreStatus.completed);
      expect(storage.isInitialized, isTrue);
      expect((await users.all()).map((u) => u.id), [1]);
    });

    test('restore from a zip archive', () async {
      await users.createObjects([_user(1), _user(2)]);
      final path = await storage.backup(
        backupDirectory: backupDir,
        archive: true,
      );
      expect(path, endsWith('data.bk.zip'));
      expect(await File(p.join(backupDir, 'data.bk')).exists(), isFalse);

      await users.clear();
      await storage.restore(backupPath: path);

      expect(await users.count(), 2);
    });

    test('restore rejects files that are not SQLite databases', () async {
      await users.createObject(_user(1));
      final bogus = File(p.join(tempDir.path, 'bogus.bk'));
      await bogus.writeAsString('not a database');

      final statuses = <RestoreStatus>[];
      await expectLater(
        storage.restore(backupPath: bogus.path, onStatusChanged: statuses.add),
        throwsException,
      );

      expect(statuses.last, RestoreStatus.failed);
      expect(await users.count(), 1, reason: 'database must be untouched');
    });

    test('restore fails for a missing backup', () async {
      await expectLater(
        storage.restore(backupPath: p.join(tempDir.path, 'missing.bk')),
        throwsException,
      );
    });
  });
}

User _user(int id, {String? name}) => User(
  id: id,
  name: name ?? 'Name $id',
  email: 'name$id@example.com',
  createdAt: DateTime(2024, 1, id),
);

Map<String, dynamic> _userMap(int id) => _user(id).toMap();

class UserTable extends BaseTable<User> {
  UserTable()
    : super(
        tableName: User.tableName,
        schema: User.schema,
        fromMap: User.fromMap,
        toMap: (user) => user.toMap(),
      );
}

class User extends BaseTableModel {
  final int? id;
  final String name;
  final String email;
  final DateTime createdAt;

  User({
    this.id,
    required this.name,
    required this.email,
    required this.createdAt,
  });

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

  static const String tableName = 'users';

  static Map<String, String> get schema => {
    'id': 'INTEGER PRIMARY KEY',
    'name': 'TEXT',
    'email': 'TEXT',
    'created_at': 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP',
  };
}

class Note extends BaseTableModel {
  final int? id;
  final String title;

  Note({this.id, required this.title});

  @override
  Map<String, dynamic> toMap() => {'id': id, 'title': title};
}

class NoteTable extends BaseTable<Note> {
  NoteTable()
    : super(
        tableName: 'notes',
        schema: {'id': 'INTEGER PRIMARY KEY', 'title': 'TEXT NOT NULL'},
        fromMap: (map) =>
            Note(id: map['id'] as int?, title: map['title'] as String),
        toMap: (note) => note.toMap(),
      );
}

class Order extends BaseTableModel {
  final int id;
  final double total;

  Order(this.id, this.total);

  @override
  Map<String, dynamic> toMap() => {'id': id, 'total': total};
}

/// `order` is an SQL keyword, so this checks identifier quoting.
class OrderTable extends BaseTable<Order> {
  OrderTable()
    : super(
        tableName: 'order',
        schema: {'id': 'INTEGER PRIMARY KEY', 'total': 'REAL'},
        fromMap: (map) =>
            Order(map['id'] as int, (map['total'] as num).toDouble()),
        toMap: (order) => order.toMap(),
      );
}
