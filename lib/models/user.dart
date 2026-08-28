class AppUser {
  final int id;
  final String name;
  final String role;

  /// Only populated by endpoints that return the full user record
  /// (GET /api/user, GET /api/profile, GET /api/users) — POST /api/login
  /// returns just id/name/role, so these stay null right after logging in
  /// until the Profile screen or a session restore fills them.
  final String? email;
  final String? status; // Active / Inactive
  final DateTime? lastLogin;

  AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.status,
    this.lastLogin,
  });

  /// Whether this user may create, edit, or delete. Mirrors the web app:
  /// the 'Guest' role is read-only, every other role (Admin, Staff) can
  /// write. Screens read this as `currentUser?.canWrite ?? true`, so a
  /// not-yet-loaded session is never wrongly locked down.
  bool get canWrite => role != 'Guest';

  bool get isAdmin => role == 'Admin';

  /// POST /api/login → response['user'] is already mapped to { id, name, role }.
  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as int,
      name: json['name'] as String,
      role: json['role'] as String,
    );
  }

  /// GET /api/user returns the raw Eloquent User model (PascalCase
  /// Laravel column names: User_ID/User_Name/User_Role/User_Email/Status),
  /// unlike the already-mapped object POST /api/login returns.
  factory AppUser.fromRawUserJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['User_ID'] as int,
      name: json['User_Name'] as String,
      role: json['User_Role'] as String,
      email: json['User_Email'] as String?,
      status: json['Status'] as String?,
      lastLogin: _parseDate(json['Last_Login']),
    );
  }

  /// GET /api/profile and each row of GET /api/users return a normalized
  /// snake_case shape: { id, name, email, role, status, last_login }.
  factory AppUser.fromApiJson(Map<String, dynamic> json) {
    return AppUser(
      id: _parseInt(json['id']) ?? (throw const FormatException('User JSON missing id')),
      name: json['name'] as String? ?? '',
      role: json['role'] as String? ?? 'Staff',
      email: json['email'] as String?,
      status: json['status'] as String?,
      lastLogin: _parseDate(json['last_login']),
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
