import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/activity_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/contact_provider.dart';
import 'providers/customer_provider.dart';
import 'providers/lead_provider.dart';
import 'services/api_client.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';

void main() {
  runApp(const MiniCrmApp());
}

class MiniCrmApp extends StatelessWidget {
  const MiniCrmApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Single shared ApiClient instance, since it holds no per-request
    // state of its own — every provider that needs to talk to the API
    // uses the same instance.
    final apiClient = ApiClient();

    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider(create: (_) => AuthProvider(apiClient)),
        ChangeNotifierProvider(create: (_) => CustomerProvider(apiClient)),
        ChangeNotifierProvider(create: (_) => LeadProvider(apiClient)),
        ChangeNotifierProvider(create: (_) => ContactProvider(apiClient)),
        ChangeNotifierProvider(create: (_) => ActivityProvider(apiClient)),
      ],
      child: MaterialApp(
        title: 'Mini CRM',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primaryColor: const Color(0xFF0891B2),
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0891B2)),
          useMaterial3: true,
        ),
        home: const _StartupGate(),
      ),
    );
  }
}

/// Decides whether to show the login screen or jump straight to the
/// customer list, based on whether a token is already stored from a
/// previous session. Shows a brief loading spinner while checking.
class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().checkExistingSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    switch (auth.status) {
      case AuthStatus.unknown:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.loggedIn:
        return const MainShell();
      case AuthStatus.loggedOut:
        return const LoginScreen();
    }
  }
}
