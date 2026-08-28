/// A file attached to a record. Mirrors the Laravel `Attachment` model.
/// Every upload is stored twice on the server — once on the VPS disk
/// (`isOnLocal`) and once on Google Drive (`isOnDrive`); a missing copy
/// is surfaced in the UI rather than hidden.
class Attachment {
  final int id;
  final String entityType; // Company | Contacts | Leads | Activity | Notes
  final int entityId;
  final String originalName;
  final String? fileType; // MIME type
  final int? fileSize; // bytes
  final int? uploadedBy;
  final bool isOnLocal;
  final bool isOnDrive;
  final DateTime? createdAt;

  Attachment({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.originalName,
    this.fileType,
    this.fileSize,
    this.uploadedBy,
    this.isOnLocal = false,
    this.isOnDrive = false,
    this.createdAt,
  });

  bool get isFullySynced => isOnLocal && isOnDrive;
  bool get isImage => fileType?.startsWith('image/') ?? false;

  /// 'Synced' / 'Backup missing' / 'Local missing' / 'Missing everywhere' —
  /// same wording as the web app's syncStatusLabel().
  String get syncStatusLabel {
    if (isOnLocal && isOnDrive) return 'Synced';
    if (isOnLocal && !isOnDrive) return 'Backup missing';
    if (!isOnLocal && isOnDrive) return 'Local missing';
    return 'Missing everywhere';
  }

  String get humanSize {
    final bytes = fileSize ?? 0;
    if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '$bytes B';
  }

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      id: _int(json['id']) ?? (throw const FormatException('Attachment JSON missing id')),
      entityType: json['entity_type'] as String? ?? '',
      entityId: _int(json['entity_id']) ?? 0,
      originalName: json['original_name'] as String? ?? 'file',
      fileType: json['file_type'] as String?,
      fileSize: _int(json['file_size']),
      uploadedBy: _int(json['uploaded_by']),
      isOnLocal: json['is_on_local'] == true || json['is_on_local'] == 1,
      isOnDrive: json['is_on_drive'] == true || json['is_on_drive'] == 1,
      createdAt: _date(json['created_at']),
    );
  }

  static int? _int(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  static DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);
}

/// The result of a multipart upload — the server may accept some files,
/// reject others by type, or land only one of the two copies.
class AttachmentUploadResult {
  final List<Attachment> created;
  final List<String> rejected; // unsupported type
  final List<String> partial; // uploaded but missing local or backup
  final List<String> failed; // did not land anywhere
  final String message;

  AttachmentUploadResult({
    required this.created,
    required this.rejected,
    required this.partial,
    required this.failed,
    required this.message,
  });

  bool get hasProblems => rejected.isNotEmpty || partial.isNotEmpty || failed.isNotEmpty;

  factory AttachmentUploadResult.fromJson(Map<String, dynamic> json) {
    List<String> strs(dynamic v) =>
        (v as List<dynamic>? ?? const []).map((e) => e.toString()).toList();

    return AttachmentUploadResult(
      created: (json['data'] as List<dynamic>? ?? const [])
          .map((j) => Attachment.fromJson(Map<String, dynamic>.from(j)))
          .toList(),
      rejected: strs(json['rejected']),
      partial: strs(json['partial']),
      failed: strs(json['failed']),
      message: json['message'] as String? ?? '',
    );
  }
}
