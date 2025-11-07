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

      final credential = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
        userType: UserType.restaurant,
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

  Future<bool> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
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
        userType: UserType.restaurant,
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
        userType: UserType.restaurant,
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
        userType: UserType.restaurant,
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



