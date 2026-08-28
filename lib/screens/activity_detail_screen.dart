import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/activity.dart';
import '../providers/activity_detail_provider.dart';
import '../providers/activity_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/attachments_section.dart';

class ActivityDetailScreen extends StatelessWidget {
  final int activityId;

  const ActivityDetailScreen({super.key, required this.activityId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ActivityDetailProvider(context.read<ApiClient>())..load(activityId),
      child: const _ActivityDetailView(),
    );
  }
}

class _ActivityDetailView extends StatefulWidget {
  const _ActivityDetailView();

  @override
  State<_ActivityDetailView> createState() => _ActivityDetailViewState();
}

class _ActivityDetailViewState extends State<_ActivityDetailView> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _subjectController;
  late TextEditingController _detailController;
  String? _type;
  DateTime? _deadline;

  void _startEditing() {
    final activity = context.read<ActivityDetailProvider>().activity!;
    _subjectController = TextEditingController(text: activity.subject);
    _detailController = TextEditingController(text: activity.detail ?? '');
    _type = activity.type;
    _deadline = activity.deadline;
    setState(() => _isEditing = true);
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_deadline ?? DateTime.now()));
    if (time == null) return;

    setState(() => _deadline = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await context.read<ActivityDetailProvider>().updateActivity(
          type: _type!,
          subject: _subjectController.text.trim(),
          detail: _detailController.text.trim().isEmpty ? null : _detailController.text.trim(),
          deadline: _deadline,
        );

    if (success && mounted) setState(() => _isEditing = false);
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete activity?'),
        content: const Text('This cannot be undone from the app.'),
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

    final success = await context.read<ActivityDetailProvider>().deleteActivity();
    if (success && mounted) {
      // Best-effort: keep the standalone Activities list in sync too.
      try {
        context.read<ActivityProvider>().deleteActivityById(context.read<ActivityDetailProvider>().activity?.id ?? -1);
      } catch (_) {}
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityDetailProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      appBar: AppBar(
        title: Text(provider.activity?.subject ?? 'Activity'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (provider.activity != null && !_isEditing && canWrite)
            IconButton(icon: const Icon(Icons.edit), onPressed: _startEditing),
          if (provider.activity != null && canWrite)
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: provider.isDeleting ? null : _confirmDelete),
        ],
      ),
      body: _buildBody(provider, canWrite),
    );
  }

  Widget _buildBody(ActivityDetailProvider provider, bool canWrite) {
    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    if (provider.errorMessage != null && provider.activity == null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(provider.errorMessage!, style: const TextStyle(color: Colors.red))));
    }

    final activity = provider.activity;
    if (activity == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.errorMessage != null) errorBanner(provider.errorMessage!),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _isEditing ? _buildEditForm(provider) : _buildInfoView(activity),
          ),
        ),
        if (!_isEditing && canWrite && activity.status == 'Pending') ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel'),
                  onPressed: provider.isSaving ? null : () => context.read<ActivityDetailProvider>().cancel(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Complete'),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white),
                  onPressed: provider.isSaving ? null : () => context.read<ActivityDetailProvider>().complete(),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        AttachmentsSection(entityType: 'Activity', entityId: activity.id, canWrite: canWrite),
      ],
    );
  }

  Widget _buildInfoView(Activity activity) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(activityTypeIcon(activity.type), color: activityStatusColor(activity.status)),
            const SizedBox(width: 8),
            Expanded(child: Text(activity.subject, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ],
        ),
        const SizedBox(height: 8),
        Chip(
          label: Text(activity.status, style: const TextStyle(color: Colors.white, fontSize: 11)),
          backgroundColor: activityStatusColor(activity.status),
          padding: EdgeInsets.zero,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        const Divider(height: 32),
        _row(Icons.category_outlined, activity.type),
        const SizedBox(height: 8),
        _row(Icons.event_outlined, 'Due ${formatDateTime(activity.deadline)}'),
        if (activity.isOverdue) ...[
          const SizedBox(height: 8),
          const Row(children: [Icon(Icons.warning_amber_rounded, size: 18, color: Colors.red), SizedBox(width: 8), Text('Overdue', style: TextStyle(color: Colors.red))]),
        ],
        if (activity.completedAt != null) ...[
          const SizedBox(height: 8),
          _row(Icons.check_circle_outline, 'Completed ${formatDateTime(activity.completedAt)}'),
        ],
        if (activity.detail != null && activity.detail!.isNotEmpty) ...[
          const Divider(height: 32),
          Text(activity.detail!),
        ],
      ],
    );
  }

  Widget _row(IconData icon, String text) {
    return Row(children: [Icon(icon, size: 18, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(text))]);
  }

  Widget _buildEditForm(ActivityDetailProvider provider) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
            items: kActivityTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
            onChanged: (value) => setState(() => _type = value),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _subjectController,
            decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _detailController,
            decoration: const InputDecoration(labelText: 'Detail', border: OutlineInputBorder()),
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickDeadline,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Deadline', border: OutlineInputBorder()),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_deadline != null ? formatDateTime(_deadline) : 'No deadline set'),
                  const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: () => setState(() => _isEditing = false), child: const Text('Cancel'))),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: provider.isSaving ? null : _save,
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
