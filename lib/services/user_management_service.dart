import '../config/api_config.dart';
import '../models/user.dart';
import 'api_client.dart';

/// One page of the admin user list, plus the pagination cursor the
/// Manage Users tab needs to render "Page x of y".
class PaginatedUsers {
  final List<AppUser> users;
  final int currentPage;
  final int lastPage;
  final int total;

  const PaginatedUsers({
    required this.users,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
}

/// Admin-only user administration. Every call here 403s for a non-Admin
/// token — the UI also hides the whole tab in that case, this is just the
/// server-side backstop. See docs/mobile_api_contract.md for the shapes.
class UserManagementService {
  final ApiClient _client;

  UserManagementService(this._client);

  /// GET /api/users?page=N →
  /// { data: [ { id, name, email, role, status, last_login } ],
  ///   meta: { current_page, last_page, total } }.
  Future<PaginatedUsers> getUsers({int page = 1}) async {
    final response = await _client.get('${ApiConfig.users}?page=$page');

    final rows = (response['data'] as List<dynamic>? ?? const [])
        .map((j) => AppUser.fromApiJson(Map<String, dynamic>.from(j)))
        .toList();

    final meta = response['meta'] as Map<String, dynamic>? ?? const {};
    return PaginatedUsers(
      users: rows,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt() ?? rows.length,
    );
  }

  /// POST /api/users — body { User_Name, User_Email, User_Password,
  /// User_Role, Status } → { success, data, message }.
  Future<AppUser> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    required String status,
  }) async {
    final response = await _client.post(ApiConfig.users, {
      'User_Name': name,
      'User_Email': email,
      'User_Password': password,
      'User_Role': role,
      'Status': status,
    });
    return AppUser.fromApiJson(Map<String, dynamic>.from(response['data']));
  }

  /// PUT /api/users/{id} — body { User_Name, User_Email, User_Role,
  /// Status, User_Password? }. Password is omitted entirely when blank so
  /// an edit that only touches the role doesn't reset it.
  Future<AppUser> updateUser(
    int id, {
    required String name,
    required String email,
    required String role,
    required String status,
    String? password,
  }) async {
    final body = <String, dynamic>{
      'User_Name': name,
      'User_Email': email,
      'User_Role': role,
      'Status': status,
    };
    if (password != null && password.isNotEmpty) {
      body['User_Password'] = password;
    }

    final response = await _client.put('${ApiConfig.users}/$id', body);
    return AppUser.fromApiJson(Map<String, dynamic>.from(response['data']));
  }

  /// DELETE /api/users/{id} → { success, message }.
  Future<void> deleteUser(int id) async {
    await _client.delete('${ApiConfig.users}/$id');
  }
}
