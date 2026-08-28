import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/contact.dart';
import '../models/customer.dart';
import '../providers/customer_provider.dart';
import '../services/api_client.dart';
import '../services/contact_service.dart';
import '../utils/ui_helpers.dart';

/// If companyId is passed in (opened via "Add Contact" from a Customer's
/// detail screen), the customer picker is preset and locked; otherwise
/// (opened from the standalone Contacts tab) the user must pick one —
/// Company_ID is required by the API.
class ContactCreateScreen extends StatefulWidget {
  final int? companyId;

  const ContactCreateScreen({super.key, this.companyId});

  @override
  State<ContactCreateScreen> createState() => _ContactCreateScreenState();
}

class _ContactCreateScreenState extends State<ContactCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _roleController = TextEditingController();
  Customer? _selectedCustomer;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<CustomerProvider>();
      if (provider.allCustomers.isEmpty) provider.fetchCustomers();
      if (widget.companyId != null) {
        final match = provider.allCustomers.where((c) => c.id == widget.companyId);
        if (match.isNotEmpty) setState(() => _selectedCustomer = match.first);
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCustomer == null) {
      setState(() => _errorMessage = 'Please select a customer for this contact.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final service = ContactService(context.read<ApiClient>());
      await service.createContact(Contact(
        id: 0,
        name: _nameController.text.trim(),
        email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        role: _roleController.text.trim().isEmpty ? null : _roleController.text.trim(),
        companyId: _selectedCustomer!.id,
      ));

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = context.watch<CustomerProvider>().allCustomers;
    final lockCustomer = widget.companyId != null;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      appBar: AppBar(
        title: const Text('New Contact'),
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

              DropdownButtonFormField<Customer>(
                initialValue: _selectedCustomer,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Customer', border: OutlineInputBorder()),
                items: customers.map((c) => DropdownMenuItem(value: c, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: lockCustomer ? null : (value) => setState(() => _selectedCustomer = value),
                validator: (_) => _selectedCustomer == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Contact Name', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _roleController,
                decoration: const InputDecoration(labelText: 'Role (optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email (optional)', border: OutlineInputBorder()),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Phone (optional)', border: OutlineInputBorder()),
                keyboardType: TextInputType.phone,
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
                    : const Text('Create Contact'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
