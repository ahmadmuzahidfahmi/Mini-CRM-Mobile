import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';

class ActivityDetailProvider extends ChangeNotifier {
  final ActivityService _service;

  ActivityDetailProvider(ApiClient client) : _service = ActivityService(client);

  Activity? activity;
  bool isLoading = false;
  bool isSaving = false;
  bool isDeleting = false;
  String? errorMessage;

  Future<void> load(int id) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      activity = await _service.getActivity(id);
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateActivity({
    required String type,
    required String subject,
    String? detail,
    DateTime? deadline,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      activity = await _service.updateActivity(
        activity!.id,
        type: type,
        subject: subject,
        detail: detail,
        deadline: deadline,
      );
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> complete() => _mutate(() => _service.completeActivity(activity!.id));

  Future<bool> cancel() => _mutate(() => _service.cancelActivity(activity!.id));

  Future<bool> _mutate(Future<Activity> Function() action) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      activity = await action();
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteActivity() async {
    if (activity == null) return false;

    isDeleting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteActivity(activity!.id);
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isDeleting = false;
      notifyListeners();
    }
  }
}
