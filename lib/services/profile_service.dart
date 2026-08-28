import '../config/api_config.dart';
import '../models/user.dart';
import 'api_client.dart';

/// Talks to the (not-yet-built) profile endpoints. See
/// docs/mobile_api_contract.md for the exact request/response shapes.
class ProfileService {
  final ApiClient _client;

  ProfileService(this._client);

  /// GET /api/profile → { data: { id, name, email, role, status, last_login } }.
  /// Falls back to GET /api/user (which already exists) when /api/profile
  /// hasn't been deployed yet, so the screen degrades gracefully instead
  /// of showing nothing.
  Future<AppUser> getProfile() async {
    try {
      final response = await _client.get(ApiConfig.profile);
      final body = response is Map && response['data'] != null ? response['data'] : response;
      return AppUser.fromApiJson(Map<String, dynamic>.from(body));
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        final raw = await _client.get(ApiConfig.user);
        return AppUser.fromRawUserJson(Map<String, dynamic>.from(raw));
      }
      rethrow;
    }
  }

  /// PUT /api/profile — body { User_Name, User_Email } →
  /// { success, data: { ...user }, message }.
  Future<AppUser> updateProfile({required String name, required String email}) async {
    final response = await _client.put(ApiConfig.profile, {
      'User_Name': name,
      'User_Email': email,
    });
    return AppUser.fromApiJson(Map<String, dynamic>.from(response['data']));
  }

  /// PUT /api/profile/password — body
  /// { current_password, new_password, new_password_confirmation }.
  /// A wrong current password comes back as a 422 with an errors bag,
  /// which ApiClient already turns into an ApiException.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _client.put(ApiConfig.profilePassword, {
      'current_password': currentPassword,
      'new_password': newPassword,
      'new_password_confirmation': confirmPassword,
    });
  }
}
