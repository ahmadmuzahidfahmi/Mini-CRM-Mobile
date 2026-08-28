import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/contact.dart';
import '../models/customer.dart';
import '../models/lead.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../services/contact_service.dart';
import '../services/customer_service.dart';
import '../services/lead_service.dart';

class ContactDetailProvider extends ChangeNotifier {
  final ContactService _contactService;
  final CustomerService _customerService;
  final LeadService _leadService;
  final ActivityService _activityService;

  ContactDetailProvider(ApiClient client)
      : _contactService = ContactService(client),
        _customerService = CustomerService(client),
        _leadService = LeadService(client),
        _activityService = ActivityService(client);

  Contact? contact;
  Customer? company;
  List<Lead> companyLeads = [];
  List<Activity> activities = [];

  bool isLoading = false;
  bool isSaving = false;
  bool isDeleting = false;
  String? errorMessage;

  Future<void> load(int contactId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      contact = await _contactService.getContact(contactId);

      // company / companyLeads / activities are all "nice to have" —
      // none of them should block showing the contact itself if one of
      // them fails.
      final companyId = contact!.companyId;
      final results = await Future.wait([
        companyId != null ? _safeCustomer(companyId) : Future.value(null),
        companyId != null ? _safeLeads(companyId) : Future.value(<Lead>[]),
        _safeActivities(contactId),
      ]);

      company = results[0] as Customer?;
      companyLeads = results[1] as List<Lead>;
      activities = results[2] as List<Activity>;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Returning null on failure from a plain .catchError on a
  /// `Future<Customer>` would trip null-safety at runtime (the Future's
  /// static type is non-nullable) — these small wrappers give each
  /// "nice to have" lookup its own properly-nullable/empty fallback type.
  Future<Customer?> _safeCustomer(int id) async {
    try {
      return await _customerService.getCustomer(id);
    } catch (_) {
      return null;
    }
  }

  Future<List<Lead>> _safeLeads(int companyId) async {
    try {
      return await _leadService.getLeadsForCustomer(companyId);
    } catch (_) {
      return [];
    }
  }

  Future<List<Activity>> _safeActivities(int contactId) async {
    try {
      return await _activityService.getActivities(contactId: contactId);
    } catch (_) {
      return [];
    }
  }

  Future<bool> updateContact(Contact updated) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      contact = await _contactService.updateContact(updated.id, updated);
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteContact() async {
    if (contact == null) return false;

    isDeleting = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _contactService.deleteContact(contact!.id);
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
