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
                      .getUserData(user.uid, expectedType: UserType.restaurant)
                      .timeout(const Duration(seconds: 15));
          if (_user != null && _user!.userType != UserType.restaurant) {
            _error = 'This account is not registered as a restaurant.';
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
        expectedType: UserType.restaurant,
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

      final credential = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
        userType: UserType.restaurant,
      );

      if (credential != null) {
        final userData = await _authService.getUserData(
          credential.user!.uid,
          expectedType: UserType.restaurant,
        );
        if (userData?.userType != UserType.restaurant) {
          await _authService.signOut();
          throw Exception('This account is not registered as a restaurant.');
        }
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

  Future<bool> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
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
        userType: UserType.restaurant,
        referralCode: referralCode,
      );

      if (credential != null) {
        final userData = await _authService.getUserData(
          credential.user!.uid,
          expectedType: UserType.restaurant,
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
        userType: UserType.restaurant,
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
        userType: UserType.restaurant,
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
        userType: UserType.restaurant,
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
        userType: UserType.restaurant,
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
