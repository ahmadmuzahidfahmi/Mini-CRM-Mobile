import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';
import '../providers/customer_provider.dart';
import '../services/api_client.dart';
import '../services/lead_service.dart';

class LeadCreateScreen extends StatefulWidget {
  const LeadCreateScreen({super.key});

  @override
  State<LeadCreateScreen> createState() => _LeadCreateScreenState();
}

class _LeadCreateScreenState extends State<LeadCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _sourceController = TextEditingController();
  final _valueController = TextEditingController();
  String _status = 'New';
  Customer? _selectedCustomer;
  bool _isSaving = false;
  String? _errorMessage;

  static const _statusOptions = ['New', 'Contacted', 'Qualified', 'Won', 'Lost'];

  @override
  void initState() {
    super.initState();
    // The picker needs every customer, not whatever page the Customers
    // tab happens to have loaded — fetch if that hasn't happened yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<CustomerProvider>();
      if (provider.allCustomers.isEmpty) provider.fetchCustomers();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sourceController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCustomer == null) {
      setState(() => _errorMessage = 'Please select a customer for this lead.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final leadService = LeadService(context.read<ApiClient>());
      await leadService.createLead(
        name: _nameController.text.trim(),
        companyId: _selectedCustomer!.id,
        source: _sourceController.text.trim().isEmpty ? null : _sourceController.text.trim(),
        status: _status,
        estimatedValue: double.tryParse(_valueController.text.trim()),
      );

      if (mounted) Navigator.of(context).pop(true); // true = "a lead was created, please refresh"
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final customers = customerProvider.allCustomers;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text('New Lead'),
        backgroundColor: const Color(0xFF0891B2),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(8)),
                  child: Text(_errorMessage!, style: const TextStyle(color: Color(0xFFB91C1C))),
                ),

              DropdownButtonFormField<Customer>(
                initialValue: _selectedCustomer,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Customer', border: OutlineInputBorder()),
                items: customers
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.name, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (value) => setState(() => _selectedCustomer = value),
                validator: (_) => _selectedCustomer == null ? 'Required' : null,
              ),
              if (customers.isEmpty && customerProvider.isLoading)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Loading customers…', style: TextStyle(fontSize: 12, color: Colors.grey)),
                )
              else if (customers.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'No customers yet — create one first from the Customers tab.',
                    style: TextStyle(fontSize: 12, color: Colors.orange),
                  ),
                ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Lead Name', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _sourceController,
                decoration: const InputDecoration(labelText: 'Source (optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _valueController,
                decoration: const InputDecoration(labelText: 'Estimated Value (RM, optional)', border: OutlineInputBorder()),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                // Empty is fine (no estimated value yet) — but anything
                // typed in must actually parse, or it'd silently be sent
                // as null instead of the number the user meant to enter.
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  if (double.tryParse(v.trim()) == null) return 'Enter a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                items: _statusOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (value) => setState(() => _status = value!),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0891B2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Create Lead'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
