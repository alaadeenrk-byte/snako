import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class DriverProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  Driver? _driver;
  bool _isLoading = false;
  String? _error;

  Driver? get driver => _driver;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadDriver(String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final driver = await _firestoreService.getDriver(driverId);
      if (driver != null) {
        _driver = driver;
        
        // Set driver as available when they sign in
        if (driver.status == DriverStatus.offline) {
          await updateDriverStatus(DriverStatus.available);
        }
        
        // Update driver location to current location
        // This will be called from the location provider
        // await updateLocationFromCurrentPosition();
      }
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateDriver(Driver driver) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateDriver(driver);
      _driver = driver;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateDriverStatus(DriverStatus status) async {
    if (_driver != null) {
      final updatedDriver = _driver!.copyWith(
        status: status,
        updatedAt: DateTime.now(),
      );
      await updateDriver(updatedDriver);
    }
  }

  Future<void> updateLocation(double latitude, double longitude) async {
    if (_driver != null) {
      final updatedDriver = _driver!.copyWith(
        currentLocation: GeoPoint(latitude, longitude),
        updatedAt: DateTime.now(),
      );
      await updateDriver(updatedDriver);
    }
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Start location tracking
  Future<void> startLocationTracking(String driverId) async {
    try {
      await LocationTrackingService.startTracking(driverId);
    } catch (e) {
      _setError('Failed to start location tracking: $e');
    }
  }

  /// Stop location tracking
  Future<void> stopLocationTracking() async {
    try {
      await LocationTrackingService.stopTracking();
    } catch (e) {
      _setError('Failed to stop location tracking: $e');
    }
  }
}



