import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/transaction.dart';

/// Daftar transaksi pending (status=open) — dipakai mode resto.
final pendingOrdersProvider = FutureProvider<List<PosTransaction>>((ref) async {
  final repo = ref.watch(transactionRepositoryProvider);
  return repo.list(status: 'open', limit: 100);
});
