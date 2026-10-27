class BusOperator {
  final String id;
  final String name;
  final String? logoUrl;
  final String? phone;
  final String? email;
  final bool isActive;

  const BusOperator({
    required this.id,
    required this.name,
    this.logoUrl,
    this.phone,
    this.email,
    this.isActive = true,
  });

  factory BusOperator.fromMap(Map<String, dynamic> map) {
    return BusOperator(
      id: map['id'] as String,
      name: map['name'] as String,
      logoUrl: map['logo_url'] as String?,
      phone: map['phone'] as String?,
      email: map['email'] as String?,
      isActive: map['is_active'] as bool? ?? true,
    );
  }
}
