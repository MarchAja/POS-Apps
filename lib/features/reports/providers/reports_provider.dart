import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/repositories/report_repository.dart';

/// Range tanggal untuk laporan.
class ReportRange {
  final DateTime from;
  final DateTime to; // exclusive (tanggal berikutnya jam 00:00)

  const ReportRange({required this.from, required this.to});

  factory ReportRange.today() {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    return ReportRange(from: from, to: from.add(const Duration(days: 1)));
  }

  factory ReportRange.week() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return ReportRange(
      from: today.subtract(const Duration(days: 6)),
      to: today.add(const Duration(days: 1)),
    );
  }

  factory ReportRange.month() {
    final now = DateTime.now();
    return ReportRange(
      from: DateTime(now.year, now.month, 1),
      to: DateTime(now.year, now.month + 1, 1),
    );
  }
}

final reportRangeProvider =
    NotifierProvider<ReportRangeNotifier, ReportRange>(
  ReportRangeNotifier.new,
);

class ReportRangeNotifier extends Notifier<ReportRange> {
  @override
  ReportRange build() => ReportRange.today();

  void setToday() => state = ReportRange.today();
  void setWeek() => state = ReportRange.week();
  void setMonth() => state = ReportRange.month();
  void setCustom(DateTime from, DateTime to) =>
      state = ReportRange(from: from, to: to);
}

/// Filter kategori untuk laporan. null = semua kategori.
final reportCategoryFilterProvider =
    NotifierProvider<ReportCategoryNotifier, String?>(
  ReportCategoryNotifier.new,
);

class ReportCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? categoryId) => state = categoryId;
}

final reportSummaryProvider = FutureProvider<SalesSummary>((ref) async {
  final range = ref.watch(reportRangeProvider);
  final categoryId = ref.watch(reportCategoryFilterProvider);
  final repo = ref.watch(reportRepositoryProvider);
  return repo.summary(from: range.from, to: range.to, categoryId: categoryId);
});

final reportDailySeriesProvider =
    FutureProvider<List<SalesPoint>>((ref) async {
  final range = ref.watch(reportRangeProvider);
  final categoryId = ref.watch(reportCategoryFilterProvider);
  final repo = ref.watch(reportRepositoryProvider);
  return repo.dailySeries(from: range.from, to: range.to, categoryId: categoryId);
});

final reportTopProductsProvider =
    FutureProvider<List<TopProduct>>((ref) async {
  final range = ref.watch(reportRangeProvider);
  final categoryId = ref.watch(reportCategoryFilterProvider);
  final repo = ref.watch(reportRepositoryProvider);
  return repo.topProducts(from: range.from, to: range.to, limit: 10, categoryId: categoryId);
});

final reportPaymentMethodsProvider =
    FutureProvider<List<PaymentMethodSummary>>((ref) async {
  final range = ref.watch(reportRangeProvider);
  final categoryId = ref.watch(reportCategoryFilterProvider);
  final repo = ref.watch(reportRepositoryProvider);
  return repo.paymentMethodBreakdown(from: range.from, to: range.to, categoryId: categoryId);
});
