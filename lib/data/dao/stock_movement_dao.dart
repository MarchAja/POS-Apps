import 'package:sqflite/sqflite.dart';

import '../models/stock_movement.dart';

class StockMovementDao {
  final Database db;
  StockMovementDao(this.db);

  static const _table = 'stock_movements';

  Future<List<StockMovement>> findByProduct(
    String productId, {
    int? limit,
    int offset = 0,
  }) async {
    final rows = await db.query(
      _table,
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<List<StockMovement>> find({
    DateTime? from,
    DateTime? to,
    String? type,
    int? limit,
    int offset = 0,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (from != null) {
      where.add('created_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('created_at < ?');
      args.add(to.toIso8601String());
    }
    if (type != null) {
      where.add('type = ?');
      args.add(type);
    }
    final rows = await db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  /// Insert dalam transaction context (dipanggil dari TransactionRepository).
  Future<void> insertInTxn(Transaction txn, StockMovement m) async {
    await txn.insert(_table, m.toMap());
  }

  Future<void> insert(StockMovement m) async {
    await db.insert(_table, m.toMap());
  }
}
