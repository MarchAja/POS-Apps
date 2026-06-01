import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/id_generator.dart';
import '../../../data/models/product.dart';
import '../../../data/models/transaction.dart';
import '../../../data/models/transaction_item.dart';

/// State keranjang belanja di POS.
class CartState {
  final List<TransactionItem> items;
  final int discountValue; // 0 jika tidak ada
  final DiscountType discountType;
  final double taxPercent;
  final String? customerId;
  final String? customerName;
  final String? tableNo;
  final String? note;

  const CartState({
    this.items = const [],
    this.discountValue = 0,
    this.discountType = DiscountType.amount,
    this.taxPercent = 0,
    this.customerId,
    this.customerName,
    this.tableNo,
    this.note,
  });

  CartState copyWith({
    List<TransactionItem>? items,
    int? discountValue,
    DiscountType? discountType,
    double? taxPercent,
    String? customerId,
    String? customerName,
    String? tableNo,
    String? note,
  }) =>
      CartState(
        items: items ?? this.items,
        discountValue: discountValue ?? this.discountValue,
        discountType: discountType ?? this.discountType,
        taxPercent: taxPercent ?? this.taxPercent,
        customerId: customerId ?? this.customerId,
        customerName: customerName ?? this.customerName,
        tableNo: tableNo ?? this.tableNo,
        note: note ?? this.note,
      );

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;
  int get itemCount => items.fold(0, (s, it) => s + it.qty.round());
  int get distinctItemCount => items.length;

  int get subtotal => items.fold(0, (s, it) => s + it.subtotal);

  int get discountAmount {
    if (discountType == DiscountType.percent) {
      return (subtotal * discountValue / 100).round().clamp(0, subtotal);
    }
    return discountValue.clamp(0, subtotal);
  }

  int get afterDiscount => subtotal - discountAmount;
  int get taxAmount => (afterDiscount * taxPercent / 100).round();
  int get total => afterDiscount + taxAmount;
}

class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  /// Tambah produk ke cart, atau increment qty kalau sudah ada.
  void addProduct(Product product, {double qty = 1}) {
    final existingIdx = state.items.indexWhere(
      (it) => it.productId == product.id && (it.note?.isEmpty ?? true),
    );
    final updated = [...state.items];
    if (existingIdx != -1) {
      final old = updated[existingIdx];
      final newQty = old.qty + qty;
      final newSubtotal = TransactionItem.calculateSubtotal(
        qty: newQty,
        price: old.price,
        discount: old.discount,
      );
      updated[existingIdx] = old.copyWith(qty: newQty, subtotal: newSubtotal);
    } else {
      final subtotal = TransactionItem.calculateSubtotal(
        qty: qty,
        price: product.price,
        discount: 0,
      );
      updated.add(TransactionItem(
        id: IdGenerator.uuid(),
        transactionId: '', // diisi nanti saat checkout
        productId: product.id,
        productName: product.name,
        qty: qty,
        price: product.price,
        cost: product.cost,
        discount: 0,
        subtotal: subtotal,
      ));
    }
    state = state.copyWith(items: updated);
  }

  /// Update qty item di index tertentu.
  void updateQty(int index, double qty) {
    if (index < 0 || index >= state.items.length) return;
    if (qty <= 0) {
      removeAt(index);
      return;
    }
    final old = state.items[index];
    final subtotal = TransactionItem.calculateSubtotal(
      qty: qty,
      price: old.price,
      discount: old.discount,
    );
    final updated = [...state.items];
    updated[index] = old.copyWith(qty: qty, subtotal: subtotal);
    state = state.copyWith(items: updated);
  }

  /// Atur diskon item.
  void setItemDiscount(int index, int discount) {
    if (index < 0 || index >= state.items.length) return;
    final old = state.items[index];
    final subtotal = TransactionItem.calculateSubtotal(
      qty: old.qty,
      price: old.price,
      discount: discount,
    );
    final updated = [...state.items];
    updated[index] = old.copyWith(discount: discount, subtotal: subtotal);
    state = state.copyWith(items: updated);
  }

  /// Atur catatan item.
  void setItemNote(int index, String? note) {
    if (index < 0 || index >= state.items.length) return;
    final updated = [...state.items];
    updated[index] = updated[index].copyWith(note: note);
    state = state.copyWith(items: updated);
  }

  void removeAt(int index) {
    if (index < 0 || index >= state.items.length) return;
    final updated = [...state.items]..removeAt(index);
    state = state.copyWith(items: updated);
  }

  /// Set diskon transaksi (nominal atau %).
  void setDiscount({required int value, required DiscountType type}) {
    state = state.copyWith(discountValue: value, discountType: type);
  }

  void setTax(double percent) {
    state = state.copyWith(taxPercent: percent);
  }

  void setCustomer({String? id, String? name}) {
    state = state.copyWith(customerId: id, customerName: name);
  }

  void setTable(String? tableNo) {
    state = state.copyWith(tableNo: tableNo);
  }

  void setNote(String? note) {
    state = state.copyWith(note: note);
  }

  /// Kosongkan cart (setelah checkout sukses atau cancel).
  void clear() {
    state = const CartState();
  }

  /// Load items dari pending transaction yang di-resume.
  /// Replace items yang ada saat ini.
  void loadItems(List<TransactionItem> items) {
    final cleaned = items
        .map((it) => TransactionItem(
              id: IdGenerator.uuid(),
              transactionId: '', // reset
              productId: it.productId,
              productName: it.productName,
              qty: it.qty,
              price: it.price,
              cost: it.cost,
              discount: it.discount,
              note: it.note,
              subtotal: it.subtotal,
            ))
        .toList();
    state = state.copyWith(items: cleaned);
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(
  CartNotifier.new,
);
