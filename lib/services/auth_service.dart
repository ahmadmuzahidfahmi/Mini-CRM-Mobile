import '../config/api_config.dart';
import '../models/user.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient _client;

  AuthService(this._client);

  /// Logs in against POST /api/login, which expects User_Name + password
  /// (not email — matches your AuthController exactly). Stores the
  /// returned Sanctum token securely on success.
  ///
  /// Write-gating is decided by role, not by the token: a 'Guest' user is
  /// read-only, everyone else can write (see AppUser.canWrite).
  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    final response = await _client.post(
      ApiConfig.login,
      {
        'User_Name': username,
        'password': password,
      },
      withAuth: false, // logging in obviously can't send a token yet
    );

    final token = response['token'] as String;
    await _client.saveToken(token);

    return AppUser.fromJson(Map<String, dynamic>.from(response['user']));
  }

  Future<void> logout() async {
    try {
      await _client.post(ApiConfig.logout, {});
    } catch (_) {
      // Even if the server call fails (e.g. token already expired), we
      // still want to clear the local token so the user isn't stuck.
    } finally {
      await _client.clearToken();
    }
  }

  Future<bool> isLoggedIn() => _client.hasToken;

  /// GET /api/user — used to restore the logged-in user's name/role/email
  /// after an app restart, and to refresh the drawer after a profile edit.
  Future<AppUser> getCurrentUser() async {
    final response = await _client.get(ApiConfig.user);
    return AppUser.fromRawUserJson(Map<String, dynamic>.from(response));
  }
}
