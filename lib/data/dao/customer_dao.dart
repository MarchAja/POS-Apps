import 'package:sqflite/sqflite.dart';

import '../models/customer.dart';

class CustomerDao {
  final Database db;
  CustomerDao(this.db);

  static const _table = 'customers';

  Future<List<Customer>> find({String? query, int? limit, int offset = 0}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (query != null && query.trim().isNotEmpty) {
      where.add('(name LIKE ? OR phone LIKE ?)');
      args
        ..add('%${query.trim()}%')
        ..add('%${query.trim()}%');
    }
    final rows = await db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'name ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(Customer.fromMap).toList();
  }

  Future<Customer?> findById(String id) async {
    final rows =
        await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  Future<int> count() async {
    final c = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_table'),
    );
    return c ?? 0;
  }

  Future<void> insert(Customer c) async {
    await db.insert(_table, c.toMap());
  }

  Future<void> update(Customer c) async {
    await db.update(_table, c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  Future<void> delete(String id) async {
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }
}
