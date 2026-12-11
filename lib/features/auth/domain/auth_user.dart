import '../../business/domain/business_profile.dart';

/// The signed-in person, as the API describes them. Roles and permissions are
/// data from the server, so screens ask [can] and never check role names.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.businessName,
    this.profile,
    this.representativeId,
    this.source,
    this.isSuperAdmin = false,
    this.roles = const [],
    this.permissions = const [],
    this.features = const {},
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final business = json['business'];

    return AuthUser(
      id: json['id'] as int,
      name: json['name'] as String,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      businessName: business is Map ? business['name'] as String? : null,
      profile: business is Map<String, dynamic>
          ? BusinessProfile.fromJson(business)
          : null,
      representativeId: json['representative_id'] as int?,
      source: json,
      isSuperAdmin: json['is_super_admin'] as bool? ?? false,
      roles: _strings(json['roles']),
      permissions: _strings(json['permissions']),
      features: business is Map ? _flags(business['features']) : const {},
    );
  }

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? businessName;

  /// The business's details and logo flag; null for a platform account.
  final BusinessProfile? profile;
  final bool isSuperAdmin;

  /// The representative record this person is linked to, if any.
  final int? representativeId;

  /// The API's own JSON for this person, kept so the app can open from the
  /// last signed-in state when there is no signal.
  final Map<String, dynamic>? source;

  /// Representatives (with the business option on) record sales, recoveries and
  /// returns on the phone when there is no signal; they upload later.
  bool get offlineQueueEnabled =>
      representativeId != null && featureEnabled('offline_sync');
  final List<String> roles;
  final List<String> permissions;

  /// Business options the platform admin has switched on or off. An option
  /// the server did not mention counts as on.
  final Map<String, bool> features;

  bool can(String permission) => permissions.contains(permission);

  bool canAny(Iterable<String> any) => any.any(can);

  bool featureEnabled(String? key) => key == null || (features[key] ?? true);

  static Map<String, bool> _flags(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries)
        if (entry.value is bool) '${entry.key}': entry.value as bool,
    };
  }

  static List<String> _strings(Object? value) {
    if (value is! List) return const [];
    return value.map((item) => '$item').toList();
  }
}
