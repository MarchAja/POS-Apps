import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/customer.dart';

final customerQueryProvider =
    NotifierProvider<CustomerQueryNotifier, String>(CustomerQueryNotifier.new);

class CustomerQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final customersProvider = FutureProvider<List<Customer>>((ref) async {
  final query = ref.watch(customerQueryProvider);
  final repo = ref.watch(customerRepositoryProvider);
  return repo.list(query: query.isEmpty ? null : query, limit: 200);
});
