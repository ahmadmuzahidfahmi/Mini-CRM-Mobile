import 'package:flutter/foundation.dart';
import '../models/contact.dart';
import '../services/api_client.dart';
import '../services/contact_service.dart';

class ContactProvider extends ChangeNotifier {
  final ContactService _service;

  ContactProvider(ApiClient client) : _service = ContactService(client);

  List<Contact> _all = [];
  List<Contact> contacts = [];
  bool isLoading = false;
  String? errorMessage;

  String searchQuery = '';
  String sortBy = 'newest'; // newest, oldest, name_asc, name_desc

  List<Contact> get allContacts => _all;

  Future<void> fetchContacts() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      _all = await _service.getContacts();
      _applyFilters();
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setSortBy(String sort) {
    sortBy = sort;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    final query = searchQuery.trim().toLowerCase();

    final filtered = _all.where((c) {
      return query.isEmpty ||
          c.name.toLowerCase().contains(query) ||
          (c.email?.toLowerCase().contains(query) ?? false) ||
          (c.role?.toLowerCase().contains(query) ?? false) ||
          (c.phone?.toLowerCase().contains(query) ?? false);
    }).toList();

    switch (sortBy) {
      case 'oldest':
        filtered.sort((a, b) => _dateOrEpoch(a.createdAt).compareTo(_dateOrEpoch(b.createdAt)));
        break;
      case 'name_asc':
        filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case 'name_desc':
        filtered.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case 'newest':
      default:
        filtered.sort((a, b) => _dateOrEpoch(b.createdAt).compareTo(_dateOrEpoch(a.createdAt)));
    }

    contacts = filtered;
  }

  DateTime _dateOrEpoch(DateTime? value) => value ?? DateTime.fromMillisecondsSinceEpoch(0);
}
