import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, loggedOut, loggedIn }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;

  AuthProvider(ApiClient client) : _authService = AuthService(client);

  AuthStatus status = AuthStatus.unknown;
  AppUser? currentUser;
  String? errorMessage;
  bool isLoading = false;

  /// Call this once when the app starts, to check whether a token is
  /// already stored from a previous session (so the user doesn't have to
  /// log in every single time they open the app).
  Future<void> checkExistingSession() async {
    final loggedIn = await _authService.isLoggedIn();
    status = loggedIn ? AuthStatus.loggedIn : AuthStatus.loggedOut;
    notifyListeners();

    if (loggedIn) {
      // Restore name/role/email for the drawer's profile section and for
      // write-gating — best-effort: an expired/revoked token just leaves
      // currentUser null, which the UI already treats as "assume full
      // access" (see AppUser.canWrite), so this can't lock a legitimately
      // logged-in user out of the app.
      await refreshCurrentUser();
    }
  }

  /// Re-pulls GET /api/user. Called on session restore and after the
  /// Profile screen edits the current user's name/email, so the drawer
  /// reflects the change without a full re-login.
  Future<void> refreshCurrentUser() async {
    try {
      currentUser = await _authService.getCurrentUser();
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> login(String username, String password) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      currentUser = await _authService.login(
        username: username,
        password: password,
      );
      status = AuthStatus.loggedIn;
      return true;
    } catch (e) {
      errorMessage = e.toString();
      status = AuthStatus.loggedOut;
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    currentUser = null;
    status = AuthStatus.loggedOut;
    notifyListeners();
  }
}
