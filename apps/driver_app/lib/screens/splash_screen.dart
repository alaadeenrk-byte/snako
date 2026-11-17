import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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
      if (authProvider.isAuthenticated) {
        Navigator.of(context).pushReplacementNamed(
          authProvider.needsProfileCompletion
              ? '/complete-profile'
              : authProvider.isApproved
              ? '/home'
              : '/pending-approval',
        );
      } else {
        // Keep a referral link such as /register?ref=abc instead of
        // dropping the visitor on the login page.
        final start = StartLink.consume();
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
            const SnakoLogo(label: 'Driver'),
            const SizedBox(height: 24),
            Text(
              AppStrings.translate(context, 'Deliver with us'),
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
