import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/user_management_service.dart';

class UserManagementProvider extends ChangeNotifier {
  final UserManagementService _service;

  UserManagementProvider(ApiClient client)
      : _service = UserManagementService(client);

  List<AppUser> users = [];
  int currentPage = 1;
  int lastPage = 1;
  int total = 0;

  bool isLoading = false;
  String? errorMessage;

  /// True while a create / update / delete is in flight — the UI disables
  /// the dialog's submit button on this.
  bool isMutating = false;

  bool get hasPrev => currentPage > 1;
  bool get hasNext => currentPage < lastPage;

  Future<void> load({int? page}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _service.getUsers(page: page ?? currentPage);
      users = result.users;
      currentPage = result.currentPage;
      lastPage = result.lastPage;
      total = result.total;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> nextPage() => hasNext ? load(page: currentPage + 1) : Future.value();
  Future<void> prevPage() => hasPrev ? load(page: currentPage - 1) : Future.value();

  /// Each mutation returns null on success or an error string to show in
  /// the dialog, then reloads the current page so the list reflects it.
  Future<String?> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    required String status,
  }) =>
      _mutate(() => _service.createUser(
            name: name,
            email: email,
            password: password,
            role: role,
            status: status,
          ));

  Future<String?> updateUser(
    int id, {
    required String name,
    required String email,
    required String role,
    required String status,
    String? password,
  }) =>
      _mutate(() => _service.updateUser(
            id,
            name: name,
            email: email,
            role: role,
            status: status,
            password: password,
          ));

  Future<String?> deleteUser(int id) => _mutate(() => _service.deleteUser(id));

  Future<String?> _mutate(Future<void> Function() action) async {
    isMutating = true;
    notifyListeners();
    try {
      await action();
      await load();
      return null;
    } catch (e) {
      return e.toString();
    } finally {
      isMutating = false;
      notifyListeners();
    }
  }
}
