import 'package:flutter/foundation.dart';
import '../models/customer.dart';
import '../services/api_client.dart';
import '../services/customer_service.dart';

class CustomerProvider extends ChangeNotifier {
  final CustomerService _service;

  CustomerProvider(ApiClient client) : _service = CustomerService(client);

  List<Customer> _all = [];
  List<Customer> customers = [];
  bool isLoading = false;
  String? errorMessage;

  String searchQuery = '';
  String? statusFilter; // null = All
  String sortBy = 'newest'; // newest, oldest, name_asc, name_desc

  /// Unfiltered — used by other screens (Lead/Contact/Activity create
  /// pickers, Dashboard stats) that need every customer regardless of
  /// whatever search/filter is currently active on the Customers tab.
  List<Customer> get allCustomers => _all;

  Future<void> fetchCustomers() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      // Fetches every page — the API has no server-side search/status
      // filter for customers, so this mirrors the web app's filtering
      // entirely client-side.
      _all = await _service.getAllCustomers();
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

  void setStatusFilter(String? status) {
    statusFilter = status;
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
      final matchesSearch = query.isEmpty ||
          c.name.toLowerCase().contains(query) ||
          (c.email?.toLowerCase().contains(query) ?? false) ||
          (c.phone?.toLowerCase().contains(query) ?? false);
      final matchesStatus = statusFilter == null || c.status == statusFilter;
      return matchesSearch && matchesStatus;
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

    customers = filtered;
  }

  DateTime _dateOrEpoch(DateTime? value) => value ?? DateTime.fromMillisecondsSinceEpoch(0);
}
