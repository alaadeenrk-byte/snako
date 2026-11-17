import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

/// Adds a password to an account made with Google, keeping Google sign-in.
///
/// The password is added directly rather than with a "reset password" email:
/// on an account made with Google, completing a reset email replaces Google
/// sign-in with the password, while adding it keeps both. Being signed in with Google already
/// proves the account is theirs; when Firebase wants a fresh sign-in, the
/// user picks their Google account again.
abstract final class AccountSecurity {
  static Future<void> addPassword(String password) async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    // On an account without a password, updatePassword adds one for the
    // account's own email, next to Google (tested: both methods remain).
    try {
      await user.updatePassword(password);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'requires-recent-login') rethrow;
      await _signInAgainWithGoogle(user);
      await user.updatePassword(password);
    }
    await user.reload();
  }

  static Future<void> _signInAgainWithGoogle(User user) async {
    final provider =
        GoogleAuthProvider()..setCustomParameters({
          'prompt': 'select_account',
          if (user.email != null) 'login_hint': user.email!,
        });
    if (kIsWeb) {
      await user.reauthenticateWithPopup(provider);
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final googleSignIn = GoogleSignIn(scopes: const ['email']);
      await googleSignIn.signOut();
      final account = await googleSignIn.signIn();
      if (account == null) {
        throw FirebaseAuthException(code: 'cancelled');
      }
      final auth = await account.authentication;
      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(
          idToken: auth.idToken,
          accessToken: auth.accessToken,
        ),
      );
      return;
    }
    await user.reauthenticateWithProvider(provider);
  }
}
