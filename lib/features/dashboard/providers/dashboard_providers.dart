import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/product.dart';
import '../../../data/repositories/report_repository.dart';

/// Ringkasan penjualan hari ini untuk dashboard.
final dashboardSummaryProvider = FutureProvider<SalesSummary>((ref) async {
  final repo = ref.watch(reportRepositoryProvider);
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(const Duration(days: 1));
  return repo.summary(from: from, to: to);
});

/// Top 5 produk terlaris hari ini.
final dashboardTopProductsProvider =
    FutureProvider<List<TopProduct>>((ref) async {
  final repo = ref.watch(reportRepositoryProvider);
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(const Duration(days: 1));
  return repo.topProducts(from: from, to: to, limit: 5);
});

/// Produk dengan stok rendah (max 10).
final dashboardLowStockProvider =
    FutureProvider<List<Product>>((ref) async {
  final productRepo = ref.watch(productRepositoryProvider);
  return productRepo.list(lowStock: true, limit: 10);
});
