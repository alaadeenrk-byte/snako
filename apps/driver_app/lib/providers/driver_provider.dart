import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import '../services/background_tracking_service.dart';
import 'package:shared_models/shared_models.dart' as models;

class DriverProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  models.Driver? _driver;
  bool _isLoading = false;
  String? _error;

  models.Driver? get driver => _driver;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadDriver(String driverId) async {
    try {
      print('[DriverProvider] Loading driver with ID: $driverId');
      _isLoading = true;
      _error = null;
      notifyListeners();

      final driver = await _firestoreService.getDriver(driverId).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          print('[DriverProvider] Timeout loading driver');
          throw Exception('Timeout loading driver data. Please check your internet connection.');
        },
      );
      
      if (driver != null) {
        print('[DriverProvider] Driver loaded successfully: ${driver.name}');
        _driver = driver;
        
        // Set driver as available when they sign in
        if (driver.status == models.DriverStatus.offline) {
          print('[DriverProvider] Setting driver status to available');
          await updateDriverStatus(models.DriverStatus.available);
        }
      } else {
        print('[DriverProvider] WARNING: Driver document not found for ID: $driverId');
        print('[DriverProvider] Attempting to create driver document...');
        
        // Try to create driver document if it doesn't exist
        // Use AuthService to get user data
        try {
          final authService = AuthService();
          final user = await authService.getUserData(driverId);
          if (user != null && user.userType == models.UserType.driver) {
            // Create driver document
            final newDriver = models.Driver(
              id: driverId,
              name: user.name,
              email: user.email,
              phone: user.phone,
              vehicleType: '',
              licenseNumber: '',
              status: models.DriverStatus.available,
              isVerified: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
            
            await _firestoreService.updateDriver(newDriver);
            _driver = newDriver;
            print('[DriverProvider] Driver document created successfully');
          } else {
            _error = 'Driver profile not found. Please contact support.';
          }
        } catch (e) {
          print('[DriverProvider] Error creating driver document: $e');
          _error = 'Driver profile not found and could not be created: $e';
        }
      }
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      print('[DriverProvider] Error loading driver: $e');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateDriver(models.Driver driver) async {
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

  Future<void> updateDriverStatus(models.DriverStatus status) async {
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
      // Enable location sharing in driver document
      if (_driver != null) {
        final updatedDriver = _driver!.copyWith(
          isLocationSharingEnabled: true,
          updatedAt: DateTime.now(),
        );
        await updateDriver(updatedDriver);
        print('[DriverProvider] Location sharing enabled for driver: $driverId');
      } else {
        // If driver not loaded, update directly in Firestore
        await FirebaseFirestore.instance
            .collection('drivers')
            .doc(driverId)
            .update({
          'isLocationSharingEnabled': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('[DriverProvider] Location sharing enabled directly in Firestore for driver: $driverId');
      }
      
      // Initialize background service only when needed (lazy initialization)
      // This prevents system crashes on app startup
      try {
        await BackgroundTrackingService.initialize();
      } catch (e) {
        print('Background service initialization warning: $e');
        // Continue without background service if initialization fails
      }
      
      await LocationTrackingService.startTracking(driverId);
      await BackgroundTrackingService.start(driverId);
    } catch (e) {
      print('Error starting location tracking: $e');
      _setError('Failed to start location tracking: $e');
      // Don't throw - allow app to continue without background tracking
    }
  }

  /// Stop location tracking
  Future<void> stopLocationTracking() async {
    try {
      // Disable location sharing in driver document
      if (_driver != null) {
        final updatedDriver = _driver!.copyWith(
          isLocationSharingEnabled: false,
          updatedAt: DateTime.now(),
        );
        await updateDriver(updatedDriver);
        print('[DriverProvider] Location sharing disabled for driver: ${_driver!.id}');
      }
      
      await LocationTrackingService.stopTracking();
      await BackgroundTrackingService.stop();
    } catch (e) {
      _setError('Failed to stop location tracking: $e');
    }
  }

  /// Get today's earnings
  double getTodayEarnings(List<models.Order> completedOrders) {
    final today = DateTime.now();
    final todayOrders = completedOrders.where((order) {
      return order.actualDeliveryTime != null &&
          order.actualDeliveryTime!.year == today.year &&
          order.actualDeliveryTime!.month == today.month &&
          order.actualDeliveryTime!.day == today.day;
    }).toList();
    
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return todayOrders.length * deliveryFee;
  }

  /// Get today's completed orders count
  int getTodayCompletedOrders(List<models.Order> completedOrders) {
    final today = DateTime.now();
    return completedOrders.where((order) {
      return order.actualDeliveryTime != null &&
          order.actualDeliveryTime!.year == today.year &&
          order.actualDeliveryTime!.month == today.month &&
          order.actualDeliveryTime!.day == today.day;
    }).length;
  }

  /// Get this month's earnings (resets each month)
  double getThisMonthEarnings(List<models.Order> completedOrders) {
    final now = DateTime.now();
    final thisMonthOrders = completedOrders.where((order) {
      return order.actualDeliveryTime != null &&
          order.actualDeliveryTime!.year == now.year &&
          order.actualDeliveryTime!.month == now.month;
    }).toList();
    
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return thisMonthOrders.length * deliveryFee;
  }

  /// Get this month's completed orders count
  int getThisMonthCompletedOrders(List<models.Order> completedOrders) {
    final now = DateTime.now();
    return completedOrders.where((order) {
      return order.actualDeliveryTime != null &&
          order.actualDeliveryTime!.year == now.year &&
          order.actualDeliveryTime!.month == now.month;
    }).length;
  }

  /// Get total earnings (all time)
  double getTotalEarnings(List<models.Order> completedOrders) {
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return completedOrders.length * deliveryFee;
  }
}



