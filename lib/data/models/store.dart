import 'package:equatable/equatable.dart';

/// Profil toko (singleton: hanya 1 row di tabel `stores`).
class Store extends Equatable {
  final String id;
  final String name;
  final String? address;
  final String? phone;
  final String? logoPath;
  final double taxPercent;
  final String businessMode; // 'retail' | 'resto' | 'hybrid'
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Store({
    required this.id,
    required this.name,
    this.address,
    this.phone,
    this.logoPath,
    this.taxPercent = 0,
    this.businessMode = 'retail',
    this.currency = 'IDR',
    required this.createdAt,
    required this.updatedAt,
  });

  Store copyWith({
    String? name,
    String? address,
    String? phone,
    String? logoPath,
    double? taxPercent,
    String? businessMode,
    String? currency,
    DateTime? updatedAt,
  }) {
    return Store(
      id: id,
      name: name ?? this.name,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      logoPath: logoPath ?? this.logoPath,
      taxPercent: taxPercent ?? this.taxPercent,
      businessMode: businessMode ?? this.businessMode,
      currency: currency ?? this.currency,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Store.fromMap(Map<String, dynamic> m) => Store(
        id: m['id'] as String,
        name: m['name'] as String,
        address: m['address'] as String?,
        phone: m['phone'] as String?,
        logoPath: m['logo_path'] as String?,
        taxPercent: (m['tax_percent'] as num?)?.toDouble() ?? 0,
        businessMode: m['business_mode'] as String? ?? 'retail',
        currency: m['currency'] as String? ?? 'IDR',
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'address': address,
        'phone': phone,
        'logo_path': logoPath,
        'tax_percent': taxPercent,
        'business_mode': businessMode,
        'currency': currency,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        id, name, address, phone, logoPath,
        taxPercent, businessMode, currency, createdAt, updatedAt,
      ];
}
