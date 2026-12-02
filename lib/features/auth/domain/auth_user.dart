/// The signed-in person, as the API describes them. Roles and permissions are
/// data from the server, so screens ask [can] and never check role names.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.businessName,
    this.isSuperAdmin = false,
    this.roles = const [],
    this.permissions = const [],
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final business = json['business'];

    return AuthUser(
      id: json['id'] as int,
      name: json['name'] as String,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      businessName: business is Map ? business['name'] as String? : null,
      isSuperAdmin: json['is_super_admin'] as bool? ?? false,
      roles: _strings(json['roles']),
      permissions: _strings(json['permissions']),
    );
  }

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? businessName;
  final bool isSuperAdmin;
  final List<String> roles;
  final List<String> permissions;

  bool can(String permission) => permissions.contains(permission);

  bool canAny(Iterable<String> any) => any.any(can);

  static List<String> _strings(Object? value) {
    if (value is! List) return const [];
    return value.map((item) => '$item').toList();
  }
}
