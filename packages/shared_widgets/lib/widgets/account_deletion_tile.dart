import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';

class AccountDeletionTile extends StatefulWidget {
  const AccountDeletionTile({super.key});

  @override
  State<AccountDeletionTile> createState() => _AccountDeletionTileState();
}

class _AccountDeletionTileState extends State<AccountDeletionTile> {
  bool _busy = false;

  Future<void> _confirm() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete account?'),
            content: const Text(
              'Your account will be hidden immediately. You can sign in again within 60 days to cancel deletion. After that, your account profile and store data will be permanently removed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep account'),
              ),
              FilledButton.tonal(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete account'),
              ),
            ],
          ),
    );
    if (accepted != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await AuthService().requestAccountDeletion();
      await AuthService().signOut();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account deletion scheduled. Sign in within 60 days to restore it.',
          ),
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not schedule deletion: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      // Only the partner may delete the account, never an admin session.
      AdminSession.active ? const SizedBox.shrink() : _tile(context);

  Widget _tile(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.delete_outline, color: Colors.red),
      title: const Text('Delete account'),
      subtitle: const Text('You have 60 days to change your mind'),
      trailing:
          _busy
              ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : const Icon(Icons.chevron_right),
      onTap: _busy ? null : _confirm,
    ),
  );
}
