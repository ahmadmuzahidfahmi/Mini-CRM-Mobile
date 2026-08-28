import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/contact_provider.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'contact_create_screen.dart';
import 'contact_detail_screen.dart';

class ContactListScreen extends StatefulWidget {
  const ContactListScreen({super.key});

  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen> {
  static const _sortOptions = {
    'newest': 'Newest',
    'oldest': 'Oldest',
    'name_asc': 'Name (A-Z)',
    'name_desc': 'Name (Z-A)',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ContactProvider>().fetchContacts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ContactProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'contacts'),
      appBar: AppBar(
        title: const Text('Contacts'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              backgroundColor: kPrimaryColor,
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const ContactCreateScreen()),
                );
                if (created == true && context.mounted) {
                  context.read<ContactProvider>().fetchContacts();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: Column(
        children: [
          _buildFilterBar(provider),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<ContactProvider>().fetchContacts(),
              child: _buildBody(provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(ContactProvider provider) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search contacts…',
                prefixIcon: Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: provider.setSearchQuery,
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort, color: Colors.grey),
            initialValue: provider.sortBy,
            onSelected: provider.setSortBy,
            itemBuilder: (_) => _sortOptions.entries.map((e) => PopupMenuItem(value: e.key, child: Text(e.value))).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ContactProvider provider) {
    if (provider.isLoading && provider.allContacts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.allContacts.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 100),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(provider.errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 8),
                const Text('Pull down to retry', style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        ],
      );
    }

    if (provider.contacts.isEmpty) {
      return ListView(children: const [SizedBox(height: 100), Center(child: Text('No contacts found.'))]);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: provider.contacts.length,
      itemBuilder: (context, index) {
        final contact = provider.contacts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: kPrimaryColor,
              child: Text(contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white)),
            ),
            title: Text(contact.name),
            subtitle: Text(contact.role ?? contact.email ?? 'No details'),
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => ContactDetailScreen(contactId: contact.id)));
            },
          ),
        );
      },
    );
  }
}
