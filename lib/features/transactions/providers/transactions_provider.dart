import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/transaction.dart';

class TxFilter {
  final DateTime? from;
  final DateTime? to;
  final String? status; // 'paid' | 'open' | 'void' | null=all
  final String query; // filter by code

  const TxFilter({this.from, this.to, this.status, this.query = ''});

  TxFilter copyWith({
    DateTime? from,
    DateTime? to,
    String? status,
    String? query,
    bool clearFromTo = false,
    bool clearStatus = false,
  }) =>
      TxFilter(
        from: clearFromTo ? null : (from ?? this.from),
        to: clearFromTo ? null : (to ?? this.to),
        status: clearStatus ? null : (status ?? this.status),
        query: query ?? this.query,
      );
}

final txFilterProvider = NotifierProvider<TxFilterNotifier, TxFilter>(
  TxFilterNotifier.new,
);

class TxFilterNotifier extends Notifier<TxFilter> {
  @override
  TxFilter build() {
    // Default: hari ini
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final to = from.add(const Duration(days: 1));
    return TxFilter(from: from, to: to);
  }

  void setRange(DateTime? from, DateTime? to) {
    state = state.copyWith(from: from, to: to);
  }

  void setStatus(String? s) {
    state = state.copyWith(status: s, clearStatus: s == null);
  }

  void setQuery(String q) => state = state.copyWith(query: q);

  void today() {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    state = state.copyWith(
      from: from,
      to: from.add(const Duration(days: 1)),
    );
  }

  void week() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    state = state.copyWith(
      from: today.subtract(const Duration(days: 6)),
      to: today.add(const Duration(days: 1)),
    );
  }

  void month() {
    final now = DateTime.now();
    state = state.copyWith(
      from: DateTime(now.year, now.month, 1),
      to: DateTime(now.year, now.month + 1, 1),
    );
  }

  void all() {
    state = state.copyWith(clearFromTo: true);
  }
}

final transactionsProvider =
    FutureProvider<List<PosTransaction>>((ref) async {
  final filter = ref.watch(txFilterProvider);
  final repo = ref.watch(transactionRepositoryProvider);
  return repo.list(
    from: filter.from,
    to: filter.to,
    status: filter.status,
    query: filter.query.isEmpty ? null : filter.query,
    limit: 200,
  );
});
