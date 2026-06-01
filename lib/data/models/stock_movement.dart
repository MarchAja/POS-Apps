import 'package:equatable/equatable.dart';

enum StockMovementType {
  in_,
  out,
  adjust;

  static StockMovementType fromString(String? s) => switch (s) {
        'out' => StockMovementType.out,
        'adjust' => StockMovementType.adjust,
        _ => StockMovementType.in_,
      };

  String get value => this == StockMovementType.in_ ? 'in' : name;
}

class StockMovement extends Equatable {
  final String id;
  final String productId;
  final StockMovementType type;
  final double qty;
  final String? refType; // 'transaction' | 'opname' | 'manual'
  final String? refId;
  final String? note;
  final DateTime createdAt;
  final String? userId;

  const StockMovement({
    required this.id,
    required this.productId,
    required this.type,
    required this.qty,
    this.refType,
    this.refId,
    this.note,
    required this.createdAt,
    this.userId,
  });

  factory StockMovement.fromMap(Map<String, dynamic> m) => StockMovement(
        id: m['id'] as String,
        productId: m['product_id'] as String,
        type: StockMovementType.fromString(m['type'] as String?),
        qty: (m['qty'] as num?)?.toDouble() ?? 0,
        refType: m['ref_type'] as String?,
        refId: m['ref_id'] as String?,
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        userId: m['user_id'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'product_id': productId,
        'type': type.value,
        'qty': qty,
        'ref_type': refType,
        'ref_id': refId,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'user_id': userId,
      };

  @override
  List<Object?> get props =>
      [id, productId, type, qty, refType, refId, note, createdAt, userId];
}
