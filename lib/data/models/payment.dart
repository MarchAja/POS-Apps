import 'package:equatable/equatable.dart';

enum PaymentMethod {
  cash,
  qris,
  transfer,
  card;

  static PaymentMethod fromString(String? s) => switch (s) {
        'qris' => PaymentMethod.qris,
        'transfer' => PaymentMethod.transfer,
        'card' => PaymentMethod.card,
        _ => PaymentMethod.cash,
      };

  String get value => name;

  String get label => switch (this) {
        PaymentMethod.cash => 'Tunai',
        PaymentMethod.qris => 'QRIS',
        PaymentMethod.transfer => 'Transfer',
        PaymentMethod.card => 'Kartu',
      };
}

class Payment extends Equatable {
  final String id;
  final String transactionId;
  final PaymentMethod method;
  final int amount;
  final String? refNo;
  final DateTime paidAt;

  const Payment({
    required this.id,
    required this.transactionId,
    required this.method,
    required this.amount,
    this.refNo,
    required this.paidAt,
  });

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
        id: m['id'] as String,
        transactionId: m['transaction_id'] as String,
        method: PaymentMethod.fromString(m['method'] as String?),
        amount: (m['amount'] as num?)?.toInt() ?? 0,
        refNo: m['ref_no'] as String?,
        paidAt: DateTime.parse(m['paid_at'] as String),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'transaction_id': transactionId,
        'method': method.value,
        'amount': amount,
        'ref_no': refNo,
        'paid_at': paidAt.toIso8601String(),
      };

  @override
  List<Object?> get props =>
      [id, transactionId, method, amount, refNo, paidAt];
}
