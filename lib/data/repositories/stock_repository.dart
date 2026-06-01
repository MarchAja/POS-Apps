import '../../core/db/app_database.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../dao/stock_movement_dao.dart';
import '../models/stock_movement.dart';

class StockRepository {
  final AppDatabase _appDb;
  final StockMovementDao _moveDao;

  StockRepository({
    required AppDatabase appDb,
    required StockMovementDao moveDao,
  })  : _appDb = appDb,
        _moveDao = moveDao;

  Future<List<StockMovement>> historyOf(
    String productId, {
    int? limit,
    int offset = 0,
  }) =>
      _moveDao.findByProduct(productId, limit: limit, offset: offset);

  Future<List<StockMovement>> recent({
    DateTime? from,
    DateTime? to,
    int? limit,
    int offset = 0,
  }) =>
      _moveDao.find(from: from, to: to, limit: limit, offset: offset);

  /// Stok masuk (pembelian, koreksi positif).
  Future<Result<void>> stockIn({
    required String productId,
    required double qty,
    required String userId,
    String? note,
  }) =>
      _adjust(
        productId: productId,
        delta: qty,
        type: StockMovementType.in_,
        userId: userId,
        refType: 'manual',
        note: note,
      );

  /// Stok keluar (rusak, hilang, pemakaian internal).
  Future<Result<void>> stockOut({
    required String productId,
    required double qty,
    required String userId,
    String? note,
  }) =>
      _adjust(
        productId: productId,
        delta: -qty,
        type: StockMovementType.out,
        userId: userId,
        refType: 'manual',
        note: note,
      );

  /// Opname — ubah stok ke nilai pasti `actualQty`. Selisih dicatat sebagai movement.
  Future<Result<void>> opname({
    required String productId,
    required double actualQty,
    required String userId,
    String? note,
  }) async {
    try {
      await _appDb.db.transaction((txn) async {
        final rows = await txn.query(
          'products',
          columns: ['stock', 'track_stock'],
          where: 'id = ?',
          whereArgs: [productId],
          limit: 1,
        );
        if (rows.isEmpty) throw Exception('Produk tidak ditemukan');
        final tracks = (rows.first['track_stock'] as int? ?? 1) == 1;
        if (!tracks) throw Exception('Produk ini tidak melacak stok');

        final current = (rows.first['stock'] as num?)?.toDouble() ?? 0;
        final delta = actualQty - current;

        final now = DateTime.now().toIso8601String();
        await txn.update(
          'products',
          {'stock': actualQty, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [productId],
        );
        await txn.insert('stock_movements', {
          'id': IdGenerator.uuid(),
          'product_id': productId,
          'type': StockMovementType.adjust.value,
          'qty': delta,
          'ref_type': 'opname',
          'ref_id': null,
          'note': note ?? 'Stock opname',
          'created_at': now,
          'user_id': userId,
        });
      });
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure(e.toString(), cause: e, stack: st));
    }
  }

  Future<Result<void>> _adjust({
    required String productId,
    required double delta,
    required StockMovementType type,
    required String userId,
    String? refType,
    String? note,
  }) async {
    try {
      await _appDb.db.transaction((txn) async {
        final rows = await txn.query(
          'products',
          columns: ['track_stock'],
          where: 'id = ?',
          whereArgs: [productId],
          limit: 1,
        );
        if (rows.isEmpty) throw Exception('Produk tidak ditemukan');
        final tracks = (rows.first['track_stock'] as int? ?? 1) == 1;
        if (!tracks) throw Exception('Produk ini tidak melacak stok');

        final now = DateTime.now().toIso8601String();
        await txn.rawUpdate(
          'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
          [delta, now, productId],
        );
        await txn.insert('stock_movements', {
          'id': IdGenerator.uuid(),
          'product_id': productId,
          'type': type.value,
          'qty': delta.abs(),
          'ref_type': refType,
          'ref_id': null,
          'note': note,
          'created_at': now,
          'user_id': userId,
        });
      });
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure(e.toString(), cause: e, stack: st));
    }
  }
}
