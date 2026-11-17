import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

/// Opened from the admin panel's "Set up store": signs the admin in as the
/// partner with the one-time link, then shows the partner's dashboard.
class AdminSessionScreen extends StatefulWidget {
  final String token;

  const AdminSessionScreen({required this.token, super.key});

  @override
  State<AdminSessionScreen> createState() => _AdminSessionScreenState();
}

class _AdminSessionScreenState extends State<AdminSessionScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    // The link works once: take it out of the address bar and history.
    replaceBrowserUrl('#/home');
    _start();
  }

  Future<void> _start() async {
    try {
      await AdminSession.start(widget.token);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child:
              _error == null
                  ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(tr('Opening the store for the Snako team…')),
                    ],
                  )
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.link_off, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        tr(
                          'This setup link is not valid any more. Open the store again from the admin panel.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
        ),
      ),
    );
  }
}

/// The app's navigator. The admin bar sits above it (in MaterialApp.builder),
/// so it opens its dialog through this key.
final adminNavigatorKey = GlobalKey<NavigatorState>();

/// While an admin works on a partner's store: a bar on top of every screen
/// with "Finish setup" (asks the partner to review) and "Exit".
class AdminSessionBanner extends StatelessWidget {
  final Widget? child;

  const AdminSessionBanner({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdminSession.ended,
      builder: (context, ended, _) {
        if (ended) return const _SessionEnded();
        return ValueListenableBuilder<String?>(
          valueListenable: AdminSession.admin,
          builder: (context, admin, _) {
            final body = child ?? const SizedBox.shrink();
            if (admin == null) return body;
            return Column(
              children: [
                _AdminBar(admin: admin),
                Expanded(child: body),
              ],
            );
          },
        );
      },
    );
  }
}

class _AdminBar extends StatefulWidget {
  final String admin;

  const _AdminBar({required this.admin});

  @override
  State<_AdminBar> createState() => _AdminBarState();
}

class _AdminBarState extends State<_AdminBar> {
  bool _working = false;

  Future<void> _finish() async {
    String tr(String text) => AppStrings.translate(context, text);
    final navigatorContext = adminNavigatorKey.currentContext;
    if (navigatorContext == null) return;
    final note = TextEditingController();
    final send = await showDialog<bool>(
      context: navigatorContext,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(tr('Finish and ask the partner to review?')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(
                    'The partner gets a notification to check the store and menu you set up, and to confirm it.',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  maxLines: 2,
                  maxLength: 300,
                  decoration: InputDecoration(
                    labelText: tr('Note for the partner (optional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(tr('Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(tr('Finish and notify')),
              ),
            ],
          ),
    );
    final text = note.text;
    note.dispose();
    if (send != true || !mounted) return;
    setState(() => _working = true);
    try {
      await AdminSession.finish(note: text);
    } catch (error) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final user = FirebaseAuth.instance.currentUser;
    return Material(
      color: const Color(0xFF1F3A93),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          child: Row(
            children: [
              const Icon(Icons.admin_panel_settings, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.format(
                    context,
                    'Admin mode ({admin}): changes are saved to this partner\'s store.',
                    values: {'admin': widget.admin},
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
              if (user != null) ...[
                TextButton(
                  onPressed: _working ? null : () => AdminSession.end(),
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  child: Text(tr('Exit')),
                ),
                FilledButton(
                  onPressed: _working ? null : _finish,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1F3A93),
                  ),
                  child: Text(tr('Finish setup')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionEnded extends StatelessWidget {
  const _SessionEnded();

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: SnakoColors.mintTea,
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                tr('Admin session ended. You can close this tab.'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On the partner's dashboard after the Snako team set up the store: asks
/// the partner to review it and confirm.
class AdminSetupReviewCard extends StatelessWidget {
  final VoidCallback onReviewMenu;

  const AdminSetupReviewCard({required this.onReviewMenu, super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    return ValueListenableBuilder<String?>(
      valueListenable: AdminSession.admin,
      builder: (context, admin, _) {
        // The admin doing the setup does not confirm it.
        if (admin != null) return const SizedBox.shrink();
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream:
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
          builder: (context, snapshot) {
            final setup = snapshot.data?.data()?['adminSetup'];
            if (setup is! Map || setup['status'] != 'waiting') {
              return const SizedBox.shrink();
            }
            return _ReviewCard(
              note: setup['note'] as String?,
              onReviewMenu: onReviewMenu,
            );
          },
        );
      },
    );
  }
}

class _ReviewCard extends StatefulWidget {
  final String? note;
  final VoidCallback onReviewMenu;

  const _ReviewCard({required this.note, required this.onReviewMenu});

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  bool _working = false;

  Future<void> _confirm() async {
    setState(() => _working = true);
    try {
      await AdminSession.confirmSetup();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final note = widget.note;
    return Card(
      color: SnakoColors.mintTea.withValues(alpha: 0.12),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront, color: SnakoColors.mintTea),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('The Snako team set up your store'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'Check your dishes, prices, photos and opening hours. Change anything that is not right, then confirm.',
              ),
            ),
            if (note != null && note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '📝 $note',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: widget.onReviewMenu,
                  icon: const Icon(Icons.restaurant_menu),
                  label: Text(tr('Review menu')),
                ),
                FilledButton.icon(
                  onPressed: _working ? null : _confirm,
                  icon: const Icon(Icons.check),
                  label: Text(tr('Confirm, all is correct')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
