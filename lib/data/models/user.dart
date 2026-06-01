import 'package:equatable/equatable.dart';

enum UserRole {
  admin,
  cashier;

  static UserRole fromString(String? s) =>
      switch (s) { 'admin' => UserRole.admin, _ => UserRole.cashier };

  String get value => name;
}

class User extends Equatable {
  final String id;
  final String name;
  final String pinHash;
  final String salt;
  final UserRole role;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  const User({
    required this.id,
    required this.name,
    required this.pinHash,
    required this.salt,
    this.role = UserRole.cashier,
    this.isActive = true,
    required this.createdAt,
    this.lastLoginAt,
  });

  bool get isAdmin => role == UserRole.admin;

  User copyWith({
    String? name,
    String? pinHash,
    String? salt,
    UserRole? role,
    bool? isActive,
    DateTime? lastLoginAt,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      pinHash: pinHash ?? this.pinHash,
      salt: salt ?? this.salt,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }

  factory User.fromMap(Map<String, dynamic> m) => User(
        id: m['id'] as String,
        name: m['name'] as String,
        pinHash: m['pin_hash'] as String,
        salt: m['salt'] as String,
        role: UserRole.fromString(m['role'] as String?),
        isActive: (m['is_active'] as int? ?? 1) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        lastLoginAt: m['last_login_at'] != null
            ? DateTime.parse(m['last_login_at'] as String)
            : null,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'pin_hash': pinHash,
        'salt': salt,
        'role': role.value,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'last_login_at': lastLoginAt?.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        id, name, pinHash, salt, role, isActive, createdAt, lastLoginAt,
      ];
}
