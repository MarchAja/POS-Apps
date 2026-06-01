import 'package:equatable/equatable.dart';

/// Baris item dalam transaksi (snapshot harga & nama produk).
class TransactionItem extends Equatable {
  final String id;
  final String transactionId;
  final String? productId;
  final String productName;
  final double qty;
  final int price;
  final int cost;
  final int discount;
  final String? note;
  final int subtotal;

  const TransactionItem({
    required this.id,
    required this.transactionId,
    this.productId,
    required this.productName,
    this.qty = 1,
    this.price = 0,
    this.cost = 0,
    this.discount = 0,
    this.note,
    this.subtotal = 0,
  });

  /// Subtotal otomatis: qty × price − discount (clamped ke ≥ 0).
  static int calculateSubtotal({
    required double qty,
    required int price,
    required int discount,
  }) {
    final raw = (qty * price).round() - discount;
    return raw < 0 ? 0 : raw;
  }

  TransactionItem copyWith({
    double? qty,
    int? price,
    int? discount,
    String? note,
    int? subtotal,
  }) =>
      TransactionItem(
        id: id,
        transactionId: transactionId,
        productId: productId,
        productName: productName,
        qty: qty ?? this.qty,
        price: price ?? this.price,
        cost: cost,
        discount: discount ?? this.discount,
        note: note ?? this.note,
        subtotal: subtotal ?? this.subtotal,
      );

  factory TransactionItem.fromMap(Map<String, dynamic> m) => TransactionItem(
        id: m['id'] as String,
        transactionId: m['transaction_id'] as String,
        productId: m['product_id'] as String?,
        productName: m['product_name'] as String,
        qty: (m['qty'] as num?)?.toDouble() ?? 1,
        price: (m['price'] as num?)?.toInt() ?? 0,
        cost: (m['cost'] as num?)?.toInt() ?? 0,
        discount: (m['discount'] as num?)?.toInt() ?? 0,
        note: m['note'] as String?,
        subtotal: (m['subtotal'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'transaction_id': transactionId,
        'product_id': productId,
        'product_name': productName,
        'qty': qty,
        'price': price,
        'cost': cost,
        'discount': discount,
        'note': note,
        'subtotal': subtotal,
      };

  @override
  List<Object?> get props => [
        id, transactionId, productId, productName, qty, price, cost,
        discount, note, subtotal,
      ];
}
