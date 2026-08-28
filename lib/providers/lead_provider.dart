import 'package:flutter/foundation.dart';
import '../models/lead.dart';
import '../services/api_client.dart';
import '../services/lead_service.dart';

const kLeadStatuses = ['New', 'Contacted', 'Qualified', 'Won', 'Lost'];

class LeadProvider extends ChangeNotifier {
  final LeadService _service;

  LeadProvider(ApiClient client) : _service = LeadService(client);

  List<Lead> _all = [];
  List<Lead> leads = [];
  bool isLoading = false;
  String? errorMessage;

  String searchQuery = '';
  String? statusFilter;
  String? sourceFilter;

  List<Lead> get allLeads => _all;

  /// Every distinct Source value currently in use, for the filter dropdown
  /// — mirrors the web Leads index's dynamic source list.
  List<String> get sources =>
      _all.map((l) => l.source).whereType<String>().where((s) => s.isNotEmpty).toSet().toList()..sort();

  /// For the Kanban board: leads (respecting the current search/source
  /// filter, but not the status filter — a board needs every column)
  /// grouped by status, newest first within each column. Card position
  /// isn't persisted server-side (the API doesn't accept a Position
  /// field), so this ordering is the only ordering there is.
  Map<String, List<Lead>> get groupedByStatus {
    final query = searchQuery.trim().toLowerCase();
    final visible = _all.where((l) {
      final matchesSearch = query.isEmpty ||
          l.name.toLowerCase().contains(query) ||
          (l.source?.toLowerCase().contains(query) ?? false);
      final matchesSource = sourceFilter == null || l.source == sourceFilter;
      return matchesSearch && matchesSource;
    }).toList();

    final grouped = <String, List<Lead>>{for (final s in kLeadStatuses) s: []};
    for (final lead in visible) {
      (grouped[lead.status] ??= []).add(lead);
    }
    for (final list in grouped.values) {
      list.sort((a, b) => b.id.compareTo(a.id));
    }
    return grouped;
  }

  Future<void> fetchLeads() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      _all = await _service.getAllLeads();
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

  void setSourceFilter(String? source) {
    sourceFilter = source;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    final query = searchQuery.trim().toLowerCase();

    final filtered = _all.where((l) {
      final matchesSearch = query.isEmpty ||
          l.name.toLowerCase().contains(query) ||
          (l.source?.toLowerCase().contains(query) ?? false);
      final matchesStatus = statusFilter == null || l.status == statusFilter;
      final matchesSource = sourceFilter == null || l.source == sourceFilter;
      return matchesSearch && matchesStatus && matchesSource;
    }).toList();

    filtered.sort((a, b) => b.id.compareTo(a.id));
    leads = filtered;
  }

  /// Optimistically moves a lead to a new status locally (so a Kanban drag
  /// feels instant) then persists it; reverts and surfaces the error if
  /// the server call fails.
  Future<bool> updateLeadStatus(Lead lead, String newStatus) async {
    final index = _all.indexWhere((l) => l.id == lead.id);
    final previous = index >= 0 ? _all[index] : null;
    if (index >= 0) {
      _all[index] = _withStatus(lead, newStatus);
      _applyFilters();
      notifyListeners();
    }

    try {
      final updated = await _service.updateLead(lead.id, name: lead.name, source: lead.source, status: newStatus, estimatedValue: lead.estimatedValue);
      if (index >= 0) _all[index] = updated;
      _applyFilters();
      notifyListeners();
      return true;
    } catch (e) {
      if (index >= 0 && previous != null) _all[index] = previous;
      errorMessage = e.toString();
      _applyFilters();
      notifyListeners();
      return false;
    }
  }

  Lead _withStatus(Lead lead, String status) => Lead(
        id: lead.id,
        name: lead.name,
        source: lead.source,
        status: status,
        estimatedValue: lead.estimatedValue,
        companyId: lead.companyId,
        contactId: lead.contactId,
        assignedTo: lead.assignedTo,
        statusChangedAt: lead.statusChangedAt,
        createdAt: lead.createdAt,
      );
}
