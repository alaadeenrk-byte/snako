import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

/// Guests can browse and fill a cart; placing an order needs an account.
class GuestCheckout {
  GuestCheckout._();

  /// Set when a guest is sent to sign in from checkout, so the app opens the
  /// cart again once they are signed in.
  static bool returnToCart = false;

  /// Asks a guest to sign in or create an account before ordering.
  static Future<void> requireSignIn(BuildContext context) async {
    String tr(String text) => AppStrings.translate(context, text);
    final route = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder:
          (sheetContext) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.lock_outline, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    tr('Sign in to place your order'),
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      'Your cart is kept. After you sign in, you come back here to finish your order.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop('/login'),
                    child: Text(tr('Sign in')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed:
                        () => Navigator.of(sheetContext).pop('/register'),
                    child: Text(tr('Create account')),
                  ),
                ],
              ),
            ),
          ),
    );
    if (route == null || !context.mounted) return;
    returnToCart = true;
    Navigator.of(context).pushNamed(route);
  }
}

/// Reminds a guest that signing in lets them order and track deliveries.
class GuestSignInBanner extends StatefulWidget {
  const GuestSignInBanner({super.key});

  @override
  State<GuestSignInBanner> createState() => _GuestSignInBannerState();
}

class _GuestSignInBannerState extends State<GuestSignInBanner> {
  static bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    String tr(String text) => AppStrings.translate(context, text);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            children: [
              Icon(Icons.person_outline, color: scheme.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('Sign in to order and follow your deliveries.'),
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pushNamed('/login'),
                child: Text(tr('Sign in')),
              ),
              IconButton(
                tooltip: tr('Later'),
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _dismissed = true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
