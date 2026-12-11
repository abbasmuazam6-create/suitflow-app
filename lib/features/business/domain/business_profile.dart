/// The business's own details, as the API returns them. Printed on the app
/// header, receipts, reports and letterheads.
class BusinessProfile {
  const BusinessProfile({
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.city,
    this.taxNumber,
    this.footerNote,
    this.hasLogo = false,
    this.logoVersion,
  });

  factory BusinessProfile.fromJson(Map<String, dynamic> json) {
    String? text(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value : null;
    }

    return BusinessProfile(
      name: json['name'] as String? ?? '',
      phone: text('phone'),
      email: text('email'),
      address: text('address'),
      city: text('city'),
      taxNumber: text('tax_number'),
      footerNote: text('footer_note'),
      hasLogo: json['has_logo'] as bool? ?? false,
      logoVersion: json['logo_version'] as int?,
    );
  }

  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final String? city;
  final String? taxNumber;
  final String? footerNote;
  final bool hasLogo;

  /// Changes whenever the logo does, so a saved copy can be told from a new one.
  final int? logoVersion;

  /// Address and city on one line, for headers.
  String? get addressLine {
    final parts = [address, city].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Phone and email on one line, for headers.
  String? get contactLine {
    final parts = [phone, email].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join('  |  ');
  }
}
