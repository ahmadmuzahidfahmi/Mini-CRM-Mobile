import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';
import '../providers/auth_provider.dart';
import '../providers/customer_detail_provider.dart';
import '../providers/customer_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/attachments_section.dart';
import '../widgets/email_compose_dialog.dart';
import 'activity_create_screen.dart';
import 'activity_detail_screen.dart';
import 'contact_create_screen.dart';
import 'contact_detail_screen.dart';
import 'lead_create_screen.dart';
import 'lead_detail_screen.dart';

class CustomerDetailScreen extends StatelessWidget {
  final int customerId;

  const CustomerDetailScreen({super.key, required this.customerId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CustomerDetailProvider(context.read<ApiClient>())..load(customerId),
      child: const _CustomerDetailView(),
    );
  }
}

class _CustomerDetailView extends StatefulWidget {
  const _CustomerDetailView();

  @override
  State<_CustomerDetailView> createState() => _CustomerDetailViewState();
}

class _CustomerDetailViewState extends State<_CustomerDetailView> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  String? _status;

  static const _statusOptions = ['Active', 'Lead', 'Inactive'];

  void _startEditing(Customer customer) {
    _nameController = TextEditingController(text: customer.name);
    _emailController = TextEditingController(text: customer.email ?? '');
    _phoneController = TextEditingController(text: customer.phone ?? '');
    _status = _statusOptions.contains(customer.status) ? customer.status : _statusOptions.first;
    setState(() => _isEditing = true);
  }

  Future<void> _saveEdits(Customer original) async {
    if (!_formKey.currentState!.validate()) return;

    final updated = Customer(
      id: original.id,
      name: _nameController.text.trim(),
      email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
      phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      status: _status,
    );

    final success = await context.read<CustomerDetailProvider>().updateCustomer(updated);

    if (success && mounted) {
      setState(() => _isEditing = false);
      // Also refresh the list screen behind this one, so the edit shows
      // up immediately when the user navigates back, not just here.
      if (context.mounted) {
        context.read<CustomerProvider>().fetchCustomers();
      }
    }
  }

  Future<void> _confirmDelete(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete customer?'),
        content: Text('This will delete "${customer.name}". This cannot be undone from the app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final success = await context.read<CustomerDetailProvider>().deleteCustomer();

    if (success && mounted) {
      context.read<CustomerProvider>().fetchCustomers();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerDetailProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      appBar: AppBar(
        title: Text(provider.customer?.name ?? 'Customer'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (provider.customer?.email != null)
            IconButton(
              icon: const Icon(Icons.email_outlined),
              tooltip: 'Send email',
              onPressed: () => showEmailComposeDialog(context, recipientLabel: provider.customer!.name, companyId: provider.customer!.id),
            ),
          if (provider.customer != null && !_isEditing && canWrite)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => _startEditing(provider.customer!),
            ),
          if (provider.customer != null && canWrite)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: provider.isDeleting ? null : () => _confirmDelete(provider.customer!),
            ),
        ],
      ),
      body: _buildBody(context, provider, canWrite),
    );
  }

  Widget _buildBody(BuildContext context, CustomerDetailProvider provider, bool canWrite) {
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.customer == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(provider.errorMessage!, style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    final customer = provider.customer;
    if (customer == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.errorMessage != null) errorBanner(provider.errorMessage!),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _isEditing ? _buildEditForm(customer, provider) : _buildInfoView(customer),
          ),
        ),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionHeader('Leads (${provider.leads.length})'),
            if (canWrite)
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const LeadCreateScreen()),
                  );
                  if (created == true && context.mounted) context.read<CustomerDetailProvider>().load(customer.id);
                },
              ),
          ],
        ),
        if (provider.leads.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No leads for this customer yet.', style: TextStyle(color: Colors.grey)),
          )
        else
          ...provider.leads.map((lead) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(lead.name),
                  subtitle: Text(lead.source ?? 'No source'),
                  trailing: Chip(
                    label: Text(lead.status, style: const TextStyle(fontSize: 11, color: Colors.white)),
                    backgroundColor: leadStatusColor(lead.status),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: lead.id)));
                    if (context.mounted) context.read<CustomerDetailProvider>().load(customer.id);
                  },
                ),
              )),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionHeader('Contacts (${provider.contacts.length})'),
            if (canWrite)
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => ContactCreateScreen(companyId: customer.id)),
                  );
                  if (created == true && context.mounted) context.read<CustomerDetailProvider>().load(customer.id);
                },
              ),
          ],
        ),
        if (provider.contacts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No contacts for this customer yet.', style: TextStyle(color: Colors.grey)),
          )
        else
          ...provider.contacts.map((contact) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(contact.name),
                  subtitle: Text(contact.role ?? contact.email ?? 'No details'),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ContactDetailScreen(contactId: contact.id)));
                    if (context.mounted) context.read<CustomerDetailProvider>().load(customer.id);
                  },
                ),
              )),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionHeader('Activities (${provider.activities.length})'),
            if (canWrite && (provider.leads.isNotEmpty || provider.contacts.isNotEmpty))
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log'),
                onPressed: () => _logActivity(context, provider),
              ),
          ],
        ),
        if (provider.activities.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No activities logged for this customer yet.', style: TextStyle(color: Colors.grey)),
          )
        else
          ...provider.activities.map((activity) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
                  title: Text(activity.subject),
                  subtitle: Text('${activity.status} · Due ${formatDate(activity.deadline)}'),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id)));
                    if (context.mounted) context.read<CustomerDetailProvider>().load(customer.id);
                  },
                ),
              )),

        const SizedBox(height: 16),
        AttachmentsSection(entityType: 'Company', entityId: customer.id, canWrite: canWrite),
      ],
    );
  }

  /// An activity can only link to a Lead or a Contact (not directly to a
  /// Company), so this picks whichever this customer has — preferring
  /// its first lead — and pre-links to that.
  void _logActivity(BuildContext context, CustomerDetailProvider provider) async {
    final leadId = provider.leads.isNotEmpty ? provider.leads.first.id : null;
    final contactId = leadId == null && provider.contacts.isNotEmpty ? provider.contacts.first.id : null;

    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivityCreateScreen(leadId: leadId, contactId: contactId)),
    );
    if (created == true && context.mounted) {
      context.read<CustomerDetailProvider>().load(provider.customer!.id);
    }
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2937)),
    );
  }

  Widget _buildInfoView(Customer customer) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: kPrimaryColor,
              child: Text(
                customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white, fontSize: 20),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(customer.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  if (customer.status != null)
                    Chip(
                      label: Text(customer.status!, style: const TextStyle(fontSize: 11, color: Colors.white)),
                      backgroundColor: customerStatusColor(customer.status!),
                      padding: EdgeInsets.zero,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 32),
        emailInfoRow(context, customer.email),
        const SizedBox(height: 8),
        phoneInfoRow(context, customer.phone),
      ],
    );
  }

  Widget _buildEditForm(Customer customer, CustomerDetailProvider provider) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Company Name', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailController,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder()),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
            items: _statusOptions
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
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
                  onPressed: provider.isSaving ? null : () => _saveEdits(customer),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: provider.isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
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
