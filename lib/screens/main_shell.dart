import 'package:flutter/material.dart';
import 'dashboard_screen.dart';

/// The post-login entry point. Navigation itself lives in AppDrawer
/// (embedded by every top-level screen), not here — this just picks
/// Dashboard as the first thing you see after logging in.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) => const DashboardScreen();
}
