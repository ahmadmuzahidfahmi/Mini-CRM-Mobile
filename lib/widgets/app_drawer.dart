import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../screens/activity_list_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/contact_list_screen.dart';
import '../screens/customer_list_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/lead_list_screen.dart';
import '../screens/login_screen.dart';
import '../screens/profile_screen.dart';
import '../utils/ui_helpers.dart';

/// The app's primary navigation — every top-level screen embeds this via
/// `Scaffold(drawer: const AppDrawer())`, which also gives Scaffold an
/// automatic hamburger icon in each screen's existing AppBar. Kept as one
/// shared widget rather than a bottom nav bar because there are 6
/// sections plus Profile/Logout, more than a bottom bar comfortably
/// holds — this mirrors the web app's sidebar instead.
class AppDrawer extends StatelessWidget {
  final String currentRoute;

  const AppDrawer({super.key, required this.currentRoute});

  void _go(BuildContext context, String route, Widget Function() builder) {
    Navigator.of(context).pop();
    if (route == currentRoute) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => builder()));
  }

  Future<void> _logout(BuildContext context) async {
    // Grab everything that outlives the drawer up front: closing the
    // drawer (pop) unmounts this AppDrawer, so `context` is dead by the
    // time logout() finishes — reading the provider or navigator off it
    // afterwards is what used to leave the user logged out but stranded
    // on the current screen.
    final navigator = Navigator.of(context);
    final auth = context.read<AuthProvider>();

    navigator.pop(); // close the drawer
    await auth.logout();

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false, // clear the whole stack — no back-swipe into stale screens
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              color: kPrimaryColor,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.business_center, color: Colors.white, size: 40),
                  SizedBox(height: 12),
                  Text('Mini CRM', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _tile(context, icon: Icons.dashboard_outlined, label: 'Dashboard', route: 'dashboard',
                      builder: () => const DashboardScreen()),
                  _tile(context, icon: Icons.business_outlined, label: 'Customers', route: 'customers',
                      builder: () => const CustomerListScreen()),
                  _tile(context, icon: Icons.trending_up, label: 'Leads', route: 'leads',
                      builder: () => const LeadListScreen()),
                  _tile(context, icon: Icons.people_outline, label: 'Contacts', route: 'contacts',
                      builder: () => const ContactListScreen()),
                  _tile(context, icon: Icons.checklist_outlined, label: 'Activities', route: 'activities',
                      builder: () => const ActivityListScreen()),
                  _tile(context, icon: Icons.calendar_month_outlined, label: 'Calendar', route: 'calendar',
                      builder: () => const CalendarScreen()),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: kPrimaryColor,
                child: Text(
                  (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              title: Text(user?.name ?? 'Signed in'),
              subtitle: Text(user == null
                  ? ''
                  : (user.canWrite ? user.role : '${user.role} · Read-only')),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () => _go(context, 'profile', () => const ProfileScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Log out', style: TextStyle(color: Colors.red)),
              onTap: () => _logout(context),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String route,
    required Widget Function() builder,
  }) {
    final selected = route == currentRoute;
    return ListTile(
      leading: Icon(icon, color: selected ? kPrimaryColor : Colors.grey[700]),
      title: Text(label, style: TextStyle(color: selected ? kPrimaryColor : Colors.black87, fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
      selected: selected,
      selectedTileColor: kPrimaryColor.withValues(alpha: 0.08),
      onTap: () => _go(context, route, builder),
    );
  }
}
