enum UserRole {
  admin,
  user,
}

class Member {
  final String id;
  final String password;
  final UserRole role;
  final DateTime createdAt;
  final DateTime? lastLogin;

  Member({
    required this.id,
    required this.password,
    required this.role,
    required this.createdAt,
    this.lastLogin,
  });

  factory Member.fromMap(Map<String, dynamic> map) {
    return Member(
      id: map['id'] ?? '',
      password: map['password'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.toString() == 'UserRole.${map['role']}',
        orElse: () => UserRole.user,
      ),
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      lastLogin: map['lastLogin'] != null ? DateTime.parse(map['lastLogin']) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'password': password,
      'role': role.toString().split('.').last,
      'createdAt': createdAt.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
    };
  }

  Member copyWith({
    String? id,
    String? password,
    UserRole? role,
    DateTime? createdAt,
    DateTime? lastLogin,
  }) {
    return Member(
      id: id ?? this.id,
      password: password ?? this.password,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      lastLogin: lastLogin ?? this.lastLogin,
    );
  }

  bool get isAdmin => role == UserRole.admin;
  bool get isUser => role == UserRole.user;

  @override
  String toString() {
    return 'Member{id: $id, role: $role, createdAt: $createdAt, lastLogin: $lastLogin}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    
    return other is Member &&
      other.id == id &&
      other.password == password &&
      other.role == role &&
      other.createdAt == createdAt &&
      other.lastLogin == lastLogin;
  }

  @override
  int get hashCode {
    return id.hashCode ^
      password.hashCode ^
      role.hashCode ^
      createdAt.hashCode ^
      lastLogin.hashCode;
  }
}
