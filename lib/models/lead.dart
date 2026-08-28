class Lead {
  final int id;
  final String name;
  final String? source;
  final String status;
  final double? estimatedValue;
  final int? companyId;
  final int? contactId;
  final int? assignedTo;
  final DateTime? statusChangedAt;
  final DateTime? createdAt;

  Lead({
    required this.id,
    required this.name,
    this.source,
    required this.status,
    this.estimatedValue,
    this.companyId,
    this.contactId,
    this.assignedTo,
    this.statusChangedAt,
    this.createdAt,
  });

  factory Lead.fromJson(Map<String, dynamic> json) {
    return Lead(
      id: _parseInt(json['id']) ?? (throw const FormatException('Lead JSON missing id')),
      name: json['name'] as String? ?? '',
      source: json['source'] as String?,
      status: json['status'] as String? ?? 'New',
      estimatedValue: _parseDouble(json['estimated_value']),
      companyId: _parseInt(json['company_id']),
      contactId: _parseInt(json['contact_id']),
      assignedTo: _parseInt(json['assigned_to']),
      statusChangedAt: _parseDate(json['status_changed_at']),
      createdAt: _parseDate(json['created_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value as String);
  }

  /// A lead not yet Won/Lost whose status hasn't moved in 7+ days —
  /// mirrors Leads::scopeStale() on the Laravel side, computed
  /// client-side since the API doesn't expose that scope.
  bool get isStale {
    if (status == 'Won' || status == 'Lost') return false;
    final reference = statusChangedAt ?? createdAt;
    if (reference == null) return false;
    return DateTime.now().difference(reference).inDays >= 7;
  }

  /// Laravel serializes DECIMAL database columns as JSON strings (e.g.
  /// "1500.00" rather than 1500.00) to avoid floating-point rounding on
  /// money values — so this needs to accept either a String or a num,
  /// rather than assuming the API always sends a plain number.
  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Nullable foreign-key style fields (company_id, contact_id,
  /// assigned_to) can legitimately be null in the database for some
  /// records — a plain `as int` cast crashes on those instead of just
  /// representing "no value". This accepts int, numeric String, or null.
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
