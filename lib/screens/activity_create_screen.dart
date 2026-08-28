import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/contact.dart';
import '../models/lead.dart';
import '../providers/activity_provider.dart';
import '../providers/contact_provider.dart';
import '../providers/lead_provider.dart';
import '../services/activity_service.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';

/// If leadId or contactId is passed in, the activity is created already
/// linked to that record (used from Lead/Contact/Customer detail's "Log
/// Activity" action) and the link picker below is skipped. Otherwise
/// (opened from the standalone Activities tab) the user must pick either
/// a Lead or a Contact — the API rejects an activity linked to neither.
///
/// initialDeadline pre-fills the deadline field — used when opened from a
/// tapped day on the Calendar. The user can still change it before saving.
class ActivityCreateScreen extends StatefulWidget {
  final int? leadId;
  final int? contactId;
  final DateTime? initialDeadline;

  const ActivityCreateScreen({
    super.key,
    this.leadId,
    this.contactId,
    this.initialDeadline,
  });

  @override
  State<ActivityCreateScreen> createState() => _ActivityCreateScreenState();
}

class _ActivityCreateScreenState extends State<ActivityCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _detailController = TextEditingController();
  String _type = 'Call';
  late DateTime? _deadline = widget.initialDeadline;
  bool _isSaving = false;
  String? _errorMessage;

  // Only used when neither leadId nor contactId was passed in.
  late bool _linkToLead = widget.contactId == null;
  Lead? _selectedLead;
  Contact? _selectedContact;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.leadId == null && widget.contactId == null) {
        final leadProvider = context.read<LeadProvider>();
        final contactProvider = context.read<ContactProvider>();
        if (leadProvider.allLeads.isEmpty) leadProvider.fetchLeads();
        if (contactProvider.allContacts.isEmpty) contactProvider.fetchContacts();
      }
    });
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline ?? DateTime.now()),
    );
    if (time == null) return;

    setState(() => _deadline = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final leadId = widget.leadId ?? (_linkToLead ? _selectedLead?.id : null);
    final contactId = widget.contactId ?? (!_linkToLead ? _selectedContact?.id : null);

    if (leadId == null && contactId == null) {
      setState(() => _errorMessage = 'Please pick a Lead or a Contact to link this activity to.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final service = ActivityService(context.read<ApiClient>());
      await service.createActivity(
        type: _type,
        subject: _subjectController.text.trim(),
        detail: _detailController.text.trim().isEmpty ? null : _detailController.text.trim(),
        deadline: _deadline,
        leadId: leadId,
        contactId: contactId,
      );

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackgroundColor,
      appBar: AppBar(
        title: const Text('Log Activity'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null) errorBanner(_errorMessage!),

              if (widget.leadId == null && widget.contactId == null) ...[
                _buildLinkPicker(),
                const SizedBox(height: 16),
              ],

              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
                items: kActivityTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (value) => setState(() => _type = value!),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _subjectController,
                decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _detailController,
                decoration: const InputDecoration(labelText: 'Detail (optional)', border: OutlineInputBorder()),
                maxLines: 3,
              ),
              const SizedBox(height: 16),

              InkWell(
                onTap: _pickDeadline,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Deadline (optional)', border: OutlineInputBorder()),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_deadline != null ? formatDateTime(_deadline) : 'No deadline set'),
                      const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _isSaving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Log Activity'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLinkPicker() {
    final leads = context.watch<LeadProvider>().allLeads;
    final contacts = context.watch<ContactProvider>().allContacts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Link to Lead')),
            ButtonSegment(value: false, label: Text('Link to Contact')),
          ],
          selected: {_linkToLead},
          onSelectionChanged: (value) => setState(() => _linkToLead = value.first),
        ),
        const SizedBox(height: 12),
        if (_linkToLead)
          DropdownButtonFormField<Lead>(
            initialValue: _selectedLead,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Lead', border: OutlineInputBorder()),
            items: leads.map((l) => DropdownMenuItem(value: l, child: Text(l.name, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (value) => setState(() => _selectedLead = value),
          )
        else
          DropdownButtonFormField<Contact>(
            initialValue: _selectedContact,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Contact', border: OutlineInputBorder()),
            items: contacts.map((c) => DropdownMenuItem(value: c, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (value) => setState(() => _selectedContact = value),
          ),
      ],
    );
  }
}
