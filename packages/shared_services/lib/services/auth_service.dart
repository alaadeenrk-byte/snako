import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';

class AuthService {
  firebase_auth.FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;
  
  // Lazy initialization to handle Firebase not being initialized
  firebase_auth.FirebaseAuth get _authInstance {
    try {
      _auth ??= firebase_auth.FirebaseAuth.instance;
      return _auth!;
    } catch (e) {
      throw Exception('Firebase Auth not initialized. Please ensure Firebase.initializeApp() was called successfully.');
    }
  }
  
  FirebaseFirestore get _firestoreInstance {
    try {
      _firestore ??= FirebaseFirestore.instance;
      return _firestore!;
    } catch (e) {
      throw Exception('Firestore not initialized. Please ensure Firebase.initializeApp() was called successfully.');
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
      
      final credential = await _authInstance.signInWithEmailAndPassword(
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
        );

        await _firestoreInstance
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
    try {
      await _authInstance.signOut();
    } catch (e) {
      // Firebase not initialized, nothing to sign out from
    }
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
      
      await _authInstance.verifyPasswordResetCode(code);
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
      
      await _authInstance.confirmPasswordReset(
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
      print('[AuthService] Getting user data for UID: $uid');
      
      // First try to get the user with the exact ID (try cache first for speed, then server)
      final doc = await _firestoreInstance.collection('users').doc(uid).get(
        const GetOptions(source: Source.serverAndCache),
      );
      
      if (doc.exists) {
        print('[AuthService] User document found directly by UID');
        try {
          return User.fromFirestore(doc);
        } catch (e) {
          print('[AuthService] Error parsing user document: $e');
          // If document exists but can't be parsed, try to create a new one from Firebase Auth
          return await _createUserDocumentFromAuth(uid);
        }
      }
      
      print('[AuthService] User document not found by UID, trying query...');
      // If not found, try to find by Firebase Auth UID (for app-specific users)
      final querySnapshot = await _firestoreInstance
          .collection('users')
          .where('id', isEqualTo: uid)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache));
      
      if (querySnapshot.docs.isNotEmpty) {
        print('[AuthService] User document found via query');
        try {
          return User.fromFirestore(querySnapshot.docs.first);
        } catch (e) {
          print('[AuthService] Error parsing user document from query: $e');
          return await _createUserDocumentFromAuth(uid);
        }
      }
      
      print('[AuthService] WARNING: User document not found in Firestore for UID: $uid');
      print('[AuthService] Attempting to create user document from Firebase Auth data...');
      
      // If user document doesn't exist, try to create it from Firebase Auth data
      try {
        final createdUser = await _createUserDocumentFromAuth(uid);
        if (createdUser != null) {
          print('[AuthService] Successfully created user document');
          return createdUser;
        } else {
          print('[AuthService] Failed to create user document - returned null');
          throw Exception('User document does not exist and could not be created');
        }
      } catch (e) {
        print('[AuthService] Exception while creating user document: $e');
        rethrow;
      }
    } catch (e) {
      print('[AuthService] ERROR getting user data: $e');
      print('[AuthService] Stack trace: ${StackTrace.current}');
      throw Exception('Failed to get user data: $e');
    }
  }

  // Create user document from Firebase Auth data if it doesn't exist
  Future<User?> _createUserDocumentFromAuth(String uid) async {
    try {
      print('[AuthService] Creating user document from Firebase Auth for UID: $uid');
      
      // Get Firebase Auth user - try to reload to ensure we have latest data
      var firebaseUser = _authInstance.currentUser;
      if (firebaseUser == null || firebaseUser.uid != uid) {
        print('[AuthService] Firebase Auth user not found or UID mismatch. Current user: ${firebaseUser?.uid}, Expected: $uid');
        // Try to reload the user
        try {
          await firebaseUser?.reload();
          firebaseUser = _authInstance.currentUser;
          if (firebaseUser == null || firebaseUser.uid != uid) {
            print('[AuthService] Still no matching user after reload');
            throw Exception('Firebase Auth user not available');
          }
        } catch (e) {
          print('[AuthService] Failed to reload user: $e');
          throw Exception('Cannot create user document: Firebase Auth user not available');
        }
      }

      // Extract email and determine user type from email suffix
      final email = firebaseUser.email ?? '';
      if (email.isEmpty) {
        throw Exception('User email is empty, cannot create user document');
      }

      UserType userType = UserType.customer; // default
      
      if (email.contains('+driver@')) {
        userType = UserType.driver;
      } else if (email.contains('+restaurant@')) {
        userType = UserType.restaurant;
      } else if (email.contains('+customer@')) {
        userType = UserType.customer;
      }

      // Extract original email (remove suffix)
      String originalEmail = email;
      if (email.contains('+')) {
        final parts = email.split('+');
        if (parts.length > 1) {
          final domainPart = parts[1].split('@');
          if (domainPart.length > 1) {
            originalEmail = '${parts[0]}@${domainPart[1]}';
          }
        }
      }

      print('[AuthService] Creating user document with email: $originalEmail, type: $userType');
      
      // Create user document
      final now = DateTime.now();
      final user = User(
        id: uid,
        email: originalEmail,
        name: firebaseUser.displayName ?? 'Driver',
        phone: firebaseUser.phoneNumber ?? '',
        userType: userType,
        createdAt: now,
        updatedAt: now,
      );

      // Save to Firestore with error handling
      try {
        await _firestoreInstance
            .collection('users')
            .doc(uid)
            .set(user.toFirestore(), SetOptions(merge: false));
        print('[AuthService] User document created successfully in Firestore');
      } catch (e) {
        print('[AuthService] ERROR writing user document to Firestore: $e');
        // Check if it's a permission error
        if (e.toString().contains('permission') || e.toString().contains('PERMISSION_DENIED')) {
          throw Exception('Permission denied: Cannot create user document. Please check Firestore security rules.');
        }
        rethrow;
      }
      
      // If driver, also create driver document
      if (userType == UserType.driver) {
        print('[AuthService] Creating driver document...');
        try {
          final driver = Driver(
            id: uid,
            name: user.name,
            email: user.email,
            phone: user.phone,
            vehicleType: '',
            licenseNumber: '',
            status: DriverStatus.available,
            isVerified: true,
            isActive: true,
            createdAt: now,
            updatedAt: now,
          );
          await _firestoreInstance
              .collection('drivers')
              .doc(uid)
              .set(driver.toFirestore(), SetOptions(merge: false));
          print('[AuthService] Driver document created successfully');
        } catch (e) {
          print('[AuthService] WARNING: Failed to create driver document: $e');
          // Don't fail the whole login if driver document creation fails
          // The user document is more important
        }
      }

      // Return the created user
      print('[AuthService] Successfully created and returning user document');
      return user;
    } catch (e, stackTrace) {
      print('[AuthService] ERROR creating user document from Auth: $e');
      print('[AuthService] Stack trace: $stackTrace');
      // Re-throw with more context
      throw Exception('Failed to create user document: $e');
    }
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
          status: DriverStatus.available, // Set as available by default
          isVerified: true, // Set as verified by default for testing
          isActive: true, // Set as active by default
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
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      default:
        return 'An error occurred: ${e.message}';
    }
  }
}

