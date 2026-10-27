class UserProfile {
  final String id;
  final String? fullName;
  final String? email;
  final String? phone;
  final String role;
  final String? operatorId;
  final String? avatarUrl;

  const UserProfile({
    required this.id,
    this.fullName,
    this.email,
    this.phone,
    required this.role,
    this.operatorId,
    this.avatarUrl,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      fullName: map['full_name'] as String?,
      email: map['email'] as String?,
      phone: map['phone'] as String?,
      role: map['role'] as String? ?? 'passenger',
      operatorId: map['operator_id'] as String?,
      avatarUrl: map['avatar_url'] as String?,
    );
  }

  bool get isOperator => role == 'operator';
  bool get isAdmin => role == 'admin';
  bool get isConductor => role == 'conductor';
  bool get isPassenger => role == 'passenger';

  String get displayName => fullName ?? 'Traveller';

  UserProfile copyWith({
    String? fullName,
    String? phone,
    String? role,
    String? avatarUrl,
  }) {
    return UserProfile(
      id: id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      operatorId: operatorId,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
