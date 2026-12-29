import 'dart:developer' as developer;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_models/shared_models.dart';
import 'device_notification_service.dart';

class AuthService {
  firebase_auth.FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;

  // Lazy initialization to handle Firebase not being initialized
  firebase_auth.FirebaseAuth get _authInstance {
    try {
      _auth ??= firebase_auth.FirebaseAuth.instance;
      return _auth!;
    } catch (e) {
      throw Exception(
        'Firebase Auth not initialized. Ensure Firebase.initializeApp() was called successfully.',
      );
    }
  }

  FirebaseFirestore get _firestoreInstance {
    try {
      _firestore ??= FirebaseFirestore.instance;
      return _firestore!;
    } catch (e) {
      throw Exception(
        'Firestore not initialized. Ensure Firebase.initializeApp() was called successfully.',
      );
    }
  }

  // Get current user
  firebase_auth.User? get currentUser {
    try {
      return _authInstance.currentUser;
    } catch (e) {
      return null;
    }
  }

  // Auth state changes stream
  Stream<firebase_auth.User?> get authStateChanges {
    try {
      return _authInstance.authStateChanges();
    } catch (e) {
      // Return an empty stream if Firebase isn't initialized
      return Stream.value(null);
    }
  }

  // Sign in with email and password
  Future<firebase_auth.UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserType userType,
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);

      firebase_auth.UserCredential credential;
      try {
        credential = await _authInstance.signInWithEmailAndPassword(
          email: appSpecificEmail,
          password: password,
        );
      } on firebase_auth.FirebaseAuthException catch (e) {
        // Accounts made with Google use the plain address. Once their owner
        // set a password (Profile > Security), it signs in with that address.
        final fallback = await _signInGoogleAccountWithPassword(
          email: email,
          password: password,
          userType: userType,
          original: e,
        );
        if (fallback == null) rethrow;
        credential = fallback;
      }
      if (credential.user != null) await restoreAccountAfterSignIn();
      return credential;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' ||
          e.message?.contains('API key not valid') == true) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') ||
          e.toString().contains('invalid-api-key')) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      rethrow;
    }
  }

  // Register with email and password
  Future<firebase_auth.UserCredential?> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
    required UserType userType,
    String? vehicleType,
    String? licenseNumber,
    String? referralCode,
  }) async {
    try {
      if (await isIdentityBanned(email: email, phone: phone)) {
        throw Exception(bannedAccountMessage);
      }
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);

      final credential = await _authInstance.createUserWithEmailAndPassword(
        email: appSpecificEmail,
        password: password,
      );

      if (credential.user != null) {
        // Create user document in Firestore with original email
        final user = User(
          id: credential.user!.uid,
          email: email, // Store original email
          name: name,
          phone: phone,
          userType: userType,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          isApproved: userType == UserType.customer,
          permissionSetupComplete: false,
        );

        // Vehicle details live on the user document: the drivers document
        // can only be written after an operator approves the account.
        await _firestoreInstance
            .collection('users')
            .doc(credential.user!.uid)
            .set({
              ...user.toFirestore(),
              if (userType == UserType.driver) ...{
                'vehicleType': vehicleType ?? '',
                'licenseNumber': licenseNumber ?? '',
              },
              if (referralCode != null && referralCode.trim().isNotEmpty)
                'referralCode': referralCode.trim(),
            });

        // Create specific user type placeholder document.
        // This may fail until an operator approves the account;
        // registration is still successful because the user document exists.
        try {
          await _createUserTypeDocument(
            credential.user!.uid,
            userType,
            name,
            email,
            phone,
            vehicleType,
            licenseNumber,
          );
        } catch (e) {
          developer.log(
            '[AuthService] Non-fatal: could not create ${userType.name} placeholder: $e',
          );
        }
      }

      return credential;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' ||
          e.message?.contains('API key not valid') == true) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') ||
          e.toString().contains('invalid-api-key')) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      rethrow;
    }
  }

  // Sign in (or sign up) with Google. One Google account maps to one role:
  // a Google account already registered under another role is rejected.
  Future<User> signInWithGoogle({
    required UserType userType,
    String? referralCode,
  }) async {
    try {
      final provider =
          firebase_auth.GoogleAuthProvider()
            ..setCustomParameters({'prompt': 'select_account'});
      final firebase_auth.UserCredential credential;
      if (kIsWeb) {
        credential = await _authInstance.signInWithPopup(provider);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        // The phone's own Google account picker. The browser-based flow
        // (signInWithProvider) fails with "missing initial state" on many
        // Android phones whose default browser is not Chrome.
        final googleSignIn = GoogleSignIn(scopes: const ['email']);
        await googleSignIn.signOut(); // always show the account chooser
        final account = await googleSignIn.signIn();
        if (account == null) {
          throw Exception('Google sign-in was cancelled.');
        }
        final auth = await account.authentication;
        credential = await _authInstance.signInWithCredential(
          firebase_auth.GoogleAuthProvider.credential(
            idToken: auth.idToken,
            accessToken: auth.accessToken,
          ),
        );
      } else {
        credential = await _authInstance.signInWithProvider(provider);
      }

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Google sign-in did not return a user.');
      }
      if (await isIdentityBanned(email: firebaseUser.email)) {
        await signOut();
        throw Exception(bannedAccountMessage);
      }

      final user = await _createUserDocumentIfAbsent(
        firebaseUser,
        userType,
        name: firebaseUser.displayName,
        phone: firebaseUser.phoneNumber,
        referralCode: referralCode,
      );

      if (user.userType != userType) {
        await signOut();
        throw Exception(
          'This Google account is already registered as a ${user.userType.name}. '
          'Use a different Google account, or sign up with email.',
        );
      }
      await restoreAccountAfterSignIn();
      return user;
    } on firebase_auth.FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    }
  }

  static const bannedAccountMessage =
      'This account is permanently banned on Snako. If you think this is a mistake, contact deen@enginex.ink.';

  /// Whether an email or phone belongs to a permanently banned account.
  Future<bool> isIdentityBanned({String? email, String? phone}) async {
    try {
      final result = await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('checkIdentityBanned').call({
        'email': email,
        'phone': phone,
      });
      return (result.data as Map?)?['banned'] == true;
    } catch (_) {
      return false; // the server checks again after sign-up
    }
  }

  /// A blocked partner or driver sends corrected information (and photo
  /// links); the server reactivates the account for review.
  Future<void> resubmitAccountInfo({
    required String name,
    required String phone,
    String? vehicleType,
    String? licenseNumber,
    List<String> photos = const [],
  }) async {
    try {
      await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('resubmitAccountInfo').call({
        'name': name,
        'phone': phone,
        if (vehicleType != null) 'vehicleType': vehicleType,
        if (licenseNumber != null) 'licenseNumber': licenseNumber,
        'photos': photos,
      });
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? e.code);
    }
  }

  Future<void> restoreAccountAfterSignIn() async {
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('restoreAccountOnSignIn').call();
  }

  Future<void> requestAccountDeletion() async {
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('requestAccountDeletion').call();
  }

  // Accounts created with Google start without a phone number (and, for
  // drivers, vehicle details); they must complete their profile first.
  static bool needsProfileCompletion(User user) =>
      user.phone.trim().isEmpty ||
      (user.userType == UserType.driver &&
          ((user.vehicleType ?? '').trim().isEmpty ||
              (user.licenseNumber ?? '').trim().isEmpty));

  Future<User> completeProfile({
    required User user,
    required String name,
    required String phone,
    String? vehicleType,
    String? licenseNumber,
  }) async {
    final now = DateTime.now();
    await _firestoreInstance.collection('users').doc(user.id).update({
      'name': name,
      'phone': phone,
      'updatedAt': Timestamp.fromDate(now),
      if (vehicleType != null) 'vehicleType': vehicleType,
      if (licenseNumber != null) 'licenseNumber': licenseNumber,
    });
    return user.copyWith(
      name: name,
      phone: phone,
      updatedAt: now,
      vehicleType: vehicleType,
      licenseNumber: licenseNumber,
    );
  }

  // Create app-specific email for Firebase Auth
  String _createAppSpecificEmail(String email, UserType userType) {
    final parts = email.split('@');
    if (parts.length == 2) {
      return '${parts[0]}+${userType.name}@${parts[1]}';
    }
    return email;
  }

  // Sign out
  Future<void> signOut() async {
    try {
      try {
        await DeviceNotificationService.unregisterCurrentUser();
      } catch (e) {
        developer.log(
          'Could not unregister notification token before sign out: $e',
        );
      }
      await _authInstance.signOut();
    } catch (e) {
      // Firebase not initialized, nothing to sign out from
    }
  }

  /// Signs in an account made with Google using the password its owner set,
  /// only when that account belongs to this app. Null when it does not apply.
  Future<firebase_auth.UserCredential?> _signInGoogleAccountWithPassword({
    required String email,
    required String password,
    required UserType userType,
    required firebase_auth.FirebaseAuthException original,
  }) async {
    const fallbackCodes = {
      'user-not-found',
      'wrong-password',
      'invalid-credential',
      'INVALID_LOGIN_CREDENTIALS',
    };
    if (!fallbackCodes.contains(original.code)) return null;
    final plain = email.trim();
    if (plain.toLowerCase() ==
        _createAppSpecificEmail(plain, userType).toLowerCase()) {
      return null;
    }
    firebase_auth.UserCredential credential;
    try {
      credential = await _authInstance.signInWithEmailAndPassword(
        email: plain,
        password: password,
      );
    } catch (_) {
      return null;
    }
    final uid = credential.user?.uid;
    final doc =
        uid == null
            ? null
            : await _firestoreInstance.collection('users').doc(uid).get();
    if (doc?.data()?['userType'] != userType.name) {
      await _authInstance.signOut();
      return null;
    }
    return credential;
  }

  // Send password reset email
  Future<void> sendPasswordResetEmail({
    required String email,
    required UserType userType,
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);

      await _authInstance.sendPasswordResetEmail(email: appSpecificEmail);
      // An account made with Google (plain address) may also have a password.
      // Both reach the same inbox; an unknown address simply gets nothing.
      final plain = email.trim();
      if (plain.toLowerCase() != appSpecificEmail.toLowerCase()) {
        try {
          await _authInstance.sendPasswordResetEmail(email: plain);
        } catch (_) {}
      }
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' ||
          e.message?.contains('API key not valid') == true) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') ||
          e.toString().contains('invalid-api-key')) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      rethrow;
    }
  }

  // Verify password reset code
  Future<bool> verifyPasswordResetCode({
    required String code,
    required String email,
    required UserType userType,
  }) async {
    try {
      final resetEmail = await _authInstance.verifyPasswordResetCode(code);
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      return resetEmail.toLowerCase() == appSpecificEmail.toLowerCase();
    } on firebase_auth.FirebaseAuthException catch (e) {
      if (e.code == 'invalid-action-code') {
        return false;
      }
      throw _handleAuthException(e);
    } catch (e) {
      return false;
    }
  }

  // Confirm password reset
  Future<void> confirmPasswordReset({
    required String code,
    required String newPassword,
    required String email,
    required UserType userType,
  }) async {
    try {
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      final resetEmail = await _authInstance.verifyPasswordResetCode(code);
      if (resetEmail.toLowerCase() != appSpecificEmail.toLowerCase()) {
        throw Exception(
          'Password reset code does not match the requested account.',
        );
      }

      await _authInstance.confirmPasswordReset(
        code: code,
        newPassword: newPassword,
      );
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' ||
          e.message?.contains('API key not valid') == true) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') ||
          e.toString().contains('invalid-api-key')) {
        throw Exception(
          'Firebase configuration error. Check API keys configuration.',
        );
      }
      rethrow;
    }
  }

  // Get user data from Firestore. [expectedType] is the role of the calling
  // app; it is used when a profile has to be created for an account whose
  // email carries no role alias (e.g. Google accounts).
  Future<User?> getUserData(String uid, {UserType? expectedType}) async {
    try {
      developer.log('[AuthService] Getting user data for UID: $uid');

      final doc = await _firestoreInstance
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.serverAndCache));

      if (doc.exists) {
        try {
          final data = doc.data() as Map<String, dynamic>;
          if (data['deletionRequestedAt'] != null ||
              data['isActive'] == false ||
              data['banned'] == true) {
            await restoreAccountAfterSignIn();
            final refreshed = await doc.reference.get(
              const GetOptions(source: Source.serverAndCache),
            );
            return User.fromFirestore(refreshed);
          }
          return User.fromFirestore(doc);
        } catch (e) {
          developer.log('[AuthService] Error parsing user document: $e');
          rethrow;
        }
      }

      developer.log(
        '[AuthService] User document not found for UID: $uid, creating it from Firebase Auth data',
      );
      return await _createUserDocumentFromAuth(uid, expectedType);
    } catch (e) {
      developer.log(
        '[AuthService] ERROR getting user data',
        error: e,
        stackTrace: StackTrace.current,
      );
      throw Exception('Failed to get user data: $e');
    }
  }

  // Create user document from Firebase Auth data if it doesn't exist
  Future<User?> _createUserDocumentFromAuth(
    String uid,
    UserType? expectedType,
  ) async {
    final firebaseUser = _authInstance.currentUser;
    if (firebaseUser == null || firebaseUser.uid != uid) {
      throw Exception(
        'Cannot create user document: Firebase Auth user not available',
      );
    }

    final email = firebaseUser.email ?? '';
    UserType userType = expectedType ?? UserType.customer;
    if (email.contains('+driver@')) {
      userType = UserType.driver;
    } else if (email.contains('+restaurant@')) {
      userType = UserType.restaurant;
    } else if (email.contains('+customer@')) {
      userType = UserType.customer;
    }

    return _createUserDocumentIfAbsent(
      firebaseUser,
      userType,
      name: firebaseUser.displayName,
      phone: firebaseUser.phoneNumber,
    );
  }

  // Creates users/{uid} only if it does not exist yet, so a concurrent
  // registration write is never overwritten. Returns the stored profile.
  Future<User> _createUserDocumentIfAbsent(
    firebase_auth.User firebaseUser,
    UserType userType, {
    String? name,
    String? phone,
    String? referralCode,
  }) async {
    final uid = firebaseUser.uid;
    final ref = _firestoreInstance.collection('users').doc(uid);

    final existing = await ref.get();
    if (existing.exists) {
      return User.fromFirestore(existing);
    }

    final now = DateTime.now();
    final user = User(
      id: uid,
      email: _stripRoleAlias(firebaseUser.email ?? ''),
      name: name ?? '',
      phone: phone ?? '',
      userType: userType,
      createdAt: now,
      updatedAt: now,
      isApproved: userType == UserType.customer,
      permissionSetupComplete: false,
    );

    final created = await _firestoreInstance.runTransaction<bool>((tx) async {
      final snapshot = await tx.get(ref);
      if (snapshot.exists) return false;
      tx.set(ref, {
        ...user.toFirestore(),
        if (referralCode != null && referralCode.trim().isNotEmpty)
          'referralCode': referralCode.trim(),
      });
      return true;
    });

    if (!created) {
      return User.fromFirestore(await ref.get());
    }

    // Role placeholder documents need operator approval under the security
    // rules, so failing here must not block sign-up.
    try {
      await _createUserTypeDocument(
        uid,
        userType,
        user.name,
        user.email,
        user.phone,
        null,
        null,
      );
    } catch (e) {
      developer.log(
        '[AuthService] Non-fatal: could not create ${userType.name} placeholder: $e',
      );
    }
    return user;
  }

  // Remove the "+role" alias that registration adds to the local part.
  String _stripRoleAlias(String email) {
    final match = RegExp(
      r'^([^+@]+)\+(customer|driver|restaurant)@(.+)$',
    ).firstMatch(email);
    return match == null ? email : '${match.group(1)}@${match.group(3)}';
  }

  // Update user data
  Future<void> updateUserData(User user) async {
    try {
      await _firestoreInstance
          .collection('users')
          .doc(user.id)
          .update(user.toFirestore());
    } catch (e) {
      throw Exception('Failed to update user data: $e');
    }
  }

  // Create user type specific document
  Future<void> _createUserTypeDocument(
    String uid,
    UserType userType,
    String name,
    String email,
    String phone,
    String? vehicleType,
    String? licenseNumber,
  ) async {
    final now = DateTime.now();

    switch (userType) {
      case UserType.restaurant:
        // Name and phone from sign-up, so the setup form starts filled in.
        final restaurant = Restaurant(
          id: uid,
          name: name,
          description: '',
          address: '',
          phone: phone,
          email: email,
          deliveryFee: 500.0,
          location: const GeoPoint(0, 0), // Will be updated later
          ownerId: uid,
          isOpen: false,
          createdAt: now,
          updatedAt: now,
        );
        await _firestoreInstance
            .collection('restaurants')
            .doc(uid)
            .set(restaurant.toFirestore());
        break;

      case UserType.driver:
        final driver = Driver(
          id: uid,
          name: name,
          email: email,
          phone: phone,
          vehicleType: vehicleType ?? '',
          licenseNumber: licenseNumber ?? '',
          status: DriverStatus.offline,
          isVerified: false,
          isActive: false,
          createdAt: now,
          updatedAt: now,
        );
        await _firestoreInstance
            .collection('drivers')
            .doc(uid)
            .set(driver.toFirestore());
        break;

      case UserType.customer:
        // Customer doesn't need additional document
        break;
    }
  }

  // Handle authentication exceptions
  String _handleAuthException(firebase_auth.FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No user found with this email address.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'invalid-action-code':
        return 'The password reset code is invalid or has expired.';
      case 'expired-action-code':
        return 'The password reset code has expired. Please request a new one.';
      case 'user-disabled':
        return bannedAccountMessage;
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled. Please contact support.';
      case 'network-request-failed':
        return 'Network error. Please check your connection and try again.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Google sign-in was cancelled.';
      case 'popup-blocked':
        return 'The sign-in popup was blocked. Allow popups for this site and try again.';
      case 'unauthorized-domain':
        return 'This domain is not authorized for sign-in. Please contact support.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method.';
      default:
        return 'An error occurred (${e.code}): ${e.message}';
    }
  }
}
