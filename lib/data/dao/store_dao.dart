import 'package:sqflite/sqflite.dart';

import '../models/store.dart';

/// DAO untuk tabel `stores` (singleton — hanya 1 row).
class StoreDao {
  final Database db;
  StoreDao(this.db);

  static const _table = 'stores';

  Future<Store?> get() async {
    final rows = await db.query(_table, limit: 1);
    if (rows.isEmpty) return null;
    return Store.fromMap(rows.first);
  }

  Future<bool> exists() async {
    final c = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_table'),
    );
    return (c ?? 0) > 0;
  }

  Future<void> insert(Store store) async {
    await db.insert(_table, store.toMap());
  }

  Future<void> update(Store store) async {
    await db.update(
      _table,
      store.toMap(),
      where: 'id = ?',
      whereArgs: [store.id],
    );
  }

  /// Insert atau update — convenient untuk save dari onboarding.
  Future<void> upsert(Store store) async {
    await db.insert(
      _table,
      store.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
