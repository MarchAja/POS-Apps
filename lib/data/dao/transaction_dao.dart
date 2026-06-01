import 'package:sqflite/sqflite.dart';

import '../models/payment.dart';
import '../models/transaction.dart';
import '../models/transaction_item.dart';

/// Detail transaksi lengkap dengan items dan payments.
class TransactionDetail {
  final PosTransaction transaction;
  final List<TransactionItem> items;
  final List<Payment> payments;

  const TransactionDetail({
    required this.transaction,
    required this.items,
    required this.payments,
  });
}

class TransactionDao {
  final Database db;
  TransactionDao(this.db);

  // ─── Transactions ───────────────────────────────────────────────

  Future<PosTransaction?> findById(String id) async {
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PosTransaction.fromMap(rows.first);
  }

  Future<PosTransaction?> findByCode(String code) async {
    final rows = await db.query(
      'transactions',
      where: 'code = ?',
      whereArgs: [code],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PosTransaction.fromMap(rows.first);
  }

  /// Cari transaksi dengan filter.
  Future<List<PosTransaction>> find({
    DateTime? from,
    DateTime? to,
    String? status,
    String? userId,
    String? query, // filter di code
    int? limit,
    int offset = 0,
    String orderBy = 'created_at DESC',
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
    if (status != null) {
      where.add('status = ?');
      args.add(status);
    }
    if (userId != null) {
      where.add('user_id = ?');
      args.add(userId);
    }
    if (query != null && query.trim().isNotEmpty) {
      where.add('code LIKE ?');
      args.add('%${query.trim()}%');
    }
    final rows = await db.query(
      'transactions',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    return rows.map(PosTransaction.fromMap).toList();
  }

  /// Hitung jumlah transaksi pada tanggal tertentu (untuk generate code).
  Future<int> countByDate(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day).toIso8601String();
    final end =
        DateTime(day.year, day.month, day.day + 1).toIso8601String();
    final c = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM transactions WHERE created_at >= ? AND created_at < ?',
        [start, end],
      ),
    );
    return c ?? 0;
  }

  // ─── Items & Payments ───────────────────────────────────────────

  Future<List<TransactionItem>> itemsOf(String txId) async {
    final rows = await db.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [txId],
    );
    return rows.map(TransactionItem.fromMap).toList();
  }

  Future<List<Payment>> paymentsOf(String txId) async {
    final rows = await db.query(
      'payments',
      where: 'transaction_id = ?',
      whereArgs: [txId],
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<TransactionDetail?> detail(String txId) async {
    final tx = await findById(txId);
    if (tx == null) return null;
    final items = await itemsOf(txId);
    final payments = await paymentsOf(txId);
    return TransactionDetail(
      transaction: tx,
      items: items,
      payments: payments,
    );
  }

  // ─── Mutations (atomic) ─────────────────────────────────────────

  /// Insert transaksi + items + payments dalam 1 atomic transaction.
  Future<void> insertFull({
    required PosTransaction transaction,
    required List<TransactionItem> items,
    required List<Payment> payments,
  }) async {
    await db.transaction((txn) async {
      await txn.insert('transactions', transaction.toMap());
      for (final item in items) {
        await txn.insert('transaction_items', item.toMap());
      }
      for (final pay in payments) {
        await txn.insert('payments', pay.toMap());
      }
    });
  }

  /// Update header transaksi (untuk void atau hold/release).
  Future<void> updateHeader(PosTransaction tx) async {
    await db.update(
      'transactions',
      tx.toMap(),
      where: 'id = ?',
      whereArgs: [tx.id],
    );
  }
}
