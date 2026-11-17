import 'package:flutter/material.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  Timer? _startupTimer;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();
    _startupTimer = Timer(const Duration(seconds: 1), _checkAuthStatus);
  }

  @override
  void dispose() {
    _startupTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _checkAuthStatus() async {
    if (mounted) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final orderProvider = Provider.of<OrderProvider>(context, listen: false);

      // Load cart from local storage
      await orderProvider.loadCart();

      // Wait for a saved sign-in to be restored, so a signed-in customer is
      // not sent to the login page first.
      await authProvider.waitForInitialization().timeout(
        const Duration(seconds: 10),
        onTimeout: () {},
      );
      if (!mounted) return;

      // Open a shared restaurant, dish or driver page, or the sign-up page,
      // when the app was opened from such a link.
      final start = StartLink.consume();
      if (start != null &&
          (start.path == '/share' || start.path == '/share-view')) {
        Navigator.of(
          context,
        ).pushReplacementNamed(start.replace(path: '/share-view').toString());
        return;
      }
      if (start?.path == '/register' && !authProvider.isAuthenticated) {
        Navigator.of(context).pushReplacementNamed('/register');
        return;
      }
      if (authProvider.isAuthenticated) {
        Navigator.of(context).pushReplacementNamed(
          authProvider.needsProfileCompletion ? '/complete-profile' : '/home',
        );
      } else {
        // Guests can browse and fill a cart; checkout asks them to sign in.
        Navigator.of(context).pushReplacementNamed('/home');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SnakoLogo(),
              const SizedBox(height: 8),

              // Tagline
              Text(
                AppStrings.translate(
                  context,
                  'Delicious food delivered to your door',
                ),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // Loading indicator
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
