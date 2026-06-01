import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/product.dart';
import '../../../data/models/stock_movement.dart';

/// Produk dengan stok rendah (di bawah min_stock).
final lowStockProductsProvider = FutureProvider<List<Product>>((ref) async {
  final repo = ref.watch(productRepositoryProvider);
  return repo.list(lowStock: true, limit: 200);
});

/// Riwayat movement per produk (untuk halaman detail produk).
final productStockHistoryProvider =
    FutureProvider.family<List<StockMovement>, String>((ref, productId) async {
  final repo = ref.watch(stockRepositoryProvider);
  return repo.historyOf(productId, limit: 100);
});

/// Riwayat movement keseluruhan (recent).
final recentStockMovementsProvider =
    FutureProvider<List<StockMovement>>((ref) async {
  final repo = ref.watch(stockRepositoryProvider);
  return repo.recent(limit: 100);
});
