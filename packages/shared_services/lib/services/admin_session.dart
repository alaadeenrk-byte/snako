import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// A Snako admin signed in as a partner from the admin panel ("Set up
/// store") to fill in the store and menu for them. While it is on, nothing
/// may tie the admin's browser to the partner: no notification
/// registration, no device record, no permission gate, no account deletion.
abstract final class AdminSession {
  /// The admin's email while an admin session is on; null otherwise.
  static final ValueNotifier<String?> admin = ValueNotifier(null);

  /// The admin ended the session (finished or left); the tab can close.
  static final ValueNotifier<bool> ended = ValueNotifier(false);

  static bool get active => admin.value != null;

  static StreamSubscription<User?>? _watch;

  /// Keeps [admin] in step with whoever is signed in. Call once at start.
  static void watch() {
    _watch ??= FirebaseAuth.instance.idTokenChanges().listen((_) => refresh());
  }

  static Future<void> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      admin.value = null;
      return;
    }
    try {
      final claims = (await user.getIdTokenResult()).claims ?? const {};
      admin.value =
          claims['snakoAdminSession'] == true
              ? (claims['snakoAdmin'] as String? ?? 'admin')
              : null;
    } catch (_) {}
  }

  /// Signs in with the one-time link from the admin panel.
  static Future<void> start(String token) async {
    ended.value = false;
    if (FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
    await FirebaseAuth.instance.signInWithCustomToken(token);
    await refresh();
    if (!active) {
      await FirebaseAuth.instance.signOut();
      throw StateError('This link is not an admin session.');
    }
  }

  /// Done: asks the partner to review and confirm, then signs out.
  static Future<void> finish({String note = ''}) async {
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('finishPartnerSetup').call({'note': note});
    await end();
  }

  /// Leaves without notifying the partner.
  static Future<void> end() async {
    await FirebaseAuth.instance.signOut();
    admin.value = null;
    ended.value = true;
  }

  /// The partner confirms what the Snako team set up.
  static Future<void> confirmSetup() async {
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('confirmPartnerSetup').call();
  }
}
