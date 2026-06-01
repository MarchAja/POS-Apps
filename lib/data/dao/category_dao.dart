import 'package:sqflite/sqflite.dart';

import '../models/category.dart';

class CategoryDao {
  final Database db;
  CategoryDao(this.db);

  static const _table = 'categories';

  Future<List<Category>> findAll() async {
    final rows = await db.query(_table, orderBy: 'sort_order ASC, name ASC');
    return rows.map(Category.fromMap).toList();
  }

  Future<Category?> findById(String id) async {
    final rows =
        await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Category.fromMap(rows.first);
  }

  Future<void> insert(Category c) async {
    await db.insert(_table, c.toMap());
  }

  Future<void> update(Category c) async {
    await db.update(
      _table,
      c.toMap(),
      where: 'id = ?',
      whereArgs: [c.id],
    );
  }

  Future<void> delete(String id) async {
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> count() async {
    final c = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_table'),
    );
    return c ?? 0;
  }
}
