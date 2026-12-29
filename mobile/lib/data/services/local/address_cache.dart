import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../domain/models/address.dart';

/// Local copy of the address book, so it can be read without a network connection.
abstract interface class AddressCache {
  Future<List<Address>> read(String userId);

  /// Replaces everything stored for [userId].
  Future<void> replace(String userId, List<Address> addresses);

  Future<void> clear();
}

/// [AddressCache] in SQLite (package sqflite). The database file is private to the app.
class SqliteAddressCache implements AddressCache {
  SqliteAddressCache({this._factory, this._path});

  static const _table = 'addresses';

  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _database;

  /// Opened once, on first use.
  Future<Database> get _db => _database ??= _open();

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    return factory.openDatabase(
      _path ?? p.join(await factory.getDatabasesPath(), 'nova.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) => db.execute('''
          CREATE TABLE $_table (
            id             INTEGER PRIMARY KEY,
            user_id        TEXT    NOT NULL,
            position       INTEGER NOT NULL,
            label          TEXT,
            recipient_name  TEXT   NOT NULL,
            recipient_phone TEXT   NOT NULL,
            province       TEXT    NOT NULL,
            ward           TEXT    NOT NULL,
            address_line   TEXT    NOT NULL,
            is_default     INTEGER NOT NULL
          )'''),
      ),
    );
  }

  @override
  Future<List<Address>> read(String userId) async {
    final db = await _db;
    // whereArgs, never string concatenation: values cannot change the SQL (no injection).
    final rows = await db.query(_table, where: 'user_id = ?', whereArgs: [userId], orderBy: 'position');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> replace(String userId, List<Address> addresses) async {
    final db = await _db;
    // One transaction: a reader sees the old list or the new one, never half of each.
    await db.transaction((txn) async {
      await txn.delete(_table, where: 'user_id = ?', whereArgs: [userId]);
      for (final (position, address) in addresses.indexed) {
        await txn.insert(_table, _toRow(userId, position, address), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  @override
  Future<void> clear() async => (await _db).delete(_table);

  Future<void> close() async => (await _database)?.close();

  static Map<String, Object?> _toRow(String userId, int position, Address address) => {
        'id': address.id,
        'user_id': userId,
        'position': position,
        'label': address.details.label,
        'recipient_name': address.details.recipientName,
        'recipient_phone': address.details.recipientPhone,
        'province': address.details.province,
        'ward': address.details.ward,
        'address_line': address.details.addressLine,
        'is_default': address.isDefault ? 1 : 0, // SQLite has no boolean type
      };

  static Address _fromRow(Map<String, Object?> row) => Address(
        id: row['id'] as int,
        isDefault: row['is_default'] == 1,
        details: AddressDraft(
          label: row['label'] as String?,
          recipientName: row['recipient_name'] as String,
          recipientPhone: row['recipient_phone'] as String,
          province: row['province'] as String,
          ward: row['ward'] as String,
          addressLine: row['address_line'] as String,
        ),
      );
}

/// Used on the web, where sqflite is not available: works, but forgets everything on reload.
class InMemoryAddressCache implements AddressCache {
  final Map<String, List<Address>> _byUser = {};

  @override
  Future<List<Address>> read(String userId) async => List.of(_byUser[userId] ?? const []);

  @override
  Future<void> replace(String userId, List<Address> addresses) async => _byUser[userId] = List.of(addresses);

  @override
  Future<void> clear() async => _byUser.clear();
}
