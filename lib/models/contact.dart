class Contact {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? countryCode;
  final String? role;
  final String? note;
  final int? companyId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Contact({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.countryCode,
    this.role,
    this.note,
    this.companyId,
    this.createdAt,
    this.updatedAt,
  });

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: _parseInt(json['id']) ?? (throw const FormatException('Contact JSON missing id')),
      name: json['name'] as String? ?? '',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      countryCode: json['country_code'] as String?,
      role: json['role'] as String?,
      note: json['note'] as String?,
      companyId: _parseInt(json['company_id']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'Contact_Name': name,
      'Contact_Email': email,
      'Contact_No': phone,
      'Country_Code': countryCode,
      'Contact_Role': role,
      'Contact_Note': note,
      'Company_ID': companyId,
    };
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value as String);
  }

  /// See the matching comment in lead.dart — foreign-key style fields can
  /// legitimately be null, and some API layers send numbers as strings.
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
