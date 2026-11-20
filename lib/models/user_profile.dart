class UserProfile {
  /// profiles.id — a random uuid, not the auth user id.
  final String id;

  /// profiles.user_id — equals auth.uid().
  final String userId;
  final String? fullName;
  final String? email;
  final String? phone;
  final String role;
  final String? operatorId;
  final String? avatarUrl;

  const UserProfile({
    required this.id,
    required this.userId,
    this.fullName,
    this.email,
    this.phone,
    required this.role,
    this.operatorId,
    this.avatarUrl,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final userId = (map['user_id'] ?? map['id']) as String;
    return UserProfile(
      id: map['id'] as String? ?? userId,
      userId: userId,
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
      userId: userId,
      fullName: fullName ?? this.fullName,
      email: email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      operatorId: operatorId,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
