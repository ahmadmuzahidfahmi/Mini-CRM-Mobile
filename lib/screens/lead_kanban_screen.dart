import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/lead.dart';
import '../providers/auth_provider.dart';
import '../providers/lead_provider.dart';
import '../utils/ui_helpers.dart';
import 'lead_detail_screen.dart';

/// Groups leads by Status into draggable columns. Dropping a card on a
/// different column persists the status change via the same PUT the web
/// app's edit form uses. Card *position* within a column can't be
/// persisted — the API doesn't accept a Position field on write — so
/// columns are just sorted newest-first; see LeadProvider.groupedByStatus.
class LeadKanbanScreen extends StatelessWidget {
  const LeadKanbanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    if (provider.isLoading && provider.allLeads.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final grouped = provider.groupedByStatus;

    return RefreshIndicator(
      onRefresh: () => context.read<LeadProvider>().fetchLeads(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: kLeadStatuses
              .map((status) => _KanbanColumn(
                    status: status,
                    leads: grouped[status] ?? const [],
                    canWrite: canWrite,
                  ))
              .toList(),
        ),
      ),
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  final String status;
  final List<Lead> leads;
  final bool canWrite;

  const _KanbanColumn({required this.status, required this.leads, required this.canWrite});

  @override
  Widget build(BuildContext context) {
    return DragTarget<Lead>(
      onWillAcceptWithDetails: (details) => canWrite && details.data.status != status,
      onAcceptWithDetails: (details) => context.read<LeadProvider>().updateLeadStatus(details.data, status),
      builder: (context, candidateData, rejectedData) {
        final isTarget = candidateData.isNotEmpty;
        return Container(
          width: 260,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: isTarget ? leadStatusColor(status).withValues(alpha: 0.08) : const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isTarget ? leadStatusColor(status) : const Color(0xFFE5E7EB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: leadStatusColor(status),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(status, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: Colors.white,
                      child: Text('${leads.length}', style: TextStyle(fontSize: 11, color: leadStatusColor(status))),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(8),
                  itemCount: leads.length,
                  itemBuilder: (context, index) => _LeadCard(lead: leads[index], canWrite: canWrite),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LeadCard extends StatelessWidget {
  final Lead lead;
  final bool canWrite;

  const _LeadCard({required this.lead, required this.canWrite});

  @override
  Widget build(BuildContext context) {
    final card = Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        title: Text(lead.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          lead.estimatedValue != null ? formatCurrency(lead.estimatedValue) : (lead.source ?? 'No source'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: lead.id))),
      ),
    );

    if (!canWrite) return card;

    return LongPressDraggable<Lead>(
      data: lead,
      feedback: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 240, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: card),
      child: card,
    );
  }
}
