import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// Profile > Security: change the password (current, new, repeat), or for
/// an account made with Google, set one through a link sent to its email.
/// Hidden while an admin is setting up a store (admin mode).
class AccountSecurityCard extends StatefulWidget {
  const AccountSecurityCard({super.key});

  @override
  State<AccountSecurityCard> createState() => _AccountSecurityCardState();
}

class _AccountSecurityCardState extends State<AccountSecurityCard> {
  bool _sending = false;

  String _tr(String text) => AppStrings.translate(context, text);

  /// The email the password sign-in uses, if the account has a password.
  String? get _passwordEmail {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    for (final info in user.providerData) {
      if (info.providerId == 'password') return info.email ?? user.email;
    }
    return null;
  }

  bool get _hasGoogle =>
      FirebaseAuth.instance.currentUser?.providerData.any(
        (info) => info.providerId == 'google.com',
      ) ??
      false;

  /// Shown address: "name+driver@gmail.com" arrives in "name@gmail.com".
  static String inbox(String email) =>
      email.replaceFirst(RegExp(r'\+(customer|driver|restaurant)@'), '@');

  Future<void> _sendLink(String email, {required bool settingUp}) async {
    setState(() => _sending = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              icon: const Icon(Icons.mark_email_read_outlined, size: 40),
              title: Text(_tr('Check your email')),
              content: Text(
                AppStrings.format(
                  context,
                  settingUp
                      ? 'We sent a link to {email}. Open it and choose your password. Then you can also sign in with your email and this password.'
                      : 'We sent a link to {email}. Open it and choose a new password. Check your spam folder if you do not see it.',
                  values: {'email': inbox(email)},
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(_tr('OK')),
                ),
              ],
            ),
      );
    } on FirebaseAuthException catch (error) {
      _showError(_message(error));
    } catch (_) {
      _showError(
        _tr('Could not send the email. Check your connection and try again.'),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showError(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _message(FirebaseAuthException error) => _tr(switch (error.code) {
    'wrong-password' ||
    'invalid-credential' ||
    'INVALID_LOGIN_CREDENTIALS' => 'Your current password is not correct.',
    'too-many-requests' => 'Too many tries. Wait a few minutes and try again.',
    'weak-password' => 'Choose a stronger password.',
    'network-request-failed' =>
      'No connection. Check your internet and try again.',
    'requires-recent-login' =>
      'For your safety, sign out and sign in again, then retry.',
    'cancelled' ||
    'popup-closed-by-user' ||
    'cancelled-popup-request' => 'Google confirmation was cancelled.',
    'email-already-in-use' ||
    'credential-already-in-use' =>
      'Another account already uses this email with a password.',
    _ => 'Something went wrong. Please try again.',
  });

  /// Google account: choose a password here; it is added to the account
  /// (Google sign-in keeps working).
  Future<void> _addPassword(String email) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (sheetContext) => _ChangePasswordSheet(
            email: email,
            message: _message,
            addMode: true,
            onForgot: () {},
          ),
    );
    if (added == true && mounted) {
      setState(() {});
      await showDialog<void>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              icon: const Icon(Icons.verified_user_outlined, size: 40),
              title: Text(_tr('Password added')),
              content: Text(
                AppStrings.format(
                  context,
                  'You can now sign in with {email} and this password, or with Google.',
                  values: {'email': email},
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(_tr('OK')),
                ),
              ],
            ),
      );
    }
  }

  Future<void> _changePassword(String email) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (sheetContext) => _ChangePasswordSheet(
            email: email,
            message: _message,
            onForgot: () {
              Navigator.of(sheetContext).pop();
              _sendLink(email, settingUp: false);
            },
          ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('Your password was changed.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AdminSession.active) return const SizedBox.shrink();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final passwordEmail = _passwordEmail;
    final methods = [
      if (passwordEmail != null) _tr('Email and password'),
      if (_hasGoogle) 'Google',
    ];
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: Text(
              _tr('Security'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              AppStrings.format(
                context,
                'You sign in with: {methods}',
                values: {'methods': methods.join(' · ')},
              ),
            ),
          ),
          const Divider(height: 1),
          if (passwordEmail != null) ...[
            ListTile(
              leading: const Icon(Icons.password),
              title: Text(_tr('Change password')),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _sending ? null : () => _changePassword(passwordEmail),
            ),
            ListTile(
              leading: const Icon(Icons.mark_email_unread_outlined),
              title: Text(_tr('Forgot your current password?')),
              subtitle: Text(_tr('We email you a link to choose a new one')),
              onTap:
                  _sending
                      ? null
                      : () => _sendLink(passwordEmail, settingUp: false),
            ),
          ] else if (user.email != null)
            ListTile(
              leading: const Icon(Icons.key),
              title: Text(_tr('Set a password')),
              subtitle: Text(
                _tr(
                  'You signed up with Google. Add a password to also sign in with your email. Google sign-in keeps working.',
                ),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _sending ? null : () => _addPassword(user.email!),
            ),
        ],
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  final String email;
  final String Function(FirebaseAuthException) message;
  final VoidCallback onForgot;

  /// Google account adding its first password: no current password.
  final bool addMode;

  const _ChangePasswordSheet({
    required this.email,
    required this.message,
    required this.onForgot,
    this.addMode = false,
  });

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _show = false;
  bool _working = false;
  String? _error;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      if (widget.addMode) {
        await AccountSecurity.addPassword(_next.text);
      } else {
        final user = FirebaseAuth.instance.currentUser!;
        // Firebase asks for the current password before changing it.
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: widget.email,
            password: _current.text,
          ),
        );
        await user.updatePassword(_next.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on FirebaseAuthException catch (error) {
      // Already added (for example on another device): nothing left to do.
      if (error.code == 'provider-already-linked') {
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      if (mounted) setState(() => _error = widget.message(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error = _tr('Something went wrong. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: _tr(label),
    border: const OutlineInputBorder(),
    suffixIcon: IconButton(
      tooltip: _tr(_show ? 'Hide' : 'Show'),
      icon: Icon(_show ? Icons.visibility_off : Icons.visibility),
      onPressed: () => setState(() => _show = !_show),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _tr(widget.addMode ? 'Set a password' : 'Change password'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (widget.addMode) ...[
                const SizedBox(height: 6),
                Text(
                  AppStrings.format(
                    context,
                    'For {email}. You will also be able to sign in with this email and password.',
                    values: {'email': widget.email},
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (!widget.addMode) ...[
                TextFormField(
                  controller: _current,
                  obscureText: !_show,
                  autofillHints: const [AutofillHints.password],
                  decoration: _field('Current password'),
                  validator:
                      (value) =>
                          (value ?? '').isEmpty
                              ? _tr('Enter your current password')
                              : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _next,
                obscureText: !_show,
                autofillHints: const [AutofillHints.newPassword],
                decoration: _field('New password'),
                validator: (value) {
                  final text = value ?? '';
                  if (text.length < 8) {
                    return _tr('Use at least 8 characters');
                  }
                  if (!RegExp(r'[A-Za-z]').hasMatch(text) ||
                      !RegExp(r'[0-9]').hasMatch(text)) {
                    return _tr('Use letters and numbers');
                  }
                  if (!widget.addMode && text == _current.text) {
                    return _tr(
                      'Choose a password different from the current one',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _repeat,
                obscureText: !_show,
                autofillHints: const [AutofillHints.newPassword],
                decoration: _field('Repeat the new password'),
                validator:
                    (value) =>
                        value != _next.text
                            ? _tr('The two new passwords are not the same')
                            : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _working ? null : _save,
                child:
                    _working
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : Text(
                          _tr(
                            widget.addMode
                                ? 'Save password'
                                : 'Save new password',
                          ),
                        ),
              ),
              if (!widget.addMode)
                TextButton(
                  onPressed: _working ? null : widget.onForgot,
                  child: Text(_tr('Forgot your current password?')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
