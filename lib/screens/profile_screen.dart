import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/user_management_provider.dart';
import '../services/api_client.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'activity_detail_screen.dart';
import 'lead_detail_screen.dart';

/// Mirrors the web app's Profile page: a "My Profile" tab (edit name/email,
/// change password, "My Work" summary) plus, for Admins only, a "Manage
/// Users" tab.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final client = context.read<ApiClient>();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider(client)..load()),
        ChangeNotifierProvider(create: (_) => UserManagementProvider(client)),
      ],
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatefulWidget {
  const _ProfileView();

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> with SingleTickerProviderStateMixin {
  late final bool _isAdmin =
      context.read<AuthProvider>().currentUser?.isAdmin ?? false;
  late final TabController _tabController =
      TabController(length: _isAdmin ? 2 : 1, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'profile'),
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
        bottom: _isAdmin
            ? TabBar(
                controller: _tabController,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: const [
                  Tab(text: 'My Profile'),
                  Tab(text: 'Manage Users'),
                ],
              )
            : null,
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const _MyProfileTab(),
          if (_isAdmin) const _ManageUsersTab(),
        ],
      ),
    );
  }
}

// ============================================================
// Tab: My Profile
// ============================================================

class _MyProfileTab extends StatefulWidget {
  const _MyProfileTab();

  @override
  State<_MyProfileTab> createState() => _MyProfileTabState();
}

class _MyProfileTabState extends State<_MyProfileTab> {
  final _profileFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  final _passwordFormKey = GlobalKey<FormState>();
  final _currentPwController = TextEditingController();
  final _newPwController = TextEditingController();
  final _confirmPwController = TextEditingController();

  /// Populate the editable fields the first time the profile arrives,
  /// without clobbering whatever the user has since typed.
  bool _prefilled = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _currentPwController.dispose();
    _newPwController.dispose();
    _confirmPwController.dispose();
    super.dispose();
  }

  void _syncFromProfile(AppUser? profile) {
    if (_prefilled || profile == null) return;
    _nameController.text = profile.name;
    _emailController.text = profile.email ?? '';
    _prefilled = true;
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    final provider = context.read<ProfileProvider>();
    final ok = await provider.updateProfile(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      // Keep the drawer's name/role in step with the edit.
      context.read<AuthProvider>().refreshCurrentUser();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    final provider = context.read<ProfileProvider>();
    final ok = await provider.changePassword(
      currentPassword: _currentPwController.text,
      newPassword: _newPwController.text,
      confirmPassword: _confirmPwController.text,
    );
    if (!mounted) return;
    if (ok) {
      _currentPwController.clear();
      _newPwController.clear();
      _confirmPwController.clear();
      _passwordFormKey.currentState!.reset();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    _syncFromProfile(provider.profile);

    if (provider.isLoading && provider.profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final profile = provider.profile;

    return RefreshIndicator(
      onRefresh: () => context.read<ProfileProvider>().load(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (provider.errorMessage != null) errorBanner(provider.errorMessage!),

          // --- Identity card + editable name/email ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _profileFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: kPrimaryColor,
                          child: Text(
                            (profile?.name.isNotEmpty ?? false)
                                ? profile!.name[0].toUpperCase()
                                : '?',
                            style: const TextStyle(color: Colors.white, fontSize: 22),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile?.name ?? '—',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              _RoleChip(role: profile?.role ?? '—'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    if (provider.profileError != null)
                      errorBanner(provider.profileError!),

                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                          labelText: 'Name', border: OutlineInputBorder()),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Email', border: OutlineInputBorder()),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'Required';
                        if (!value.contains('@')) return 'Enter a valid email';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: provider.isSavingProfile ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPrimaryColor,
                          foregroundColor: Colors.white,
                        ),
                        child: provider.isSavingProfile
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Save Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // --- Change password ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _passwordFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Change Password',
                        style:
                            TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    if (provider.passwordError != null)
                      errorBanner(provider.passwordError!),
                    TextFormField(
                      controller: _currentPwController,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Current password',
                          border: OutlineInputBorder()),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _newPwController,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'New password',
                          border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.length < 8)
                          ? 'At least 8 characters'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmPwController,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Confirm new password',
                          border: OutlineInputBorder()),
                      validator: (v) => (v != _newPwController.text)
                          ? 'Passwords do not match'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed:
                            provider.isSavingPassword ? null : _changePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPrimaryColor,
                          foregroundColor: Colors.white,
                        ),
                        child: provider.isSavingPassword
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Update Password'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // --- My Work ---
          const Text('My Work',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _MyWorkSection(provider: provider),
        ],
      ),
    );
  }
}

class _MyWorkSection extends StatelessWidget {
  final ProfileProvider provider;

  const _MyWorkSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ASSIGNED LEADS',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                        letterSpacing: 0.5)),
                const SizedBox(height: 4),
                if (provider.myLeads.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No active leads assigned to you.',
                        style: TextStyle(color: Colors.grey)),
                  )
                else
                  ...provider.myLeads.map((lead) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: leadStatusColor(lead.status),
                          child: const Icon(Icons.trending_up,
                              size: 16, color: Colors.white),
                        ),
                        title: Text(lead.name),
                        subtitle: Text(lead.status),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                LeadDetailScreen(leadId: lead.id))),
                      )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PENDING ACTIVITIES',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                        letterSpacing: 0.5)),
                const SizedBox(height: 4),
                if (provider.myPendingActivities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No pending activities assigned to you.',
                        style: TextStyle(color: Colors.grey)),
                  )
                else
                  ...provider.myPendingActivities.map((activity) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(activityTypeIcon(activity.type),
                            color: activityStatusColor(activity.status)),
                        title: Text(activity.subject),
                        subtitle: Text(activity.deadline == null
                            ? 'No deadline'
                            : 'Due ${formatDate(activity.deadline)}'),
                        trailing: activity.isOverdue
                            ? const Icon(Icons.warning_amber_rounded,
                                color: Colors.red, size: 20)
                            : null,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ActivityDetailScreen(
                                activityId: activity.id))),
                      )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Tab: Manage Users (Admin only)
// ============================================================

class _ManageUsersTab extends StatefulWidget {
  const _ManageUsersTab();

  @override
  State<_ManageUsersTab> createState() => _ManageUsersTabState();
}

class _ManageUsersTabState extends State<_ManageUsersTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<UserManagementProvider>().load(page: 1);
    });
  }

  int get _currentUserId => context.read<AuthProvider>().currentUser?.id ?? -1;

  Future<void> _openForm({AppUser? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<UserManagementProvider>(),
        child: _UserFormDialog(
          existing: existing,
          currentUserId: _currentUserId,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(AppUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete user'),
        content: Text(
            'Delete ${user.name}? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error = await context.read<UserManagementProvider>().deleteUser(user.id);
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserManagementProvider>();

    if (provider.isLoading && provider.users.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => context.read<UserManagementProvider>().load(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (provider.errorMessage != null) errorBanner(provider.errorMessage!),

          Row(
            children: [
              Expanded(
                child: Text('All Users (${provider.total})',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
              ElevatedButton.icon(
                onPressed: provider.isMutating ? null : () => _openForm(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New User'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          ...provider.users.map((user) => _UserCard(
                user: user,
                isSelf: user.id == _currentUserId,
                onEdit: () => _openForm(existing: user),
                onDelete: user.id == _currentUserId
                    ? null
                    : () => _confirmDelete(user),
              )),

          const SizedBox(height: 8),
          if (provider.lastPage > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: provider.hasPrev && !provider.isLoading
                      ? () => context.read<UserManagementProvider>().prevPage()
                      : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Prev'),
                ),
                Text('Page ${provider.currentPage} of ${provider.lastPage}',
                    style: const TextStyle(color: Colors.grey)),
                TextButton(
                  onPressed: provider.hasNext && !provider.isLoading
                      ? () => context.read<UserManagementProvider>().nextPage()
                      : null,
                  child: Row(
                    children: const [Text('Next'), Icon(Icons.chevron_right)],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final AppUser user;
  final bool isSelf;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  const _UserCard({
    required this.user,
    required this.isSelf,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isSelf)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Text('(you)',
                              style:
                                  TextStyle(fontSize: 12, color: Colors.grey)),
                        ),
                    ],
                  ),
                  if (user.email != null)
                    Text(user.email!,
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _RoleChip(role: user.role),
                      const SizedBox(width: 6),
                      _StatusChip(status: user.status ?? 'Active'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Last login: ${formatRelative(user.lastLogin)}',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              color: kPrimaryColor,
              onPressed: onEdit,
            ),
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                color: Colors.red,
                onPressed: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

/// Create + edit share this dialog. `existing == null` means create.
class _UserFormDialog extends StatefulWidget {
  final AppUser? existing;
  final int currentUserId;

  const _UserFormDialog({required this.existing, required this.currentUserId});

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  static const _roles = ['Admin', 'Staff', 'Guest'];
  static const _statuses = ['Active', 'Inactive'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _emailController =
      TextEditingController(text: widget.existing?.email ?? '');
  final _passwordController = TextEditingController();

  late String _role = widget.existing?.role ?? 'Staff';
  late String _status = widget.existing?.status ?? 'Active';
  String? _error;

  bool get _isEdit => widget.existing != null;
  bool get _isSelf => widget.existing?.id == widget.currentUserId;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // Same guard rail as the web panel: don't let an admin demote
    // themselves and lock the account out of user management.
    if (_isSelf && _role != 'Admin') {
      setState(() => _error = 'You cannot remove your own Admin role.');
      return;
    }

    final provider = context.read<UserManagementProvider>();
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final error = _isEdit
        ? await provider.updateUser(
            widget.existing!.id,
            name: name,
            email: email,
            role: _role,
            status: _status,
            password: password.isEmpty ? null : password,
          )
        : await provider.createUser(
            name: name,
            email: email,
            password: password,
            role: _role,
            status: _status,
          );

    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMutating = context.watch<UserManagementProvider>().isMutating;

    return AlertDialog(
      title: Text(_isEdit ? 'Edit User' : 'New User'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null) ...[
                errorBanner(_error!),
              ],
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'Required';
                  if (!value.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText:
                      _isEdit ? 'New password (leave blank to keep)' : 'Password',
                ),
                validator: (v) {
                  if (_isEdit && (v == null || v.isEmpty)) return null;
                  if (v == null || v.length < 8) return 'At least 8 characters';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: _roles
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) => setState(() => _role = v ?? _role),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: _statuses
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isMutating ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isMutating ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimaryColor,
            foregroundColor: Colors.white,
          ),
          child: isMutating
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(_isEdit ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String role;

  const _RoleChip({required this.role});

  @override
  Widget build(BuildContext context) {
    final color = userRoleColor(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(role,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = userStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
