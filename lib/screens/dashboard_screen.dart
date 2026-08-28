import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/dashboard_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'customer_detail_screen.dart';
import 'lead_detail_screen.dart';
import 'activity_detail_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => DashboardProvider(context.read<ApiClient>())..load(),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatefulWidget {
  const _DashboardView();

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  /// Keys of sections the user has collapsed. Static so the choice sticks
  /// when you leave the Dashboard and come back — the drawer rebuilds the
  /// screen from scratch each time, so instance state wouldn't survive.
  static final Set<String> _collapsed = <String>{};

  bool _isCollapsed(String key) => _collapsed.contains(key);

  void _toggle(String key) {
    setState(() {
      if (!_collapsed.remove(key)) _collapsed.add(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'dashboard'),
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<DashboardProvider>().load(),
        child: _buildBody(context, provider),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DashboardProvider provider) {
    if (provider.isLoading && provider.totalCustomers == 0 && provider.totalLeads == 0) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.errorMessage != null) errorBanner(provider.errorMessage!),

        _kpiGrid(provider),
        const SizedBox(height: 16),
        _notificationBanner(context, provider),
        const SizedBox(height: 20),

        _section(
          'growth',
          'Customer growth (last 6 months)',
          _growthChart(provider),
        ),

        _section(
          'stale',
          'Stale leads (${provider.staleLeads.length})',
          provider.staleLeads.isEmpty
              ? _emptyHint('No stale leads — nice work keeping the pipeline moving.')
              : Column(
                  children: provider.staleLeads
                      .map((lead) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(backgroundColor: leadStatusColor(lead.status), child: const Icon(Icons.schedule, color: Colors.white, size: 18)),
                              title: Text(lead.name),
                              subtitle: Text('${lead.status} · last moved ${formatDate(lead.statusChangedAt ?? lead.createdAt)}'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: lead.id))),
                            ),
                          ))
                      .toList(),
                ),
        ),

        _section(
          'upcoming',
          'Upcoming activities',
          provider.upcomingActivities.isEmpty
              ? _emptyHint('Nothing pending with a deadline.')
              : Column(
                  children: provider.upcomingActivities
                      .map((activity) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
                              title: Text(activity.subject),
                              subtitle: Text('Due ${formatDateTime(activity.deadline)}'),
                              trailing: activity.isOverdue
                                  ? const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20)
                                  : null,
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id))),
                            ),
                          ))
                      .toList(),
                ),
        ),

        _section(
          'recent',
          'Recent customers',
          provider.recentCustomers.isEmpty
              ? _emptyHint('No customers yet.')
              : Column(
                  children: provider.recentCustomers
                      .map((customer) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: kPrimaryColor,
                                child: Text(customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white)),
                              ),
                              title: Text(customer.name),
                              subtitle: Text('Added ${formatDate(customer.createdAt)}'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: customer.id))),
                            ),
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }

  Widget _kpiGrid(DashboardProvider provider) {
    final items = [
      ('Customers', provider.totalCustomers.toString(), Icons.business_outlined, kPrimaryColor),
      ('Leads', provider.totalLeads.toString(), Icons.trending_up, const Color(0xFF2563EB)),
      ('Won', provider.leadCountByStatus('Won').toString(), Icons.emoji_events_outlined, const Color(0xFF059669)),
      ('Qualified', provider.leadCountByStatus('Qualified').toString(), Icons.thumb_up_outlined, const Color(0xFFCA8A04)),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.2,
      children: items
          .map((item) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      CircleAvatar(backgroundColor: item.$4.withValues(alpha: 0.15), child: Icon(item.$3, color: item.$4, size: 20)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.$2, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            Text(item.$1, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _notificationBanner(BuildContext context, DashboardProvider provider) {
    if (provider.overdueCount == 0 && provider.dueTodayCount == 0 && provider.staleLeads.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFFDE68A))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (provider.overdueCount > 0) Text('⚠ ${provider.overdueCount} overdue ${provider.overdueCount == 1 ? 'activity' : 'activities'}', style: const TextStyle(color: Color(0xFF92400E))),
          if (provider.dueTodayCount > 0) Text('📅 ${provider.dueTodayCount} due today', style: const TextStyle(color: Color(0xFF92400E))),
          if (provider.staleLeads.isNotEmpty) Text('🐌 ${provider.staleLeads.length} stale ${provider.staleLeads.length == 1 ? 'lead' : 'leads'}', style: const TextStyle(color: Color(0xFF92400E))),
        ],
      ),
    );
  }

  Widget _growthChart(DashboardProvider provider) {
    final data = provider.customerGrowth;
    final maxCount = data.map((e) => e.value).fold(0, (a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: data.map((entry) {
              final heightFraction = maxCount == 0 ? 0.0 : entry.value / maxCount;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('${entry.value}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Container(
                        height: 80 * heightFraction + 4,
                        decoration: BoxDecoration(color: kPrimaryColor, borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(height: 6),
                      Text(entry.key, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  /// A section with a tappable header that collapses/expands its body.
  /// Trailing spacing lives here so a collapsed section still leaves a
  /// consistent gap before the next one.
  Widget _section(String key, String title, Widget child) {
    final collapsed = _isCollapsed(key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _toggle(key),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2937))),
                ),
                Icon(collapsed ? Icons.expand_more : Icons.expand_less, size: 22, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (!collapsed) child,
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _emptyHint(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(text, style: const TextStyle(color: Colors.grey)),
    );
  }
}
