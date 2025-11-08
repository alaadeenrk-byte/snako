import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  User? _user;
  bool _isLoading = false;
  String? _error;

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;

  AuthProvider() {
    _init();
  }

  void _init() {
    _authService.authStateChanges.listen((firebase_auth.User? user) {
      if (user != null) {
        _authService.getUserData(user.uid).then((userData) {
          _user = userData;
          notifyListeners();
        });
      } else {
        _user = null;
        notifyListeners();
      }
    });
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
      final credential = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
        userType: UserType.driver,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          print('[AuthProvider] Sign in timed out');
          throw Exception('Connection timeout. Please check your internet connection and try again.');
        },
      );
      print('[AuthProvider] Sign in completed, credential: ${credential != null}');

      if (credential != null) {
        print('[AuthProvider] Fetching user data for UID: ${credential.user!.uid}');
        try {
          final userData = await _authService.getUserData(credential.user!.uid).timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              print('[AuthProvider] getUserData timed out after 15 seconds');
              throw Exception('Failed to load user data. Please check your internet connection and try again.');
            },
          );
          
          if (userData == null) {
            print('[AuthProvider] WARNING: User data is null for UID: ${credential.user!.uid}');
            _error = 'User account not found in database. Please contact support or try registering again.';
            _isLoading = false;
            notifyListeners();
            return false;
          }
          
          print('[AuthProvider] User data loaded successfully: ${userData.name} (${userData.userType})');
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
          if (errorMessage.contains('timeout') || errorMessage.contains('network')) {
            _error = 'Network timeout. Please check your internet connection and try again.';
          } else if (errorMessage.contains('Permission denied') || errorMessage.contains('PERMISSION_DENIED')) {
            _error = 'Permission denied. Please check your Firestore security rules.';
          } else if (errorMessage.contains('does not exist and could not be created')) {
            _error = 'User account not found. Please try registering again or contact support.';
          } else if (errorMessage.contains('Failed to create user document')) {
            _error = 'Failed to create user profile. Please try again or contact support.';
          } else {
            _error = 'Failed to load user profile: ${errorMessage.length > 100 ? errorMessage.substring(0, 100) : errorMessage}';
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
      if (errorMessage.contains('user-not-found') || errorMessage.contains('No user found')) {
        _error = 'No driver account found with this email.\n\nPlease make sure:\n1. You registered as a driver\n2. You are using the correct email\n3. If you just registered, wait a moment and try again';
      } else if (errorMessage.contains('wrong-password') || errorMessage.contains('Wrong password')) {
        _error = 'Incorrect password. Please try again.';
      } else if (errorMessage.contains('invalid-email')) {
        _error = 'Invalid email address. Please check your email format.';
      } else if (errorMessage.contains('Firebase configuration error') || errorMessage.contains('API key not valid')) {
        _error = 'Authentication service error. Please check your internet connection and try again.';
      } else if (errorMessage.contains('network') || errorMessage.contains('connection') || errorMessage.contains('timeout')) {
        _error = 'Network error. Please check your internet connection and try again.';
      } else {
        // Extract the actual error message if it's wrapped
        final match = RegExp(r"'([^']+)'").firstMatch(errorMessage);
        _error = match != null ? match.group(1)! : 'Login failed: ${errorMessage.length > 100 ? errorMessage.substring(0, 100) : errorMessage}';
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
      );

      if (credential != null) {
        final userData = await _authService.getUserData(credential.user!.uid);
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
        _setError('Authentication service is not properly configured. Please contact support.');
      } else if (errorMessage.contains('API key not valid')) {
        _setError('Authentication service is not properly configured. Please contact support.');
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

  Future<void> confirmPasswordReset(String code, String newPassword, String email) async {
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
        _setError('Authentication service is not properly configured. Please contact support.');
      } else if (errorMessage.contains('API key not valid')) {
        _setError('Authentication service is not properly configured. Please contact support.');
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



