import 'package:sqflite/sqflite.dart';

import '../models/user.dart';

class UserDao {
  final Database db;
  UserDao(this.db);

  static const _table = 'users';

  Future<List<User>> findAll({bool activeOnly = false}) async {
    final rows = await db.query(
      _table,
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'name',
    );
    return rows.map(User.fromMap).toList();
  }

  Future<User?> findById(String id) async {
    final rows =
        await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return User.fromMap(rows.first);
  }

  Future<List<User>> findByName(String name) async {
    final rows = await db.query(
      _table,
      where: 'name = ? AND is_active = 1',
      whereArgs: [name],
    );
    return rows.map(User.fromMap).toList();
  }

  Future<bool> hasAnyAdmin() async {
    final rows = await db.query(
      _table,
      where: "role = 'admin' AND is_active = 1",
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> count() async {
    final c = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_table WHERE is_active = 1'),
    );
    return c ?? 0;
  }

  Future<void> insert(User user) async {
    await db.insert(_table, user.toMap());
  }

  Future<void> update(User user) async {
    await db.update(
      _table,
      user.toMap(),
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<void> updateLastLogin(String userId, DateTime when) async {
    await db.update(
      _table,
      {'last_login_at': when.toIso8601String()},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<void> deactivate(String id) async {
    await db.update(
      _table,
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
