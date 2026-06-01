import '../../core/db/app_database.dart';

/// Ringkasan penjualan periode tertentu.
class SalesSummary {
  final int totalRevenue; // total dari transaksi paid
  final int totalCost; // total cost dari item terjual
  final int grossProfit; // revenue - cost
  final int totalDiscount;
  final int totalTax;
  final int transactionCount;
  final int itemCount; // total qty (rounded)
  final int avgTransaction;

  const SalesSummary({
    required this.totalRevenue,
    required this.totalCost,
    required this.grossProfit,
    required this.totalDiscount,
    required this.totalTax,
    required this.transactionCount,
    required this.itemCount,
    required this.avgTransaction,
  });

  factory SalesSummary.empty() => const SalesSummary(
        totalRevenue: 0,
        totalCost: 0,
        grossProfit: 0,
        totalDiscount: 0,
        totalTax: 0,
        transactionCount: 0,
        itemCount: 0,
        avgTransaction: 0,
      );
}

/// 1 baris time-series untuk chart (mis. per hari).
class SalesPoint {
  final DateTime bucket;
  final int revenue;
  final int count;

  const SalesPoint({
    required this.bucket,
    required this.revenue,
    required this.count,
  });
}

/// Top product entry.
class TopProduct {
  final String productId;
  final String productName;
  final double qty;
  final int revenue;

  const TopProduct({
    required this.productId,
    required this.productName,
    required this.qty,
    required this.revenue,
  });
}

/// Breakdown per metode pembayaran.
class PaymentMethodSummary {
  final String method;
  final int total;
  final int count;
  const PaymentMethodSummary({
    required this.method,
    required this.total,
    required this.count,
  });
}

class ReportRepository {
  final AppDatabase _appDb;
  ReportRepository({required AppDatabase appDb}) : _appDb = appDb;

  /// Ringkasan keseluruhan untuk rentang waktu.
  Future<SalesSummary> summary({
    required DateTime from,
    required DateTime to,
    String? categoryId,
  }) async {
    final db = _appDb.db;
    final fromStr = from.toIso8601String();
    final toStr = to.toIso8601String();

    // Jika ada filter kategori, hitung dari transaction_items yang JOIN ke products
    if (categoryId != null) {
      final args = [fromStr, toStr, categoryId];
      final rows = await db.rawQuery(
        '''
        SELECT 
          COUNT(DISTINCT t.id) AS tx_count,
          COALESCE(SUM(ti.subtotal), 0) AS revenue,
          COALESCE(SUM(ti.qty), 0) AS item_qty,
          COALESCE(SUM(ti.cost * ti.qty), 0) AS total_cost,
          COALESCE(SUM(ti.discount), 0) AS total_discount
        FROM transaction_items ti
        JOIN transactions t ON t.id = ti.transaction_id
        JOIN products p ON p.id = ti.product_id
        WHERE t.status = 'paid'
          AND t.created_at >= ? AND t.created_at < ?
          AND p.category_id = ?
        ''',
        args,
      );
      final r = rows.first;
      final txCount = (r['tx_count'] as int?) ?? 0;
      final revenue = ((r['revenue'] as num?) ?? 0).toInt();
      final totalCost = ((r['total_cost'] as num?) ?? 0).toInt();
      final discount = ((r['total_discount'] as num?) ?? 0).toInt();
      final itemQty = ((r['item_qty'] as num?) ?? 0).round();
      final profit = revenue - totalCost;
      final avg = txCount > 0 ? (revenue / txCount).round() : 0;

      return SalesSummary(
        totalRevenue: revenue,
        totalCost: totalCost,
        grossProfit: profit,
        totalDiscount: discount,
        totalTax: 0,
        transactionCount: txCount,
        itemCount: itemQty,
        avgTransaction: avg,
      );
    }

    final headerRows = await db.rawQuery(
      '''
      SELECT 
        COUNT(*) AS tx_count,
        COALESCE(SUM(total), 0) AS revenue,
        COALESCE(SUM(CASE WHEN discount_type = 'percent' 
                          THEN (subtotal * discount_value / 100.0) 
                          ELSE discount_value END), 0) AS total_discount,
        COALESCE(SUM(tax_value), 0) AS total_tax
      FROM transactions
      WHERE status = 'paid'
        AND created_at >= ? AND created_at < ?
      ''',
      [fromStr, toStr],
    );

    final itemRows = await db.rawQuery(
      '''
      SELECT 
        COALESCE(SUM(qty), 0) AS item_qty,
        COALESCE(SUM(cost * qty), 0) AS total_cost
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.status = 'paid'
        AND t.created_at >= ? AND t.created_at < ?
      ''',
      [fromStr, toStr],
    );

    final h = headerRows.first;
    final i = itemRows.first;

    final txCount = (h['tx_count'] as int?) ?? 0;
    final revenue = ((h['revenue'] as num?) ?? 0).toInt();
    final discount = ((h['total_discount'] as num?) ?? 0).toInt();
    final tax = ((h['total_tax'] as num?) ?? 0).toInt();
    final itemQty = ((i['item_qty'] as num?) ?? 0).round();
    final totalCost = ((i['total_cost'] as num?) ?? 0).toInt();
    final profit = revenue - totalCost - tax;
    final avg = txCount > 0 ? (revenue / txCount).round() : 0;

    return SalesSummary(
      totalRevenue: revenue,
      totalCost: totalCost,
      grossProfit: profit,
      totalDiscount: discount,
      totalTax: tax,
      transactionCount: txCount,
      itemCount: itemQty,
      avgTransaction: avg,
    );
  }

  /// Time-series penjualan per hari (untuk chart).
  Future<List<SalesPoint>> dailySeries({
    required DateTime from,
    required DateTime to,
    String? categoryId,
  }) async {
    final fromStr = from.toIso8601String();
    final toStr = to.toIso8601String();

    if (categoryId != null) {
      final rows = await _appDb.db.rawQuery(
        '''
        SELECT
          substr(t.created_at, 1, 10) AS day,
          COALESCE(SUM(ti.subtotal), 0) AS revenue,
          COUNT(DISTINCT t.id) AS cnt
        FROM transaction_items ti
        JOIN transactions t ON t.id = ti.transaction_id
        JOIN products p ON p.id = ti.product_id
        WHERE t.status = 'paid' AND t.created_at >= ? AND t.created_at < ?
          AND p.category_id = ?
        GROUP BY day
        ORDER BY day ASC
        ''',
        [fromStr, toStr, categoryId],
      );
      return rows.map((r) {
        final day = r['day'] as String;
        return SalesPoint(
          bucket: DateTime.parse('${day}T00:00:00'),
          revenue: ((r['revenue'] as num?) ?? 0).toInt(),
          count: (r['cnt'] as int?) ?? 0,
        );
      }).toList();
    }

    final rows = await _appDb.db.rawQuery(
      '''
      SELECT
        substr(created_at, 1, 10) AS day,
        COALESCE(SUM(total), 0) AS revenue,
        COUNT(*) AS cnt
      FROM transactions
      WHERE status = 'paid' AND created_at >= ? AND created_at < ?
      GROUP BY day
      ORDER BY day ASC
      ''',
      [fromStr, toStr],
    );
    return rows.map((r) {
      final day = r['day'] as String;
      return SalesPoint(
        bucket: DateTime.parse('${day}T00:00:00'),
        revenue: ((r['revenue'] as num?) ?? 0).toInt(),
        count: (r['cnt'] as int?) ?? 0,
      );
    }).toList();
  }

  Future<List<TopProduct>> topProducts({
    required DateTime from,
    required DateTime to,
    int limit = 10,
    String? categoryId,
  }) async {
    final fromStr = from.toIso8601String();
    final toStr = to.toIso8601String();
    final catFilter = categoryId != null ? 'AND p.category_id = ?' : '';
    final args = [fromStr, toStr, ?categoryId, limit];

    final rows = await _appDb.db.rawQuery(
      '''
      SELECT 
        ti.product_id AS pid,
        ti.product_name AS pname,
        COALESCE(SUM(ti.qty), 0) AS qty,
        COALESCE(SUM(ti.subtotal), 0) AS revenue
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      WHERE t.status = 'paid' AND t.created_at >= ? AND t.created_at < ?
        $catFilter
      GROUP BY ti.product_id, ti.product_name
      ORDER BY qty DESC
      LIMIT ?
      ''',
      args,
    );
    return rows
        .map((r) => TopProduct(
              productId: (r['pid'] as String?) ?? '',
              productName: (r['pname'] as String?) ?? '',
              qty: ((r['qty'] as num?) ?? 0).toDouble(),
              revenue: ((r['revenue'] as num?) ?? 0).toInt(),
            ))
        .toList();
  }

  Future<List<PaymentMethodSummary>> paymentMethodBreakdown({
    required DateTime from,
    required DateTime to,
    String? categoryId,
  }) async {
    // Filter kategori tidak relevan untuk breakdown metode pembayaran
    // karena 1 transaksi bisa punya item dari berbagai kategori.
    // Jika categoryId diberikan, filter transaksi yang MENGANDUNG item dari kategori tsb.
    final fromStr = from.toIso8601String();
    final toStr = to.toIso8601String();

    if (categoryId != null) {
      final rows = await _appDb.db.rawQuery(
        '''
        SELECT 
          p.method AS method,
          COALESCE(SUM(p.amount), 0) AS total,
          COUNT(DISTINCT p.transaction_id) AS cnt
        FROM payments p
        JOIN transactions t ON t.id = p.transaction_id
        WHERE t.status = 'paid' AND t.created_at >= ? AND t.created_at < ?
          AND t.id IN (
            SELECT DISTINCT ti.transaction_id FROM transaction_items ti
            JOIN products pr ON pr.id = ti.product_id
            WHERE pr.category_id = ?
          )
        GROUP BY p.method
        ORDER BY total DESC
        ''',
        [fromStr, toStr, categoryId],
      );
      return rows
          .map((r) => PaymentMethodSummary(
                method: (r['method'] as String?) ?? 'cash',
                total: ((r['total'] as num?) ?? 0).toInt(),
                count: (r['cnt'] as int?) ?? 0,
              ))
          .toList();
    }

    final rows = await _appDb.db.rawQuery(
      '''
      SELECT 
        p.method AS method,
        COALESCE(SUM(p.amount), 0) AS total,
        COUNT(DISTINCT p.transaction_id) AS cnt
      FROM payments p
      JOIN transactions t ON t.id = p.transaction_id
      WHERE t.status = 'paid' AND t.created_at >= ? AND t.created_at < ?
      GROUP BY p.method
      ORDER BY total DESC
      ''',
      [fromStr, toStr],
    );
    return rows
        .map((r) => PaymentMethodSummary(
              method: (r['method'] as String?) ?? 'cash',
              total: ((r['total'] as num?) ?? 0).toInt(),
              count: (r['cnt'] as int?) ?? 0,
            ))
        .toList();
  }
}
