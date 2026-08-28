import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';

const kActivityTypes = ['Call', 'Email', 'Meeting', 'Follow-Up', 'Other'];
const kActivityStatuses = ['Pending', 'Completed', 'Cancelled'];

class ActivityProvider extends ChangeNotifier {
  final ActivityService _service;

  ActivityProvider(ApiClient client) : _service = ActivityService(client);

  List<Activity> _all = [];
  List<Activity> activities = [];
  bool isLoading = false;
  String? errorMessage;

  String? statusFilter;
  String? typeFilter;
  bool mineOnly = false;
  int? currentUserId;

  List<Activity> get allActivities => _all;

  int get pendingCount => _all.where((a) => a.status == 'Pending').length;
  int get overdueCount => _all.where((a) => a.isOverdue).length;
  int get completedCount => _all.where((a) => a.status == 'Completed').length;

  List<Activity> get dueToday {
    final now = DateTime.now();
    return _all
        .where((a) =>
            a.status == 'Pending' &&
            a.deadline != null &&
            a.deadline!.year == now.year &&
            a.deadline!.month == now.month &&
            a.deadline!.day == now.day)
        .toList();
  }

  Future<void> fetchActivities() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      _all = await _service.getActivities();
      _applyFilters();
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void setStatusFilter(String? status) {
    statusFilter = status;
    _applyFilters();
    notifyListeners();
  }

  void setTypeFilter(String? type) {
    typeFilter = type;
    _applyFilters();
    notifyListeners();
  }

  void setMineOnly(bool mine, {int? userId}) {
    mineOnly = mine;
    currentUserId = userId;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    final filtered = _all.where((a) {
      final matchesStatus = statusFilter == null || a.status == statusFilter;
      final matchesType = typeFilter == null || a.type == typeFilter;
      final matchesMine = !mineOnly || (currentUserId != null && a.assignedTo == currentUserId);
      return matchesStatus && matchesType && matchesMine;
    }).toList();

    // Soonest deadline first; activities with no deadline sink to the end.
    filtered.sort((a, b) {
      final aDate = a.deadline ?? DateTime(9999);
      final bDate = b.deadline ?? DateTime(9999);
      return aDate.compareTo(bDate);
    });

    activities = filtered;
  }

  Future<bool> completeActivity(Activity activity) => _mutate(activity.id, () => _service.completeActivity(activity.id));

  Future<bool> cancelActivity(Activity activity) => _mutate(activity.id, () => _service.cancelActivity(activity.id));

  Future<bool> deleteActivityById(int id) async {
    try {
      await _service.deleteActivity(id);
      _all.removeWhere((a) => a.id == id);
      _applyFilters();
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> _mutate(int id, Future<Activity> Function() action) async {
    try {
      final updated = await action();
      final index = _all.indexWhere((a) => a.id == id);
      if (index >= 0) _all[index] = updated;
      _applyFilters();
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }
}
