import 'package:sqflite/sqflite.dart';

import '../models/product.dart';

class ProductDao {
  final Database db;
  ProductDao(this.db);

  static const _table = 'products';

  /// Cari produk dengan filter optional.
  ///
  /// `query` cocok di name (LIKE %q%) atau exact match di barcode.
  Future<List<Product>> find({
    String? query,
    String? categoryId,
    bool? isActive,
    bool? lowStock,
    int? limit,
    int offset = 0,
    String orderBy = 'name ASC',
  }) async {
    final where = <String>[];
    final args = <Object?>[];

    if (query != null && query.trim().isNotEmpty) {
      where.add('(name LIKE ? OR barcode = ?)');
      args
        ..add('%${query.trim()}%')
        ..add(query.trim());
    }
    if (categoryId != null) {
      where.add('category_id = ?');
      args.add(categoryId);
    }
    if (isActive != null) {
      where.add('is_active = ?');
      args.add(isActive ? 1 : 0);
    }
    if (lowStock == true) {
      where.add('track_stock = 1 AND stock <= min_stock');
    }

    final rows = await db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> findById(String id) async {
    final rows =
        await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  Future<Product?> findByBarcode(String barcode) async {
    final rows = await db.query(
      _table,
      where: 'barcode = ? AND is_active = 1',
      whereArgs: [barcode],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  Future<int> count({bool? isActive}) async {
    final where = isActive != null ? 'WHERE is_active = ?' : '';
    final args = isActive != null ? [isActive ? 1 : 0] : null;
    final c = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_table $where', args),
    );
    return c ?? 0;
  }

  Future<void> insert(Product p) async {
    await db.insert(_table, p.toMap());
  }

  Future<void> update(Product p) async {
    await db.update(
      _table,
      p.toMap(),
      where: 'id = ?',
      whereArgs: [p.id],
    );
  }

  /// Soft delete via is_active=0 untuk jaga riwayat.
  Future<void> softDelete(String id) async {
    await db.update(
      _table,
      {'is_active': 0, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Update stok produk (low-level, dipanggil dari StockRepository).
  /// `delta` positif = tambah, negatif = kurangi.
  Future<void> adjustStock(
    Transaction txn,
    String productId,
    double delta,
  ) async {
    await txn.rawUpdate(
      'UPDATE $_table SET stock = stock + ?, updated_at = ? WHERE id = ?',
      [delta, DateTime.now().toIso8601String(), productId],
    );
  }
}
