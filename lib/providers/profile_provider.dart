import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/lead.dart';
import '../models/user.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../services/lead_service.dart';
import '../services/profile_service.dart';

class ProfileProvider extends ChangeNotifier {
  final ProfileService _profileService;
  final LeadService _leadService;
  final ActivityService _activityService;

  ProfileProvider(ApiClient client)
      : _profileService = ProfileService(client),
        _leadService = LeadService(client),
        _activityService = ActivityService(client);

  AppUser? profile;
  List<Lead> myLeads = [];
  List<Activity> myPendingActivities = [];

  bool isLoading = false;
  String? errorMessage;

  bool isSavingProfile = false;
  String? profileError;

  bool isSavingPassword = false;
  String? passwordError;

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      profile = await _profileService.getProfile();
      await _loadMyWork(profile!.id);
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// "My Work" is computed client-side: the API has no assigned-to filter
  /// for leads, and pending-activities is just the same mine-only slice
  /// the Activities tab already derives locally. A failure here is
  /// swallowed — the editable profile fields are the primary content and
  /// shouldn't be blocked by a slow/failing list fetch.
  Future<void> _loadMyWork(int userId) async {
    try {
      final leads = await _leadService.getAllLeads();
      myLeads = leads
          .where((l) => l.assignedTo == userId && l.status != 'Won' && l.status != 'Lost')
          .toList()
        ..sort((a, b) => _leadRef(b).compareTo(_leadRef(a)));
      if (myLeads.length > 5) myLeads = myLeads.sublist(0, 5);
    } catch (_) {
      myLeads = [];
    }

    try {
      final activities = await _activityService.getActivities(status: 'Pending');
      myPendingActivities = activities.where((a) => a.assignedTo == userId).toList()
        ..sort((a, b) => _deadlineOrFuture(a.deadline).compareTo(_deadlineOrFuture(b.deadline)));
      if (myPendingActivities.length > 5) {
        myPendingActivities = myPendingActivities.sublist(0, 5);
      }
    } catch (_) {
      myPendingActivities = [];
    }
  }

  DateTime _leadRef(Lead l) =>
      l.statusChangedAt ?? l.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  DateTime _deadlineOrFuture(DateTime? d) => d ?? DateTime(9999);

  Future<bool> updateProfile({required String name, required String email}) async {
    isSavingProfile = true;
    profileError = null;
    notifyListeners();

    try {
      profile = await _profileService.updateProfile(name: name, email: email);
      return true;
    } catch (e) {
      profileError = e.toString();
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    isSavingPassword = true;
    passwordError = null;
    notifyListeners();

    try {
      await _profileService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      return true;
    } catch (e) {
      passwordError = e.toString();
      return false;
    } finally {
      isSavingPassword = false;
      notifyListeners();
    }
  }
}
