import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/activity_provider.dart';
import '../providers/auth_provider.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'activity_create_screen.dart';
import 'activity_detail_screen.dart';

class ActivityListScreen extends StatefulWidget {
  const ActivityListScreen({super.key});

  @override
  State<ActivityListScreen> createState() => _ActivityListScreenState();
}

class _ActivityListScreenState extends State<ActivityListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ActivityProvider>().fetchActivities();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityProvider>();
    final auth = context.watch<AuthProvider>();
    final canWrite = auth.currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'activities'),
      appBar: AppBar(
        title: const Text('Activities'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              backgroundColor: kPrimaryColor,
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const ActivityCreateScreen()),
                );
                if (created == true && context.mounted) {
                  context.read<ActivityProvider>().fetchActivities();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: Column(
        children: [
          _buildKpiRow(provider),
          _buildFilterBar(provider, auth),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<ActivityProvider>().fetchActivities(),
              child: _buildBody(context, provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiRow(ActivityProvider provider) {
    Widget stat(String label, int value, Color color) => Expanded(
          child: Column(
            children: [
              Text('$value', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        );

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          stat('Pending', provider.pendingCount, const Color(0xFFCA8A04)),
          stat('Overdue', provider.overdueCount, Colors.red),
          stat('Completed', provider.completedCount, const Color(0xFF059669)),
          stat('Due today', provider.dueToday.length, kPrimaryColor),
        ],
      ),
    );
  }

  Widget _buildFilterBar(ActivityProvider provider, AuthProvider auth) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip('All', provider.statusFilter == null, () => provider.setStatusFilter(null)),
                ...kActivityStatuses.map((s) => _filterChip(s, provider.statusFilter == s, () => provider.setStatusFilter(s))),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Mine', style: TextStyle(fontSize: 12)),
                  selected: provider.mineOnly,
                  selectedColor: kPrimaryColor,
                  labelStyle: TextStyle(color: provider.mineOnly ? Colors.white : Colors.black87),
                  onSelected: (value) => provider.setMineOnly(value, userId: auth.currentUser?.id),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('All types', provider.typeFilter == null, () => provider.setTypeFilter(null)),
                      ...kActivityTypes.map((t) => _filterChip(t, provider.typeFilter == t, () => provider.setTypeFilter(t))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: kPrimaryColor,
        labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ActivityProvider provider) {
    if (provider.isLoading && provider.allActivities.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.allActivities.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 100),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(provider.errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 8),
                const Text('Pull down to retry', style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ],
      );
    }

    if (provider.activities.isEmpty) {
      return ListView(children: const [SizedBox(height: 100), Center(child: Text('No activities found.'))]);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: provider.activities.length,
      itemBuilder: (context, index) {
        final activity = provider.activities[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: activityStatusColor(activity.status),
              child: Icon(activityTypeIcon(activity.type), color: Colors.white, size: 18),
            ),
            title: Text(activity.subject),
            subtitle: Text(activity.deadline != null ? 'Due ${formatDateTime(activity.deadline)}' : activity.type),
            trailing: activity.isOverdue
                ? const Icon(Icons.warning_amber_rounded, color: Colors.red)
                : Chip(
                    label: Text(activity.status, style: const TextStyle(fontSize: 11, color: Colors.white)),
                    backgroundColor: activityStatusColor(activity.status),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id)));
              if (context.mounted) context.read<ActivityProvider>().fetchActivities();
            },
          ),
        );
      },
    );
  }
}
