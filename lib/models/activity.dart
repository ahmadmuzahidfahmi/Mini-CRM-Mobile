class Activity {
  final int id;
  final String type; // Call, Email, Meeting, Follow-Up, Other
  final String subject;
  final String? detail;
  final String status; // Pending, Completed, Cancelled
  final bool isOverdue;
  final DateTime? deadline;
  final DateTime? completedAt;
  final int? companyId;
  final int? contactId;
  final int? leadId;
  final int? assignedTo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Activity({
    required this.id,
    required this.type,
    required this.subject,
    this.detail,
    required this.status,
    this.isOverdue = false,
    this.deadline,
    this.completedAt,
    this.companyId,
    this.contactId,
    this.leadId,
    this.assignedTo,
    this.createdAt,
    this.updatedAt,
  });

  factory Activity.fromJson(Map<String, dynamic> json) {
    return Activity(
      id: _parseInt(json['id']) ?? (throw const FormatException('Activity JSON missing id')),
      type: json['type'] as String? ?? 'Other',
      subject: json['subject'] as String? ?? '',
      detail: json['detail'] as String?,
      status: json['status'] as String? ?? 'Pending',
      isOverdue: json['is_overdue'] as bool? ?? false,
      deadline: _parseDate(json['dead_line']),
      completedAt: _parseDate(json['completed_at']),
      companyId: _parseInt(json['company_id']),
      contactId: _parseInt(json['contact_id']),
      leadId: _parseInt(json['lead_id']),
      assignedTo: _parseInt(json['assigned_to']),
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
}
