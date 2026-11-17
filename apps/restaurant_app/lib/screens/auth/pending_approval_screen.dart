import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import '../../providers/auth_provider.dart';

class PendingApprovalScreen extends StatefulWidget {
  const PendingApprovalScreen({super.key});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen> {
  bool _isChecking = false;

  Future<void> _checkApproval() async {
    setState(() => _isChecking = true);
    final authProvider = context.read<AuthProvider>();
    try {
      await authProvider.refreshUser();
      if (!mounted) return;
      if (authProvider.isApproved) {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Could not check approval status: {error}',
                values: {'error': error.toString()},
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _signOut() async {
    await context.read<AuthProvider>().signOut();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rejected = context.watch<AuthProvider>().isRejected;
    final user = context.watch<AuthProvider>().user;
    final reason =
        context.watch<AuthProvider>().user?.blockReason?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Account approval')),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _signOut,
            child: Text(AppStrings.translate(context, 'Sign out')),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(rejected ? Icons.block : Icons.hourglass_top, size: 64),
                const SizedBox(height: 20),
                Text(
                  AppStrings.translate(
                    context,
                    rejected
                        ? 'Your account is blocked'
                        : 'Your restaurant account is awaiting approval',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                if (rejected)
                  Text(
                    AppStrings.translate(
                      context,
                      'Snako stopped your account because some of your information is wrong or not real. '
                      'Correct it below to use the app again.',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  )
                else
                  Text(
                    AppStrings.translate(
                      context,
                      'You can sign in, but restaurant, menu, and order-management '
                      'features will remain unavailable until an operator approves your account.',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                if (rejected && reason.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${AppStrings.translate(context, 'Reason')}: $reason',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
                if (rejected && user != null) ...[
                  const SizedBox(height: 16),
                  BlockedAccountPanel(
                    user: user,
                    onResubmitted: _checkApproval,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isChecking ? null : _checkApproval,
                  icon:
                      _isChecking
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.refresh),
                  label: Text(
                    AppStrings.translate(context, 'Check approval status'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
