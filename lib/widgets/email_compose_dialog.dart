import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_client.dart';
import '../services/email_service.dart';
import '../utils/ui_helpers.dart';

/// Shows the compose dialog and sends via POST /api/emails/send. Returns
/// true if the email was sent, so the calling screen can show a snackbar.
Future<bool> showEmailComposeDialog(
  BuildContext context, {
  required String recipientLabel,
  int? contactId,
  int? companyId,
  int? leadId,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _EmailComposeDialog(
      recipientLabel: recipientLabel,
      contactId: contactId,
      companyId: companyId,
      leadId: leadId,
    ),
  );
  return result ?? false;
}

class _EmailComposeDialog extends StatefulWidget {
  final String recipientLabel;
  final int? contactId;
  final int? companyId;
  final int? leadId;

  const _EmailComposeDialog({
    required this.recipientLabel,
    this.contactId,
    this.companyId,
    this.leadId,
  });

  @override
  State<_EmailComposeDialog> createState() => _EmailComposeDialogState();
}

class _EmailComposeDialogState extends State<_EmailComposeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _bodyController = TextEditingController();
  bool _isSending = false;
  String? _errorMessage;

  @override
  void dispose() {
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      final service = EmailService(context.read<ApiClient>());
      await service.sendEmail(
        contactId: widget.contactId,
        companyId: widget.companyId,
        leadId: widget.leadId,
        subject: _subjectController.text.trim(),
        body: _bodyController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Email ${widget.recipientLabel}'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null) errorBanner(_errorMessage!),
              TextFormField(
                controller: _subjectController,
                decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bodyController,
                decoration: const InputDecoration(labelText: 'Message', border: OutlineInputBorder()),
                maxLines: 5,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSending ? null : _send,
          style: ElevatedButton.styleFrom(backgroundColor: kPrimaryColor, foregroundColor: Colors.white),
          child: _isSending
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Send'),
        ),
      ],
    );
  }
}
