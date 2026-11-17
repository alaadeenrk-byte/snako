import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart' show ProfileCompletionData;
import 'package:shared_models/models/user.dart' as UserModel;
// import 'package:shared_models/models/enums.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel.User? _user;
  bool _isLoading = false;
  String? _error;
  StreamSubscription<firebase_auth.User?>? _authStateSubscription;
  final Completer<void> _initialization = Completer<void>();

  UserModel.User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get needsPermissionSetup =>
      _user != null && !_user!.permissionSetupComplete;

  Future<void> refreshUser() async {
    final current = _authService.currentUser;
    if (current == null) {
      _user = null;
    } else {
      _user = await _authService.getUserData(
        current.uid,
        expectedType: UserModel.UserType.customer,
      );
    }
    notifyListeners();
  }

  AuthProvider() {
    _init();
  }

  /// Completes once the saved sign-in (if any) has been restored.
  Future<void> waitForInitialization() => _initialization.future;

  void _markInitialized() {
    if (!_initialization.isCompleted) _initialization.complete();
  }

  void _init() {
    // Cancel any existing subscription before creating a new one
    _authStateSubscription?.cancel();

    _authStateSubscription = _authService.authStateChanges.listen((
      firebase_auth.User? user,
    ) {
      if (user != null) {
        _authService
            .getUserData(user.uid, expectedType: UserModel.UserType.customer)
            .then((UserModel.User? userData) {
              if (_authStateSubscription != null) {
                // Check if still active
                if (userData != null &&
                    userData.userType != UserModel.UserType.customer) {
                  _error = 'This account is not registered as a customer.';
                  _user = null;
                  notifyListeners();
                  _authService.signOut();
                  _markInitialized();
                  return;
                }
                _user = userData;
                _markInitialized();
                notifyListeners();
                // Load favorites when user is authenticated
                _loadUserData();
              }
            })
            .catchError((Object error) {
              _error = 'Failed to load account profile: $error';
              _markInitialized();
              notifyListeners();
            });
      } else {
        _user = null;
        _markInitialized();
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    // CRITICAL: Cancel stream subscription to prevent memory leaks
    _authStateSubscription?.cancel();
    _authStateSubscription = null;
    super.dispose();
  }

  void _loadUserData() {
    if (_user != null) {
      // This will be called by other providers that need to load user-specific data
      // The actual loading will be handled by individual providers when they are accessed
    }
  }

  // Method to notify other providers when user logs in
  // This will be called from the UI layer to trigger data loading
  void onUserAuthenticated() {
    // This is a placeholder - actual loading will be triggered by UI
    notifyListeners();
  }

  Future<bool> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final credential = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
        userType: UserModel.UserType.customer,
      );

      if (credential?.user != null) {
        _user = await _authService.getUserData(
          credential!.user!.uid,
          expectedType: UserModel.UserType.customer,
        );
        _setLoading(false);
        return true;
      }

      _setLoading(false);
      return false;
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
      _setLoading(false);
      return false;
    }
  }

  Future<bool> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final credential = await _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        name: name,
        phone: phone,
        userType: UserModel.UserType.customer,
      );

      if (credential?.user != null) {
        _user = await _authService.getUserData(
          credential!.user!.uid,
          expectedType: UserModel.UserType.customer,
        );
        _setLoading(false);
        return true;
      }

      _setLoading(false);
      return false;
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
      _setLoading(false);
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    _setLoading(true);
    _clearError();

    try {
      _user = await _authService.signInWithGoogle(
        userType: UserModel.UserType.customer,
      );
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString().replaceFirst('Exception: ', ''));
      _setLoading(false);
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
    _setLoading(true);
    await _authService.signOut();
    _user = null;
    _setLoading(false);
    notifyListeners();
  }

  Future<void> sendPasswordResetEmail(String email) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.sendPasswordResetEmail(
        email: email,
        userType: UserModel.UserType.customer,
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
        userType: UserModel.UserType.customer,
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
        userType: UserModel.UserType.customer,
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

  Future<void> updateProfile({
    String? name,
    String? phone,
    String? profileImageUrl,
  }) async {
    if (_user == null) return;

    _setLoading(true);
    _clearError();

    try {
      final updatedUser = _user!.copyWith(
        name: name ?? _user!.name,
        phone: phone ?? _user!.phone,
        profileImageUrl: profileImageUrl ?? _user!.profileImageUrl,
        updatedAt: DateTime.now(),
      );

      await _authService.updateUserData(updatedUser);
      _user = updatedUser;
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  Future<void> updateUser(UserModel.User user) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.updateUserData(user);
      _user = user;
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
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
}
