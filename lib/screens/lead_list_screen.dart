import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/lead_provider.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'lead_create_screen.dart';
import 'lead_detail_screen.dart';
import 'lead_kanban_screen.dart';

class LeadListScreen extends StatefulWidget {
  const LeadListScreen({super.key});

  @override
  State<LeadListScreen> createState() => _LeadListScreenState();
}

class _LeadListScreenState extends State<LeadListScreen> {
  bool _kanbanView = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LeadProvider>().fetchLeads();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'leads'),
      appBar: AppBar(
        title: const Text('Leads'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(_kanbanView ? Icons.view_list_outlined : Icons.view_kanban_outlined),
            tooltip: _kanbanView ? 'List view' : 'Kanban view',
            onPressed: () => setState(() => _kanbanView = !_kanbanView),
          ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              backgroundColor: kPrimaryColor,
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const LeadCreateScreen()),
                );
                if (created == true && context.mounted) {
                  context.read<LeadProvider>().fetchLeads();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: Column(
        children: [
          if (!_kanbanView) _buildFilterBar(provider),
          Expanded(
            child: _kanbanView ? const LeadKanbanScreen() : _buildListBody(provider),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(LeadProvider provider) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search leads…',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: provider.setSearchQuery,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('All', provider.statusFilter == null, () => provider.setStatusFilter(null)),
                      ...kLeadStatuses.map(
                        (status) => _filterChip(status, provider.statusFilter == status, () => provider.setStatusFilter(status)),
                      ),
                    ],
                  ),
                ),
              ),
              if (provider.sources.isNotEmpty)
                PopupMenuButton<String?>(
                  icon: const Icon(Icons.filter_alt_outlined, color: Colors.grey),
                  tooltip: 'Filter by source',
                  onSelected: provider.setSourceFilter,
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: null, child: Text('All sources')),
                    ...provider.sources.map((s) => PopupMenuItem(value: s, child: Text(s))),
                  ],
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

  Widget _buildListBody(LeadProvider provider) {
    if (provider.isLoading && provider.allLeads.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.allLeads.isEmpty) {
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

    if (provider.leads.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 100),
          Center(child: Text('No leads found. Tap + to create one.')),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => context.read<LeadProvider>().fetchLeads(),
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: provider.leads.length,
        itemBuilder: (context, index) {
          final lead = provider.leads[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: leadStatusColor(lead.status),
                child: const Icon(Icons.trending_up, color: Colors.white, size: 18),
              ),
              title: Text(lead.name),
              subtitle: Text(
                lead.estimatedValue != null ? formatCurrency(lead.estimatedValue) : (lead.source ?? 'No source'),
              ),
              trailing: Chip(
                label: Text(lead.status, style: const TextStyle(fontSize: 11, color: Colors.white)),
                backgroundColor: leadStatusColor(lead.status),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: lead.id)),
                );
                if (context.mounted) {
                  context.read<LeadProvider>().fetchLeads();
                }
              },
            ),
          );
        },
      ),
    );
  }
}
