import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart' show AdminSession;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import '../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    // Firebase Auth normally emits its initial state immediately. On web, a
    // blocked or slow auth request must not leave the app on the splash screen.
    await authProvider.waitForInitialization().timeout(
      const Duration(seconds: 10),
      onTimeout: () {},
    );

    if (mounted) {
      final start = StartLink.consume();
      // The admin panel's "Set up store" link always wins: it signs out
      // whoever was signed in here and signs the admin in as the partner.
      if (start?.path == '/admin-session') {
        Navigator.of(context).pushReplacementNamed(start.toString());
        return;
      }
      if (authProvider.isAuthenticated) {
        // A reload during an admin session goes back to the dashboard, even
        // for a store that is pending or blocked.
        await AdminSession.refresh();
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed(
          authProvider.needsProfileCompletion
              ? '/complete-profile'
              : authProvider.isApproved || AdminSession.active
              ? '/home'
              : '/pending-approval',
        );
      } else {
        // Keep a referral link such as /register?ref=abc instead of
        // dropping the visitor on the login page.
        Navigator.of(context).pushReplacementNamed(
          start?.path == '/register' ? start.toString() : '/login',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SnakoLogo(label: 'Partner'),
            const SizedBox(height: 24),
            Text(
              AppStrings.translate(context, 'Manage your restaurant or store'),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
