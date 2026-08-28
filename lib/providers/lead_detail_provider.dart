import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/lead.dart';
import '../models/customer.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../services/lead_service.dart';
import '../services/customer_service.dart';

class LeadDetailProvider extends ChangeNotifier {
  final LeadService _leadService;
  final CustomerService _customerService;
  final ActivityService _activityService;

  LeadDetailProvider(ApiClient client)
      : _leadService = LeadService(client),
        _customerService = CustomerService(client),
        _activityService = ActivityService(client);

  Lead? lead;
  Customer? company; // the lead's linked customer, looked up separately
  List<Activity> activities = [];
  bool isLoading = false;
  bool isSaving = false;
  bool isDeleting = false;
  String? errorMessage;

  Future<void> load(int leadId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      lead = await _leadService.getLead(leadId);

      // LeadResource only exposes company_id, not the customer's name —
      // fetch it separately so the screen can show something readable
      // instead of a bare number. Not fatal if this one call fails.
      if (lead!.companyId != null) {
        try {
          company = await _customerService.getCustomer(lead!.companyId!);
        } catch (_) {
          company = null;
        }
      }

      try {
        activities = await _activityService.getActivities(leadId: leadId);
      } catch (_) {
        activities = [];
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateLead({
    required String name,
    String? source,
    required String status,
    double? estimatedValue,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      lead = await _leadService.updateLead(
        lead!.id,
        name: name,
        source: source,
        status: status,
        estimatedValue: estimatedValue,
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

  Future<bool> deleteLead() async {
    if (lead == null) return false;

    isDeleting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _leadService.deleteLead(lead!.id);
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
