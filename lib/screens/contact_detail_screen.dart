import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/contact.dart';
import '../providers/auth_provider.dart';
import '../providers/contact_detail_provider.dart';
import '../providers/contact_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/attachments_section.dart';
import '../widgets/email_compose_dialog.dart';
import 'activity_create_screen.dart';
import 'activity_detail_screen.dart';
import 'lead_detail_screen.dart';

class ContactDetailScreen extends StatelessWidget {
  final int contactId;

  const ContactDetailScreen({super.key, required this.contactId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ContactDetailProvider(context.read<ApiClient>())..load(contactId),
      child: const _ContactDetailView(),
    );
  }
}

class _ContactDetailView extends StatefulWidget {
  const _ContactDetailView();

  @override
  State<_ContactDetailView> createState() => _ContactDetailViewState();
}

class _ContactDetailViewState extends State<_ContactDetailView> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _roleController;

  void _startEditing(Contact contact) {
    _nameController = TextEditingController(text: contact.name);
    _emailController = TextEditingController(text: contact.email ?? '');
    _phoneController = TextEditingController(text: contact.phone ?? '');
    _roleController = TextEditingController(text: contact.role ?? '');
    setState(() => _isEditing = true);
  }

  Future<void> _saveEdits(Contact original) async {
    if (!_formKey.currentState!.validate()) return;

    final updated = Contact(
      id: original.id,
      name: _nameController.text.trim(),
      email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
      phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      role: _roleController.text.trim().isEmpty ? null : _roleController.text.trim(),
      companyId: original.companyId,
    );

    final success = await context.read<ContactDetailProvider>().updateContact(updated);

    if (success && mounted) {
      setState(() => _isEditing = false);
      if (context.mounted) context.read<ContactProvider>().fetchContacts();
    }
  }

  Future<void> _confirmDelete(Contact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete contact?'),
        content: Text('This will delete "${contact.name}". This cannot be undone from the app.'),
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

    final success = await context.read<ContactDetailProvider>().deleteContact();
    if (success && mounted) {
      context.read<ContactProvider>().fetchContacts();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ContactDetailProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      appBar: AppBar(
        title: Text(provider.contact?.name ?? 'Contact'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (provider.contact?.email != null)
            IconButton(
              icon: const Icon(Icons.email_outlined),
              tooltip: 'Send email',
              onPressed: () => showEmailComposeDialog(context, recipientLabel: provider.contact!.name, contactId: provider.contact!.id),
            ),
          if (provider.contact != null && !_isEditing && canWrite)
            IconButton(icon: const Icon(Icons.edit), onPressed: () => _startEditing(provider.contact!)),
          if (provider.contact != null && canWrite)
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: provider.isDeleting ? null : () => _confirmDelete(provider.contact!)),
        ],
      ),
      body: _buildBody(context, provider, canWrite),
    );
  }

  Widget _buildBody(BuildContext context, ContactDetailProvider provider, bool canWrite) {
    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    if (provider.errorMessage != null && provider.contact == null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(provider.errorMessage!, style: const TextStyle(color: Colors.red))));
    }

    final contact = provider.contact;
    if (contact == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.errorMessage != null) errorBanner(provider.errorMessage!),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _isEditing ? _buildEditForm(contact, provider) : _buildInfoView(contact, provider),
          ),
        ),

        const SizedBox(height: 16),
        _sectionHeader('Leads at this company (${provider.companyLeads.length})'),
        if (provider.companyLeads.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No leads yet.', style: TextStyle(color: Colors.grey)))
        else
          ...provider.companyLeads.map((lead) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(lead.name),
                  subtitle: Text(lead.source ?? 'No source'),
                  trailing: Chip(label: Text(lead.status, style: const TextStyle(fontSize: 11)), padding: EdgeInsets.zero),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: lead.id))),
                ),
              )),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionHeader('Activities (${provider.activities.length})'),
            if (canWrite)
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log'),
                onPressed: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => ActivityCreateScreen(contactId: contact.id)),
                  );
                  if (created == true && context.mounted) context.read<ContactDetailProvider>().load(contact.id);
                },
              ),
          ],
        ),
        if (provider.activities.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No activities logged yet.', style: TextStyle(color: Colors.grey)))
        else
          ...provider.activities.map((activity) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
                  title: Text(activity.subject),
                  subtitle: Text('${activity.status} · Due ${formatDate(activity.deadline)}'),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailScreen(activityId: activity.id)));
                    if (context.mounted) context.read<ContactDetailProvider>().load(contact.id);
                  },
                ),
              )),

        const SizedBox(height: 16),
        AttachmentsSection(entityType: 'Contacts', entityId: contact.id, canWrite: canWrite),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2937))),
    );
  }

  Widget _buildInfoView(Contact contact, ContactDetailProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: kPrimaryColor,
              child: Text(contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white, fontSize: 20)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(contact.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  if (contact.role != null) Text(contact.role!, style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 32),
        _infoRow(Icons.business_outlined, provider.company?.name ?? 'No company linked'),
        const SizedBox(height: 8),
        emailInfoRow(context, contact.email),
        const SizedBox(height: 8),
        phoneInfoRow(context, contact.phone),
      ],
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(children: [Icon(icon, size: 18, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(text))]);
  }

  Widget _buildEditForm(Contact contact, ContactDetailProvider provider) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Contact Name', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _roleController,
            decoration: const InputDecoration(labelText: 'Role', border: OutlineInputBorder()),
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
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: () => setState(() => _isEditing = false), child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: provider.isSaving ? null : () => _saveEdits(contact),
                  style: ElevatedButton.styleFrom(backgroundColor: kPrimaryColor, foregroundColor: Colors.white),
                  child: provider.isSaving
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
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
