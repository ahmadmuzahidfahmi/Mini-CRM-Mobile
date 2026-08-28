import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/lead_detail_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/attachments_section.dart';
import 'activity_create_screen.dart';
import 'activity_detail_screen.dart';

class LeadDetailScreen extends StatelessWidget {
  final int leadId;

  const LeadDetailScreen({super.key, required this.leadId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LeadDetailProvider(context.read<ApiClient>())..load(leadId),
      child: const _LeadDetailView(),
    );
  }
}

class _LeadDetailView extends StatefulWidget {
  const _LeadDetailView();

  @override
  State<_LeadDetailView> createState() => _LeadDetailViewState();
}

class _LeadDetailViewState extends State<_LeadDetailView> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _sourceController;
  late TextEditingController _valueController;
  String? _status;

  static const _statusOptions = ['New', 'Contacted', 'Qualified', 'Won', 'Lost'];

  void _startEditing() {
    final lead = context.read<LeadDetailProvider>().lead!;
    _nameController = TextEditingController(text: lead.name);
    _sourceController = TextEditingController(text: lead.source ?? '');
    _valueController = TextEditingController(
      text: lead.estimatedValue != null ? lead.estimatedValue!.toStringAsFixed(2) : '',
    );
    _status = _statusOptions.contains(lead.status) ? lead.status : _statusOptions.first;
    setState(() => _isEditing = true);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await context.read<LeadDetailProvider>().updateLead(
          name: _nameController.text.trim(),
          source: _sourceController.text.trim().isEmpty ? null : _sourceController.text.trim(),
          status: _status!,
          estimatedValue: double.tryParse(_valueController.text.trim()),
        );

    if (success && mounted) {
      setState(() => _isEditing = false);
    }
  }

  Future<void> _confirmDelete() async {
    final lead = context.read<LeadDetailProvider>().lead!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete lead?'),
        content: Text('This will delete "${lead.name}". This cannot be undone from the app.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final success = await context.read<LeadDetailProvider>().deleteLead();
    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadDetailProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: Text(provider.lead?.name ?? 'Lead'),
        backgroundColor: const Color(0xFF0891B2),
        foregroundColor: Colors.white,
        actions: [
          if (provider.lead != null && !_isEditing && canWrite)
            IconButton(icon: const Icon(Icons.edit), onPressed: _startEditing),
          if (provider.lead != null && canWrite)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: provider.isDeleting ? null : _confirmDelete,
            ),
        ],
      ),
      body: _buildBody(context, provider, canWrite),
    );
  }

  Widget _buildBody(BuildContext context, LeadDetailProvider provider, bool canWrite) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.lead == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(provider.errorMessage!, style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    final lead = provider.lead;
    if (lead == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.errorMessage != null) errorBanner(provider.errorMessage!),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _isEditing ? _buildEditForm(provider) : _buildInfoView(provider),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Activities (${provider.activities.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2937))),
            if (canWrite)
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log'),
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => ActivityCreateScreen(leadId: lead.id)),
                  );
                  if (created == true && context.mounted) {
                    context.read<LeadDetailProvider>().load(lead.id);
                  }
                },
              ),
          ],
        ),
        if (provider.activities.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No activities logged for this lead yet.', style: TextStyle(color: Colors.grey)),
          )
        else
          ...provider.activities.map((activity) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
                  title: Text(activity.subject),
                  subtitle: Text('${activity.status} · Due ${formatDate(activity.deadline)}'),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id)),
                    );
                    if (context.mounted) context.read<LeadDetailProvider>().load(lead.id);
                  },
                ),
              )),

        const SizedBox(height: 16),
        AttachmentsSection(entityType: 'Leads', entityId: lead.id, canWrite: canWrite),
      ],
    );
  }

  Widget _buildInfoView(LeadDetailProvider provider) {
    final lead = provider.lead!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lead.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Chip(label: Text(lead.status), padding: EdgeInsets.zero, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        const Divider(height: 32),
        _row(Icons.business_outlined, provider.company?.name ?? 'No customer linked'),
        const SizedBox(height: 8),
        _row(Icons.source_outlined, lead.source ?? 'No source'),
        const SizedBox(height: 8),
        _row(
          Icons.payments_outlined,
          lead.estimatedValue != null ? 'RM ${lead.estimatedValue!.toStringAsFixed(2)}' : 'No estimated value',
        ),
      ],
    );
  }

  Widget _row(IconData icon, String text) {
    return Row(children: [Icon(icon, size: 18, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(text))]);
  }

  Widget _buildEditForm(LeadDetailProvider provider) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Lead Name', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _sourceController,
            decoration: const InputDecoration(labelText: 'Source', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _valueController,
            decoration: const InputDecoration(labelText: 'Estimated Value (RM)', border: OutlineInputBorder()),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            // Empty clears the value — that's a legitimate edit. But
            // anything typed in has to actually parse as a number, or
            // it'd otherwise silently save as null (a stray comma, a
            // currency symbol, or a decimal-comma from certain keyboard
            // locales all fail double.tryParse) and look like the edit
            // was ignored.
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              if (double.tryParse(v.trim()) == null) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
            items: _statusOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (value) => setState(() => _status = value),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _isEditing = false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: provider.isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0891B2), foregroundColor: Colors.white),
                  child: provider.isSaving
                      ? const SizedBox(
                          height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
