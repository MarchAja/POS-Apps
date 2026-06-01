import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/repositories/report_repository.dart';

/// Ringkasan singkat untuk hari ini — dipakai di banner POS dan dashboard.
class QuickSummary {
  final SalesSummary today;
  final int lowStockCount;

  const QuickSummary({
    required this.today,
    required this.lowStockCount,
  });
}

/// Provider summary cepat hari ini (revenue, tx, low stock).
/// Auto-refresh saat di-invalidate.
final quickSummaryProvider = FutureProvider<QuickSummary>((ref) async {
  final reportRepo = ref.watch(reportRepositoryProvider);
  final productRepo = ref.watch(productRepositoryProvider);

  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day);
  final to = from.add(const Duration(days: 1));

  final today = await reportRepo.summary(from: from, to: to);
  final lowStock = await productRepo.list(lowStock: true, limit: 100);

  return QuickSummary(
    today: today,
    lowStockCount: lowStock.length,
  );
});
