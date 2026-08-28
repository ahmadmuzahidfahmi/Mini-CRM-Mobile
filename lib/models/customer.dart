class Customer {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? status;
  final DateTime? closedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Customer({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.status,
    this.closedAt,
    this.createdAt,
    this.updatedAt,
  });

  // Matches CustomerResource::toArray() field-for-field. If that resource
  // ever changes on the Laravel side, update the matching key here.
  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: _parseInt(json['id']) ?? (throw const FormatException('Customer JSON missing id')),
      name: json['name'] as String? ?? '',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      status: json['status'] as String?,
      closedAt: _parseDate(json['closed_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value as String);
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'Company_Name': name,
      'Company_Email': email,
      'Company_No': phone,
      'Status': status,
    };
  }
}
