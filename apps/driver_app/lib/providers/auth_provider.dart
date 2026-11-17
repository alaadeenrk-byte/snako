import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart' show ProfileCompletionData;
import 'package:shared_models/shared_models.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  User? _user;
  bool _isLoading = false;
  bool _isInitializing = true;
  String? _error;
  final Completer<void> _initialization = Completer<void>();
  StreamSubscription<firebase_auth.User?>? _authStateSubscription;

  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  bool get isApproved => _user?.isApproved == true;
  bool get isRejected => !isApproved && _user?.isRejected == true;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get needsPermissionSetup =>
      _user != null && !_user!.permissionSetupComplete;

  AuthProvider() {
    _init();
  }

  void _init() {
    _authStateSubscription = _authService.authStateChanges.listen(
      (firebase_auth.User? user) async {
        try {
          _user =
              user == null
                  ? null
                  : await _authService
                      .getUserData(user.uid, expectedType: UserType.driver)
                      .timeout(const Duration(seconds: 15));
          if (_user != null && _user!.userType != UserType.driver) {
            _error = 'This account is not registered as a driver.';
            _user = null;
            await _authService.signOut();
          }
        } catch (e) {
          _error = 'Failed to load account profile: $e';
          _user = null;
        } finally {
          _isInitializing = false;
          if (!_initialization.isCompleted) {
            _initialization.complete();
          }
          notifyListeners();
        }
      },
      onError: (Object error) {
        _error = 'Failed to initialize authentication: $error';
        _isInitializing = false;
        if (!_initialization.isCompleted) {
          _initialization.complete();
        }
        notifyListeners();
      },
    );
  }

  Future<void> waitForInitialization() => _initialization.future;

  Future<void> refreshUser() async {
    final currentUser = _authService.currentUser;
    if (currentUser == null) {
      _user = null;
    } else {
      _user = await _authService.getUserData(
        currentUser.uid,
        expectedType: UserType.driver,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    super.dispose();
  }

  Future<bool> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      print('[AuthProvider] Starting sign in for: $email');
      final credential = await _authService
          .signInWithEmailAndPassword(
            email: email,
            password: password,
            userType: UserType.driver,
          )
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              print('[AuthProvider] Sign in timed out');
              throw Exception(
                'Connection timeout. Please check your internet connection and try again.',
              );
            },
          );
      print(
        '[AuthProvider] Sign in completed, credential: ${credential != null}',
      );

      if (credential != null) {
        print(
          '[AuthProvider] Fetching user data for UID: ${credential.user!.uid}',
        );
        try {
          final userData = await _authService
              .getUserData(credential.user!.uid, expectedType: UserType.driver)
              .timeout(
                const Duration(seconds: 15),
                onTimeout: () {
                  print(
                    '[AuthProvider] getUserData timed out after 15 seconds',
                  );
                  throw Exception(
                    'Failed to load user data. Please check your internet connection and try again.',
                  );
                },
              );

          if (userData == null) {
            print(
              '[AuthProvider] WARNING: User data is null for UID: ${credential.user!.uid}',
            );
            _error =
                'User account not found in database. Please contact support or try registering again.';
            _isLoading = false;
            notifyListeners();
            return false;
          }
          if (userData.userType != UserType.driver) {
            await _authService.signOut();
            _error = 'This account is not registered as a driver.';
            _isLoading = false;
            notifyListeners();
            return false;
          }

          print(
            '[AuthProvider] User data loaded successfully: ${userData.name} (${userData.userType})',
          );
          _user = userData;
          _isLoading = false;
          notifyListeners();
          return true;
        } catch (e) {
          print('[AuthProvider] Error fetching user data: $e');
          print('[AuthProvider] Error type: ${e.runtimeType}');
          print('[AuthProvider] Full error: ${e.toString()}');

          // Provide more specific error messages
          String errorMessage = e.toString();
          if (errorMessage.contains('timeout') ||
              errorMessage.contains('network')) {
            _error =
                'Network timeout. Please check your internet connection and try again.';
          } else if (errorMessage.contains('Permission denied') ||
              errorMessage.contains('PERMISSION_DENIED')) {
            _error =
                'Permission denied. Please check your Firestore security rules.';
          } else if (errorMessage.contains(
            'does not exist and could not be created',
          )) {
            _error =
                'User account not found. Please try registering again or contact support.';
          } else if (errorMessage.contains('Failed to create user document')) {
            _error =
                'Failed to create user profile. Please try again or contact support.';
          } else {
            _error =
                'Failed to load user profile: ${errorMessage.length > 100 ? errorMessage.substring(0, 100) : errorMessage}';
          }

          _isLoading = false;
          notifyListeners();
          return false;
        }
      }

      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      print('[AuthProvider] Sign in error: $e');
      print('[AuthProvider] Attempted email: $email');
      // Extract user-friendly error message
      String errorMessage = e.toString();
      if (errorMessage.contains('user-not-found') ||
          errorMessage.contains('No user found')) {
        _error =
            'No driver account found with this email.\n\nPlease make sure:\n1. You registered as a driver\n2. You are using the correct email\n3. If you just registered, wait a moment and try again';
      } else if (errorMessage.contains('wrong-password') ||
          errorMessage.contains('Wrong password')) {
        _error = 'Incorrect password. Please try again.';
      } else if (errorMessage.contains('invalid-email')) {
        _error = 'Invalid email address. Please check your email format.';
      } else if (errorMessage.contains('Firebase configuration error') ||
          errorMessage.contains('API key not valid')) {
        _error =
            'Authentication service error. Please check your internet connection and try again.';
      } else if (errorMessage.contains('network') ||
          errorMessage.contains('connection') ||
          errorMessage.contains('timeout')) {
        _error =
            'Network error. Please check your internet connection and try again.';
      } else {
        // Extract the actual error message if it's wrapped
        final match = RegExp(r"'([^']+)'").firstMatch(errorMessage);
        _error =
            match != null
                ? match.group(1)!
                : 'Login failed: ${errorMessage.length > 100 ? errorMessage.substring(0, 100) : errorMessage}';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String vehicleType,
    required String licenseNumber,
    String? referralCode,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final credential = await _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        name: name,
        phone: phone,
        userType: UserType.driver,
        vehicleType: vehicleType,
        licenseNumber: licenseNumber,
        referralCode: referralCode,
      );

      if (credential != null) {
        final userData = await _authService.getUserData(
          credential.user!.uid,
          expectedType: UserType.driver,
        );
        _user = userData;
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signInWithGoogle({String? referralCode}) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _user = await _authService.signInWithGoogle(
        userType: UserType.driver,
        referralCode: referralCode,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  bool get needsProfileCompletion =>
      _user != null && AuthService.needsProfileCompletion(_user!);

  Future<String?> completeProfile(ProfileCompletionData data) async {
    final user = _user;
    if (user == null) return 'You are signed out. Please sign in again.';
    try {
      _user = await _authService.completeProfile(
        user: user,
        name: data.name,
        phone: data.phone,
        vehicleType: data.vehicleType,
        licenseNumber: data.licenseNumber,
      );
      notifyListeners();
      return null;
    } catch (e) {
      return 'Could not save your details: ${e.toString().replaceFirst('Exception: ', '')}';
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    notifyListeners();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.sendPasswordResetEmail(
        email: email,
        userType: UserType.driver,
      );
    } catch (e) {
      String errorMessage = e.toString();
      if (errorMessage.contains('Firebase configuration error')) {
        _setError(
          'Authentication service is not properly configured. Please contact support.',
        );
      } else if (errorMessage.contains('API key not valid')) {
        _setError(
          'Authentication service is not properly configured. Please contact support.',
        );
      } else {
        _setError(errorMessage);
      }
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> verifyPasswordResetCode(String code, String email) async {
    try {
      return await _authService.verifyPasswordResetCode(
        code: code,
        email: email,
        userType: UserType.driver,
      );
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  Future<void> confirmPasswordReset(
    String code,
    String newPassword,
    String email,
  ) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.confirmPasswordReset(
        code: code,
        newPassword: newPassword,
        email: email,
        userType: UserType.driver,
      );
    } catch (e) {
      String errorMessage = e.toString();
      if (errorMessage.contains('Firebase configuration error')) {
        _setError(
          'Authentication service is not properly configured. Please contact support.',
        );
      } else if (errorMessage.contains('API key not valid')) {
        _setError(
          'Authentication service is not properly configured. Please contact support.',
        );
      } else {
        _setError(errorMessage);
      }
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
