import 'package:equatable/equatable.dart';

class Customer extends Equatable {
  final String id;
  final String name;
  final String? phone;
  final int points;
  final DateTime createdAt;

  const Customer({
    required this.id,
    required this.name,
    this.phone,
    this.points = 0,
    required this.createdAt,
  });

  Customer copyWith({String? name, String? phone, int? points}) => Customer(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        points: points ?? this.points,
        createdAt: createdAt,
      );

  factory Customer.fromMap(Map<String, dynamic> m) => Customer(
        id: m['id'] as String,
        name: m['name'] as String,
        phone: m['phone'] as String?,
        points: m['points'] as int? ?? 0,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'points': points,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, name, phone, points, createdAt];
}
