import '../../core/db/app_database.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/id_generator.dart';
import '../dao/transaction_dao.dart';
import '../models/payment.dart';
import '../models/stock_movement.dart';
import '../models/transaction.dart';
import '../models/transaction_item.dart';

/// Draft transaksi sebelum disimpan (cart state).
class TransactionDraft {
  final String userId;
  final String? customerId;
  final String? tableNo;
  final List<TransactionItem> items;
  final int discountValue;
  final DiscountType discountType;
  final double taxPercent;
  final List<Payment> payments;
  final String? note;

  const TransactionDraft({
    required this.userId,
    this.customerId,
    this.tableNo,
    required this.items,
    this.discountValue = 0,
    this.discountType = DiscountType.amount,
    this.taxPercent = 0,
    required this.payments,
    this.note,
  });
}

class TransactionRepository {
  final TransactionDao _txDao;
  final AppDatabase _appDb;

  TransactionRepository({
    required TransactionDao txDao,
    required AppDatabase appDb,
  })  : _txDao = txDao,
        _appDb = appDb;

  Future<TransactionDetail?> getDetail(String txId) => _txDao.detail(txId);

  Future<List<PosTransaction>> list({
    DateTime? from,
    DateTime? to,
    String? status,
    String? userId,
    String? query,
    int? limit,
    int offset = 0,
  }) =>
      _txDao.find(
        from: from,
        to: to,
        status: status,
        userId: userId,
        query: query,
        limit: limit,
        offset: offset,
      );

  /// Tahan transaksi (mode resto/warung) — simpan dengan status `open`,
  /// belum kurangi stok. Stok baru dikurangi saat resume → checkout.
  Future<Result<PosTransaction>> holdTransaction(TransactionDraft draft) async {
    if (draft.items.isEmpty) {
      return const Err(ValidationFailure('Keranjang kosong'));
    }
    final subtotal = draft.items.fold<int>(0, (s, it) => s + it.subtotal);
    int discount = draft.discountValue;
    if (draft.discountType == DiscountType.percent) {
      discount = (subtotal * draft.discountValue / 100).round();
    }
    if (discount > subtotal) discount = subtotal;
    final afterDiscount = subtotal - discount;
    final taxValue = (afterDiscount * draft.taxPercent / 100).round();
    final total = afterDiscount + taxValue;

    final now = DateTime.now();
    final seq = await _txDao.countByDate(now);
    final code = IdGenerator.transactionCode(now, seq + 1);
    final txId = IdGenerator.uuid();

    final tx = PosTransaction(
      id: txId,
      code: code,
      userId: draft.userId,
      customerId: draft.customerId,
      tableNo: draft.tableNo,
      subtotal: subtotal,
      discountValue: draft.discountValue,
      discountType: draft.discountType,
      taxValue: taxValue,
      total: total,
      paid: 0,
      change: 0,
      status: TxStatus.open,
      note: draft.note,
      createdAt: now,
    );

    final items = draft.items
        .map((it) => TransactionItem(
              id: IdGenerator.uuid(),
              transactionId: txId,
              productId: it.productId,
              productName: it.productName,
              qty: it.qty,
              price: it.price,
              cost: it.cost,
              discount: it.discount,
              note: it.note,
              subtotal: it.subtotal,
            ))
        .toList();

    try {
      await _appDb.db.transaction((txn) async {
        await txn.insert('transactions', tx.toMap());
        for (final it in items) {
          await txn.insert('transaction_items', it.toMap());
        }
      });
      return Ok(tx);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal menahan transaksi',
        cause: e,
        stack: st,
      ));
    }
  }

  /// Hapus transaksi pending dari DB (dipanggil saat user resume tx,
  /// atau cancel tx tertahan).
  Future<Result<void>> deletePendingTransaction(String txId) async {
    try {
      await _appDb.db.transaction((txn) async {
        final rows = await txn.query(
          'transactions',
          columns: ['status'],
          where: 'id = ?',
          whereArgs: [txId],
          limit: 1,
        );
        if (rows.isEmpty) {
          throw Exception('Transaksi tidak ditemukan');
        }
        final status = rows.first['status'] as String?;
        if (status != 'open') {
          throw Exception('Hanya transaksi pending yang bisa dihapus');
        }
        // Cascade akan hapus items
        await txn.delete('transactions', where: 'id = ?', whereArgs: [txId]);
      });
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure(e.toString(), cause: e, stack: st));
    }
  }

  /// Checkout — simpan transaksi paid dengan items, payments, dan
  /// kurangi stok produk secara ATOMIK dalam satu DB transaction.
  Future<Result<PosTransaction>> checkout(TransactionDraft draft) async {
    if (draft.items.isEmpty) {
      return const Err(ValidationFailure('Keranjang kosong'));
    }

    // ─── Hitung total ───────────────────────────────────────────
    final subtotal = draft.items.fold<int>(0, (s, it) => s + it.subtotal);
    int discount = draft.discountValue;
    if (draft.discountType == DiscountType.percent) {
      discount = (subtotal * draft.discountValue / 100).round();
    }
    if (discount > subtotal) discount = subtotal;
    final afterDiscount = subtotal - discount;
    final taxValue = (afterDiscount * draft.taxPercent / 100).round();
    final total = afterDiscount + taxValue;

    final paid = draft.payments.fold<int>(0, (s, p) => s + p.amount);
    if (paid < total) {
      return Err(ValidationFailure(
        'Pembayaran kurang dari total (kurang Rp ${total - paid})',
      ));
    }
    final change = paid - total;

    // ─── Generate transaction code (TRX-yyyymmdd-NNNN) ──────────
    final now = DateTime.now();
    final seq = await _txDao.countByDate(now);
    final code = IdGenerator.transactionCode(now, seq + 1);
    final txId = IdGenerator.uuid();

    final tx = PosTransaction(
      id: txId,
      code: code,
      userId: draft.userId,
      customerId: draft.customerId,
      tableNo: draft.tableNo,
      subtotal: subtotal,
      discountValue: draft.discountValue,
      discountType: draft.discountType,
      taxValue: taxValue,
      total: total,
      paid: paid,
      change: change,
      status: TxStatus.paid,
      note: draft.note,
      createdAt: now,
      paidAt: now,
    );

    // Item dengan transaction_id terisi
    final items = draft.items
        .map((it) => TransactionItem(
              id: IdGenerator.uuid(),
              transactionId: txId,
              productId: it.productId,
              productName: it.productName,
              qty: it.qty,
              price: it.price,
              cost: it.cost,
              discount: it.discount,
              note: it.note,
              subtotal: it.subtotal,
            ))
        .toList();

    // Payment dengan transaction_id terisi
    final payments = draft.payments
        .map((p) => Payment(
              id: IdGenerator.uuid(),
              transactionId: txId,
              method: p.method,
              amount: p.amount,
              refNo: p.refNo,
              paidAt: now,
            ))
        .toList();

    try {
      await _appDb.db.transaction((txn) async {
        // 1. Insert transaction
        await txn.insert('transactions', tx.toMap());
        // 2. Insert items
        for (final it in items) {
          await txn.insert('transaction_items', it.toMap());
        }
        // 3. Insert payments
        for (final p in payments) {
          await txn.insert('payments', p.toMap());
        }
        // 4. Kurangi stok produk yang track_stock=1 + insert movement
        for (final it in items) {
          if (it.productId == null) continue;
          // Cek track_stock product
          final product = await txn.query(
            'products',
            columns: ['track_stock'],
            where: 'id = ?',
            whereArgs: [it.productId],
            limit: 1,
          );
          if (product.isEmpty) continue;
          final tracks = (product.first['track_stock'] as int? ?? 1) == 1;
          if (!tracks) continue;
          await txn.rawUpdate(
            'UPDATE products SET stock = stock - ?, updated_at = ? WHERE id = ?',
            [it.qty, now.toIso8601String(), it.productId],
          );
          await txn.insert('stock_movements', {
            'id': IdGenerator.uuid(),
            'product_id': it.productId,
            'type': StockMovementType.out.value,
            'qty': it.qty,
            'ref_type': 'transaction',
            'ref_id': txId,
            'note': 'Penjualan ${tx.code}',
            'created_at': now.toIso8601String(),
            'user_id': draft.userId,
          });
        }
      });
      return Ok(tx);
    } catch (e, st) {
      return Err(DatabaseFailure(
        'Gagal menyimpan transaksi',
        cause: e,
        stack: st,
      ));
    }
  }

  /// Void transaksi — kembalikan stok jika status semula `paid`.
  Future<Result<void>> voidTransaction({
    required String txId,
    required String voidedBy,
    String? reason,
  }) async {
    try {
      await _appDb.db.transaction((txn) async {
        final rows = await txn.query(
          'transactions',
          where: 'id = ?',
          whereArgs: [txId],
          limit: 1,
        );
        if (rows.isEmpty) throw Exception('Transaksi tidak ditemukan');
        final tx = PosTransaction.fromMap(rows.first);
        if (tx.status == TxStatus.void_) {
          throw Exception('Transaksi sudah di-void sebelumnya');
        }

        // Kembalikan stok dari items (kalau status awalnya paid)
        if (tx.status == TxStatus.paid) {
          final items = await txn.query(
            'transaction_items',
            where: 'transaction_id = ?',
            whereArgs: [txId],
          );
          final now = DateTime.now();
          for (final m in items) {
            final productId = m['product_id'] as String?;
            final qty = (m['qty'] as num?)?.toDouble() ?? 0;
            if (productId == null) continue;

            final p = await txn.query(
              'products',
              columns: ['track_stock'],
              where: 'id = ?',
              whereArgs: [productId],
              limit: 1,
            );
            if (p.isEmpty) continue;
            final tracks = (p.first['track_stock'] as int? ?? 1) == 1;
            if (!tracks) continue;

            await txn.rawUpdate(
              'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
              [qty, now.toIso8601String(), productId],
            );
            await txn.insert('stock_movements', {
              'id': IdGenerator.uuid(),
              'product_id': productId,
              'type': StockMovementType.in_.value,
              'qty': qty,
              'ref_type': 'transaction_void',
              'ref_id': txId,
              'note': 'Void ${tx.code}${reason != null ? ' — $reason' : ''}',
              'created_at': now.toIso8601String(),
              'user_id': voidedBy,
            });
          }
        }

        // Update header
        // Build update map. `note` di-set hanya bila reason terisi.
        final updateMap = <String, Object?>{
          'status': TxStatus.void_.value,
          'voided_at': DateTime.now().toIso8601String(),
          'voided_by': voidedBy,
        };
        if (reason != null) updateMap['note'] = reason;
        await txn.update(
          'transactions',
          updateMap,
          where: 'id = ?',
          whereArgs: [txId],
        );
      });
      return const Ok(null);
    } catch (e, st) {
      return Err(DatabaseFailure(
        e.toString(),
        cause: e,
        stack: st,
      ));
    }
  }
}
