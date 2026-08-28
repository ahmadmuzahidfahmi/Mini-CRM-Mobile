import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/customer_provider.dart';
import '../utils/ui_helpers.dart';
import '../widgets/app_drawer.dart';
import 'customer_create_screen.dart';
import 'customer_detail_screen.dart';

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  static const _statusOptions = ['Active', 'Lead', 'Inactive'];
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
      context.read<CustomerProvider>().fetchCustomers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final canWrite = context.watch<AuthProvider>().currentUser?.canWrite ?? true;

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: const AppDrawer(currentRoute: 'customers'),
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: kPrimaryColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              backgroundColor: kPrimaryColor,
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const CustomerCreateScreen()),
                );
                if (created == true && context.mounted) {
                  context.read<CustomerProvider>().fetchCustomers();
                }
              },
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: Column(
        children: [
          _buildFilterBar(customerProvider),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<CustomerProvider>().fetchCustomers(),
              child: _buildBody(customerProvider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(CustomerProvider provider) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search customers…',
              prefixIcon: Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => provider.setSearchQuery(value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('All', provider.statusFilter == null, () => provider.setStatusFilter(null)),
                      ..._statusOptions.map(
                        (status) => _filterChip(status, provider.statusFilter == status, () => provider.setStatusFilter(status)),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.sort, color: Colors.grey),
                initialValue: provider.sortBy,
                onSelected: provider.setSortBy,
                itemBuilder: (_) => _sortOptions.entries
                    .map((e) => PopupMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: kPrimaryColor,
        labelStyle: TextStyle(color: selected ? Colors.white : Colors.black87),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _buildBody(CustomerProvider provider) {
    if (provider.isLoading && provider.allCustomers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.allCustomers.isEmpty) {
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

    if (provider.customers.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 100),
          Center(child: Text('No customers found.')),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: provider.customers.length,
      itemBuilder: (context, index) {
        final customer = provider.customers[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: kPrimaryColor,
              child: Text(
                customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            title: Text(customer.name),
            subtitle: Text(customer.email ?? 'No email'),
            trailing: customer.status != null
                ? Chip(
                    label: Text(customer.status!, style: const TextStyle(fontSize: 11, color: Colors.white)),
                    backgroundColor: customerStatusColor(customer.status!),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  )
                : null,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CustomerDetailScreen(customerId: customer.id),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
