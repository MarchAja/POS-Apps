import 'package:equatable/equatable.dart';

enum TxStatus {
  open,
  paid,
  void_;

  static TxStatus fromString(String? s) => switch (s) {
        'paid' => TxStatus.paid,
        'void' => TxStatus.void_,
        _ => TxStatus.open,
      };

  String get value => this == TxStatus.void_ ? 'void' : name;
}

enum DiscountType {
  amount,
  percent;

  static DiscountType fromString(String? s) =>
      s == 'percent' ? DiscountType.percent : DiscountType.amount;

  String get value => name;
}

/// Header transaksi.
///
/// Item-item terkait disimpan di tabel `transaction_items` dan dimuat
/// terpisah saat dibutuhkan (lihat `TransactionDetail`).
class PosTransaction extends Equatable {
  final String id;
  final String code;
  final String userId;
  final String? customerId;
  final String? tableNo;
  final int subtotal;
  final int discountValue;
  final DiscountType discountType;
  final int taxValue;
  final int total;
  final int paid;
  final int change;
  final TxStatus status;
  final String? note;
  final DateTime createdAt;
  final DateTime? paidAt;
  final DateTime? voidedAt;
  final String? voidedBy;

  const PosTransaction({
    required this.id,
    required this.code,
    required this.userId,
    this.customerId,
    this.tableNo,
    this.subtotal = 0,
    this.discountValue = 0,
    this.discountType = DiscountType.amount,
    this.taxValue = 0,
    this.total = 0,
    this.paid = 0,
    this.change = 0,
    this.status = TxStatus.open,
    this.note,
    required this.createdAt,
    this.paidAt,
    this.voidedAt,
    this.voidedBy,
  });

  factory PosTransaction.fromMap(Map<String, dynamic> m) => PosTransaction(
        id: m['id'] as String,
        code: m['code'] as String,
        userId: m['user_id'] as String,
        customerId: m['customer_id'] as String?,
        tableNo: m['table_no'] as String?,
        subtotal: (m['subtotal'] as num?)?.toInt() ?? 0,
        discountValue: (m['discount_value'] as num?)?.toInt() ?? 0,
        discountType: DiscountType.fromString(m['discount_type'] as String?),
        taxValue: (m['tax_value'] as num?)?.toInt() ?? 0,
        total: (m['total'] as num?)?.toInt() ?? 0,
        paid: (m['paid'] as num?)?.toInt() ?? 0,
        change: (m['change_amount'] as num?)?.toInt() ?? 0,
        status: TxStatus.fromString(m['status'] as String?),
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        paidAt: m['paid_at'] != null
            ? DateTime.parse(m['paid_at'] as String)
            : null,
        voidedAt: m['voided_at'] != null
            ? DateTime.parse(m['voided_at'] as String)
            : null,
        voidedBy: m['voided_by'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'user_id': userId,
        'customer_id': customerId,
        'table_no': tableNo,
        'subtotal': subtotal,
        'discount_value': discountValue,
        'discount_type': discountType.value,
        'tax_value': taxValue,
        'total': total,
        'paid': paid,
        'change_amount': change,
        'status': status.value,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'paid_at': paidAt?.toIso8601String(),
        'voided_at': voidedAt?.toIso8601String(),
        'voided_by': voidedBy,
      };

  @override
  List<Object?> get props => [
        id, code, userId, customerId, tableNo, subtotal, discountValue,
        discountType, taxValue, total, paid, change, status, note,
        createdAt, paidAt, voidedAt, voidedBy,
      ];
}
