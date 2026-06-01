import 'package:equatable/equatable.dart';

class Category extends Equatable {
  final String id;
  final String name;
  final int? color; // ARGB int
  final String? icon;
  final int sortOrder;
  final DateTime createdAt;

  const Category({
    required this.id,
    required this.name,
    this.color,
    this.icon,
    this.sortOrder = 0,
    required this.createdAt,
  });

  Category copyWith({
    String? name,
    int? color,
    String? icon,
    int? sortOrder,
  }) =>
      Category(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
      );

  factory Category.fromMap(Map<String, dynamic> m) => Category(
        id: m['id'] as String,
        name: m['name'] as String,
        color: m['color'] as int?,
        icon: m['icon'] as String?,
        sortOrder: m['sort_order'] as int? ?? 0,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'color': color,
        'icon': icon,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, name, color, icon, sortOrder, createdAt];
}
