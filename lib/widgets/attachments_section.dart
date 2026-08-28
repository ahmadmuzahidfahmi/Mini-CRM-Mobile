import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';

import '../models/attachment.dart';
import '../providers/attachment_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';

/// Drop-in attachments block for a detail screen. [entityType] is one of
/// the web CRM's values — 'Company', 'Contacts', 'Leads', 'Activity'.
/// Every upload is stored on the VPS and mirrored to Google Drive by the
/// server; a row shows a warning when one of the two copies is missing.
class AttachmentsSection extends StatelessWidget {
  final String entityType;
  final int entityId;
  final bool canWrite;

  const AttachmentsSection({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.canWrite,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AttachmentProvider(
        context.read<ApiClient>(),
        entityType: entityType,
        entityId: entityId,
      )..load(),
      child: _AttachmentsBody(canWrite: canWrite),
    );
  }
}

class _AttachmentsBody extends StatelessWidget {
  final bool canWrite;

  const _AttachmentsBody({required this.canWrite});

  Future<void> _upload(BuildContext context) async {
    final provider = context.read<AttachmentProvider>();
    final message = await provider.pickAndUpload();
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _open(BuildContext context, Attachment attachment) async {
    final provider = context.read<AttachmentProvider>();
    final file = await provider.download(attachment);
    if (!context.mounted) return;
    if (file == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.errorMessage ?? 'Could not open the file.')),
      );
      return;
    }
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the file. ${result.message}')),
      );
    }
  }

  Future<void> _delete(BuildContext context, Attachment attachment) async {
    final choice = await showDialog<_DeleteChoice>(
      context: context,
      builder: (_) => _DeleteDialog(name: attachment.originalName, isOnDrive: attachment.isOnDrive),
    );
    if (choice == null || !context.mounted) return;

    final provider = context.read<AttachmentProvider>();
    final error = await provider.deleteAttachment(attachment.id, deleteBackup: choice.alsoBackup);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error ??
          (choice.alsoBackup
              ? 'Attachment and Drive backup deleted.'
              : 'Attachment deleted. Drive backup kept.')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttachmentProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Attachments (${provider.attachments.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1F2937))),
            if (canWrite)
              provider.isUploading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : TextButton.icon(
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('Upload'),
                      onPressed: () => _upload(context),
                    ),
          ],
        ),

        if (provider.isLoading && provider.attachments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (provider.errorMessage != null && provider.attachments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(provider.errorMessage!, style: const TextStyle(color: kErrorText, fontSize: 13)),
          )
        else if (provider.attachments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No files attached yet.', style: TextStyle(color: Colors.grey)),
          )
        else
          ...provider.attachments.map((a) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(_attachmentIcon(a), color: kPrimaryColor),
                  title: Text(a.originalName, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Row(
                    children: [
                      Text(a.humanSize, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      if (!a.isFullySynced) ...[
                        const Text(' · ', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        Icon(Icons.warning_amber_rounded, size: 13, color: Colors.orange.shade800),
                        const SizedBox(width: 2),
                        Text(a.syncStatusLabel,
                            style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontWeight: FontWeight.w500)),
                      ],
                    ],
                  ),
                  trailing: provider.openingId == a.id
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : canWrite
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                              onPressed: () => _delete(context, a),
                            )
                          : null,
                  onTap: provider.openingId == null ? () => _open(context, a) : null,
                ),
              )),
      ],
    );
  }
}

IconData _attachmentIcon(Attachment a) {
  final name = a.originalName.toLowerCase();
  if (a.isImage || name.endsWith('.png') || name.endsWith('.jpg') || name.endsWith('.jpeg') || name.endsWith('.gif')) {
    return Icons.image_outlined;
  }
  if ((a.fileType ?? '').contains('pdf') || name.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
  if (name.endsWith('.doc') || name.endsWith('.docx')) return Icons.description_outlined;
  if (name.endsWith('.xls') || name.endsWith('.xlsx')) return Icons.table_chart_outlined;
  if (name.endsWith('.txt')) return Icons.notes_outlined;
  return Icons.insert_drive_file_outlined;
}

class _DeleteChoice {
  final bool alsoBackup;
  const _DeleteChoice(this.alsoBackup);
}

class _DeleteDialog extends StatefulWidget {
  final String name;
  final bool isOnDrive;

  const _DeleteDialog({required this.name, required this.isOnDrive});

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _alsoBackup = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete attachment'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Delete "${widget.name}"?'),
          if (widget.isOnDrive)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: CheckboxListTile(
                value: _alsoBackup,
                onChanged: (v) => setState(() => _alsoBackup = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Also delete the Google Drive backup',
                    style: TextStyle(fontSize: 13)),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('No Drive backup exists for this file.',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(context, _DeleteChoice(_alsoBackup)),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
