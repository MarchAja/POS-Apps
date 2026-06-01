import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/product.dart';

/// Filter untuk pencarian produk.
class ProductFilter {
  final String query;
  final String? categoryId;
  final bool isActive;

  const ProductFilter({
    this.query = '',
    this.categoryId,
    this.isActive = true,
  });

  ProductFilter copyWith({
    String? query,
    String? categoryId,
    bool? isActive,
    bool clearCategory = false,
  }) =>
      ProductFilter(
        query: query ?? this.query,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        isActive: isActive ?? this.isActive,
      );

  @override
  bool operator ==(Object other) =>
      other is ProductFilter &&
      other.query == query &&
      other.categoryId == categoryId &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(query, categoryId, isActive);
}

final productFilterProvider =
    NotifierProvider<ProductFilterNotifier, ProductFilter>(
  ProductFilterNotifier.new,
);

class ProductFilterNotifier extends Notifier<ProductFilter> {
  @override
  ProductFilter build() => const ProductFilter();

  void setQuery(String q) => state = state.copyWith(query: q);
  void setCategory(String? id) =>
      state = state.copyWith(categoryId: id, clearCategory: id == null);
  void setActive(bool v) => state = state.copyWith(isActive: v);
  void reset() => state = const ProductFilter();
}

/// List produk yang sudah difilter.
final productsProvider = FutureProvider<List<Product>>((ref) async {
  final filter = ref.watch(productFilterProvider);
  final repo = ref.watch(productRepositoryProvider);
  return repo.list(
    query: filter.query.isEmpty ? null : filter.query,
    categoryId: filter.categoryId,
    isActive: filter.isActive,
    limit: 200,
  );
});

/// Lookup produk by barcode (untuk scan).
final productByBarcodeProvider =
    FutureProvider.family<Product?, String>((ref, barcode) async {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getByBarcode(barcode);
});
