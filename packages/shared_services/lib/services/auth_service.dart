import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';

class AuthService {
  final firebase_auth.FirebaseAuth _auth = firebase_auth.FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get current user
  firebase_auth.User? get currentUser => _auth.currentUser;

  // Auth state changes stream
  Stream<firebase_auth.User?> get authStateChanges => _auth.authStateChanges();

  // Sign in with email and password
  Future<firebase_auth.UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserType userType,
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      final credential = await _auth.signInWithEmailAndPassword(
        email: appSpecificEmail,
        password: password,
      );
      return credential;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' || e.message?.contains('API key not valid') == true) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') || e.toString().contains('invalid-api-key')) {
        throw Exception('Firebase configuration error. Please check your API keys.');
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
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      final credential = await _auth.createUserWithEmailAndPassword(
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
        );

        await _firestore
            .collection('users')
            .doc(credential.user!.uid)
            .set(user.toFirestore());

        // Create specific user type document
        await _createUserTypeDocument(credential.user!.uid, userType, name, email, phone, vehicleType, licenseNumber);
      }

      return credential;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' || e.message?.contains('API key not valid') == true) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') || e.toString().contains('invalid-api-key')) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      rethrow;
    }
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
    await _auth.signOut();
  }

  // Send password reset email
  Future<void> sendPasswordResetEmail({
    required String email,
    required UserType userType,
  }) async {
    try {
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      await _auth.sendPasswordResetEmail(email: appSpecificEmail);
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' || e.message?.contains('API key not valid') == true) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') || e.toString().contains('invalid-api-key')) {
        throw Exception('Firebase configuration error. Please check your API keys.');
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
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      await _auth.verifyPasswordResetCode(code);
      return true;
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
      // Create app-specific email for Firebase Auth
      final appSpecificEmail = _createAppSpecificEmail(email, userType);
      
      await _auth.confirmPasswordReset(
        code: code,
        newPassword: newPassword,
      );
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Handle Firebase API key errors gracefully for testing
      if (e.code == 'invalid-api-key' || e.message?.contains('API key not valid') == true) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      throw _handleAuthException(e);
    } catch (e) {
      // Handle any other Firebase errors
      if (e.toString().contains('API key not valid') || e.toString().contains('invalid-api-key')) {
        throw Exception('Firebase configuration error. Please check your API keys.');
      }
      rethrow;
    }
  }

  // Get user data from Firestore
  Future<User?> getUserData(String uid) async {
    try {
      // First try to get the user with the exact ID
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return User.fromFirestore(doc);
      }
      
      // If not found, try to find by Firebase Auth UID (for app-specific users)
      final querySnapshot = await _firestore
          .collection('users')
          .where('id', isEqualTo: uid)
          .limit(1)
          .get();
      
      if (querySnapshot.docs.isNotEmpty) {
        return User.fromFirestore(querySnapshot.docs.first);
      }
      
      return null;
    } catch (e) {
      throw Exception('Failed to get user data: $e');
    }
  }

  // Update user data
  Future<void> updateUserData(User user) async {
    try {
      await _firestore
          .collection('users')
          .doc(user.id)
          .update(user.toFirestore());
    } catch (e) {
      throw Exception('Failed to update user data: $e');
    }
  }

  // Create user type specific document
  Future<void> _createUserTypeDocument(String uid, UserType userType, String name, String email, String phone, String? vehicleType, String? licenseNumber) async {
    final now = DateTime.now();
    
    switch (userType) {
      case UserType.restaurant:
        final restaurant = Restaurant(
          id: uid,
          name: '',
          description: '',
          address: '',
          phone: '',
          email: '',
          deliveryFee: AppConstants.defaultDeliveryFee,
          location: const GeoPoint(0, 0), // Will be updated later
          ownerId: uid,
          createdAt: now,
          updatedAt: now,
        );
        await _firestore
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
          status: DriverStatus.available, // Set as available by default
          isVerified: true, // Set as verified by default for testing
          isActive: true, // Set as active by default
          createdAt: now,
          updatedAt: now,
        );
        await _firestore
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
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      default:
        return 'An error occurred: ${e.message}';
    }
  }
}

