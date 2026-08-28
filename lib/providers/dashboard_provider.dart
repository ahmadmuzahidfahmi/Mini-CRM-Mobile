import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/customer.dart';
import '../models/lead.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../services/customer_service.dart';
import '../services/lead_service.dart';

/// Mirrors DashboardController@index on the Laravel side, but computed
/// entirely client-side from the same customers/leads/activities the API
/// already exposes — there's no dedicated /api/dashboard endpoint.
class DashboardProvider extends ChangeNotifier {
  final CustomerService _customerService;
  final LeadService _leadService;
  final ActivityService _activityService;

  DashboardProvider(ApiClient client)
      : _customerService = CustomerService(client),
        _leadService = LeadService(client),
        _activityService = ActivityService(client);

  bool isLoading = false;
  String? errorMessage;

  List<Customer> _customers = [];
  List<Lead> _leads = [];
  List<Activity> _activities = [];

  int get totalCustomers => _customers.length;
  int get totalLeads => _leads.length;

  int leadCountByStatus(String status) => _leads.where((l) => l.status == status).length;

  List<Lead> get staleLeads {
    final stale = _leads.where((l) => l.isStale).toList();
    stale.sort((a, b) => (a.statusChangedAt ?? a.createdAt ?? DateTime(0))
        .compareTo(b.statusChangedAt ?? b.createdAt ?? DateTime(0)));
    return stale;
  }

  List<Customer> get recentCustomers {
    final sorted = [..._customers]
      ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return sorted.take(5).toList();
  }

  List<Activity> get upcomingActivities {
    final upcoming = _activities.where((a) => a.status == 'Pending' && a.deadline != null).toList()
      ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
    return upcoming.take(5).toList();
  }

  List<Activity> get recentActivities {
    final sorted = [..._activities]..sort((a, b) => b.id.compareTo(a.id));
    return sorted.take(5).toList();
  }

  int get overdueCount => _activities.where((a) => a.isOverdue).length;
  int get dueTodayCount {
    final now = DateTime.now();
    return _activities
        .where((a) =>
            a.status == 'Pending' &&
            a.deadline != null &&
            a.deadline!.year == now.year &&
            a.deadline!.month == now.month &&
            a.deadline!.day == now.day)
        .length;
  }

  /// Trailing 6 months of customer signups: (label, count) pairs, oldest
  /// first — a simplified, mobile-sized version of the web dashboard's
  /// 12-month cumulative growth chart.
  List<MapEntry<String, int>> get customerGrowth {
    final now = DateTime.now();
    final months = List.generate(6, (i) => DateTime(now.year, now.month - (5 - i), 1));

    return months.map((month) {
      final count = _customers.where((c) {
        final created = c.createdAt;
        return created != null && created.year == month.year && created.month == month.month;
      }).length;
      return MapEntry(_monthLabel(month), count);
    }).toList();
  }

  String _monthLabel(DateTime date) {
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' //
    ];
    return names[date.month - 1];
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _customerService.getAllCustomers(),
        _leadService.getAllLeads(),
        _activityService.getActivities(),
      ]);

      _customers = results[0] as List<Customer>;
      _leads = results[1] as List<Lead>;
      _activities = results[2] as List<Activity>;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
