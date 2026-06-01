import 'package:equatable/equatable.dart';

class Product extends Equatable {
  final String id;
  final String name;
  final String? categoryId;
  final String? barcode;
  final int price; // simpan dalam Rupiah utuh (no decimal)
  final int cost;
  final double stock;
  final bool trackStock;
  final double minStock;
  final String? imagePath;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.name,
    this.categoryId,
    this.barcode,
    this.price = 0,
    this.cost = 0,
    this.stock = 0,
    this.trackStock = true,
    this.minStock = 0,
    this.imagePath,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isOutOfStock => trackStock && stock <= 0;
  bool get isLowStock => trackStock && stock > 0 && stock <= minStock;

  Product copyWith({
    String? name,
    String? categoryId,
    String? barcode,
    int? price,
    int? cost,
    double? stock,
    bool? trackStock,
    double? minStock,
    String? imagePath,
    bool? isActive,
    DateTime? updatedAt,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        categoryId: categoryId ?? this.categoryId,
        barcode: barcode ?? this.barcode,
        price: price ?? this.price,
        cost: cost ?? this.cost,
        stock: stock ?? this.stock,
        trackStock: trackStock ?? this.trackStock,
        minStock: minStock ?? this.minStock,
        imagePath: imagePath ?? this.imagePath,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as String,
        name: m['name'] as String,
        categoryId: m['category_id'] as String?,
        barcode: m['barcode'] as String?,
        price: (m['price'] as num?)?.toInt() ?? 0,
        cost: (m['cost'] as num?)?.toInt() ?? 0,
        stock: (m['stock'] as num?)?.toDouble() ?? 0,
        trackStock: (m['track_stock'] as int? ?? 1) == 1,
        minStock: (m['min_stock'] as num?)?.toDouble() ?? 0,
        imagePath: m['image_path'] as String?,
        isActive: (m['is_active'] as int? ?? 1) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category_id': categoryId,
        'barcode': barcode,
        'price': price,
        'cost': cost,
        'stock': stock,
        'track_stock': trackStock ? 1 : 0,
        'min_stock': minStock,
        'image_path': imagePath,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        id, name, categoryId, barcode, price, cost, stock, trackStock,
        minStock, imagePath, isActive, createdAt, updatedAt,
      ];
}
