import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/customer.dart';
import '../models/lead.dart';
import '../models/contact.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../services/customer_service.dart';
import '../services/lead_service.dart';
import '../services/contact_service.dart';

class CustomerDetailProvider extends ChangeNotifier {
  final CustomerService _customerService;
  final LeadService _leadService;
  final ContactService _contactService;
  final ActivityService _activityService;

  CustomerDetailProvider(ApiClient client)
      : _customerService = CustomerService(client),
        _leadService = LeadService(client),
        _contactService = ContactService(client),
        _activityService = ActivityService(client);

  Customer? customer;
  List<Lead> leads = [];
  List<Contact> contacts = [];
  List<Activity> activities = [];

  bool isLoading = false;
  bool isSaving = false;
  bool isDeleting = false;
  String? errorMessage;

  Future<void> load(int customerId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      // Fetch all three concurrently rather than one after another —
      // meaningfully faster on a mobile connection, and none of the
      // three calls depend on another's result.
      final results = await Future.wait([
        _customerService.getCustomer(customerId),
        _leadService.getLeadsForCustomer(customerId),
        _contactService.getContactsForCustomer(customerId),
      ]);

      customer = results[0] as Customer;
      leads = results[1] as List<Lead>;
      contacts = results[2] as List<Contact>;

      // Activities only link to a Lead or a Contact, not directly to a
      // Company (the API doesn't accept Company_ID on create) — so "this
      // customer's activities" is the union across its leads and
      // contacts. Best-effort: shouldn't block the rest of the screen.
      try {
        activities = await _loadActivitiesForCustomer();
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

  Future<List<Activity>> _loadActivitiesForCustomer() async {
    final results = await Future.wait([
      ...leads.map((l) => _activityService.getActivities(leadId: l.id)),
      ...contacts.map((c) => _activityService.getActivities(contactId: c.id)),
    ]);

    final byId = <int, Activity>{};
    for (final list in results) {
      for (final activity in list) {
        byId[activity.id] = activity;
      }
    }
    final merged = byId.values.toList();
    merged.sort((a, b) => b.id.compareTo(a.id));
    return merged;
  }

  /// Returns true on success so the screen knows whether to close an
  /// edit form; errorMessage is set either way for display.
  Future<bool> updateCustomer(Customer updated) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      customer = await _customerService.updateCustomer(updated.id, updated);
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteCustomer() async {
    if (customer == null) return false;

    isDeleting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _customerService.deleteCustomer(customer!.id);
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
