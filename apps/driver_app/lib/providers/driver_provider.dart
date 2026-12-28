import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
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

      final driver = await _firestoreService
          .getDriver(driverId)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              print('[DriverProvider] Timeout loading driver');
              throw Exception(
                'Timeout loading driver data. Please check your internet connection.',
              );
            },
          );

      if (driver != null) {
        print('[DriverProvider] Driver loaded successfully: ${driver.name}');
        _driver = driver;

        // Records created before approval was enforced start inactive;
        // this driver is approved (they reached the app), so activate it.
        if (!driver.isVerified || !driver.isActive) {
          await FirebaseFirestore.instance
              .collection('drivers')
              .doc(driverId)
              .update({
                'isVerified': true,
                'isActive': true,
                'updatedAt': Timestamp.now(),
              });
          _driver = driver.copyWith(isVerified: true, isActive: true);
        }

        // Go online or offline as the driver's work mode says: manual
        // drivers stay online until they go offline themselves; scheduled
        // drivers follow their work hours.
        await applyAvailability();
        _startAvailabilityTimer();
      } else {
        print(
          '[DriverProvider] WARNING: Driver document not found for ID: $driverId',
        );
        print('[DriverProvider] Attempting to create driver document...');

        // Try to create driver document if it doesn't exist
        // Use AuthService to get user data
        try {
          final authService = AuthService();
          final user = await authService.getUserData(
            driverId,
            expectedType: models.UserType.driver,
          );
          if (user != null && user.userType == models.UserType.driver) {
            final registration =
                (await FirebaseFirestore.instance
                        .collection('users')
                        .doc(driverId)
                        .get())
                    .data() ??
                const <String, dynamic>{};
            // Create driver document
            final newDriver = models.Driver(
              id: driverId,
              name: user.name,
              email: user.email,
              phone: user.phone,
              vehicleType: registration['vehicleType'] as String? ?? '',
              licenseNumber: registration['licenseNumber'] as String? ?? '',
              // Only approved drivers reach this point (rules enforce it).
              status: models.DriverStatus.offline,
              isVerified: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );

            // The document does not exist yet, so it must be created, not updated.
            await FirebaseFirestore.instance
                .collection('drivers')
                .doc(driverId)
                .set(newDriver.toFirestore());
            _driver = newDriver;
            print('[DriverProvider] Driver document created successfully');
            // A new driver is in manual mode and online until they switch
            // off, so set the status to match the switch right away.
            await applyAvailability();
            _startAvailabilityTimer();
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

  Timer? _availabilityTimer;

  /// Re-checks the work hours every minute while the app is open, so a
  /// shift starts and ends on time. The server does the same every few
  /// minutes while the app is closed.
  void _startAvailabilityTimer() {
    _availabilityTimer?.cancel();
    _availabilityTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshAndApply(),
    );
  }

  /// Reads the driver again first: a finished job, or Snako, may have
  /// changed the status since the app loaded it.
  Future<void> _refreshAndApply() async {
    final id = _driver?.id;
    if (id == null) return;
    try {
      final fresh = await _firestoreService.getDriver(id);
      if (fresh == null) return;
      _driver = fresh;
      notifyListeners();
      await applyAvailability();
    } catch (e) {
      print('[DriverProvider] Availability check failed: $e');
    }
  }

  @override
  void dispose() {
    _availabilityTimer?.cancel();
    super.dispose();
  }

  static bool _onJob(models.DriverStatus status) =>
      status == models.DriverStatus.busy ||
      status == models.DriverStatus.onDelivery;

  /// Whether the driver is set to take orders now, whatever job they are on.
  bool get wantsToWork => _driver?.wantsToWork(DateTime.now()) ?? false;

  /// Puts the driver online or offline as their work mode says. A driver on
  /// a job keeps that status; it changes after the job.
  Future<void> applyAvailability() async {
    final driver = _driver;
    if (driver == null || _onJob(driver.status)) return;
    final wanted =
        driver.wantsToWork(DateTime.now())
            ? models.DriverStatus.available
            : models.DriverStatus.offline;
    final expiredOverride =
        driver.overrideOnline != null &&
        !driver.hasOverrideAt(DateTime.now());
    if (driver.status == wanted && !expiredOverride) return;
    await _writeFields(
      {
        'status': wanted.name,
        if (expiredOverride) 'overrideOnline': null,
        if (expiredOverride) 'overrideUntil': null,
      },
      driver.copyWith(status: wanted, clearOverride: expiredOverride),
    );
  }

  /// The driver's own online/offline switch. In manual mode it holds until
  /// they switch again; in scheduled mode it holds until the next shift
  /// change, then the work hours take over again.
  Future<void> setOnline(bool online) async {
    final driver = _driver;
    if (driver == null) return;
    final now = DateTime.now();
    final status =
        _onJob(driver.status)
            ? driver.status
            : (online
                ? models.DriverStatus.available
                : models.DriverStatus.offline);

    if (!driver.isScheduled) {
      await _writeFields(
        {'status': status.name, 'manualOffline': !online},
        driver.copyWith(status: status, manualOffline: !online),
      );
      return;
    }

    final algeriaNow = models.WeeklyHours.algeriaNow();
    final scheduleSays = driver.workHours!.isOpenAt(algeriaNow);
    if (online == scheduleSays) {
      await _writeFields(
        {'status': status.name, 'overrideOnline': null, 'overrideUntil': null},
        driver.copyWith(status: status, clearOverride: true),
      );
      return;
    }
    final change = driver.workHours!.nextChange(algeriaNow);
    final until =
        change == null
            ? now.add(const Duration(days: 7))
            : models.WeeklyHours.fromAlgeria(change);
    await _writeFields(
      {
        'status': status.name,
        'overrideOnline': online,
        'overrideUntil': Timestamp.fromDate(until),
      },
      driver.copyWith(
        status: status,
        overrideOnline: online,
        overrideUntil: until,
      ),
    );
  }

  /// Saves the work mode and, for scheduled mode, the weekly work hours,
  /// then goes online or offline to match.
  Future<void> saveWorkMode(
    models.AvailabilityMode mode,
    models.WeeklyHours? hours,
  ) async {
    final driver = _driver;
    if (driver == null) return;
    await _writeFields(
      {
        'availabilityMode': mode.name,
        if (hours != null) 'workHours': hours.toMap(),
        'overrideOnline': null,
        'overrideUntil': null,
        // Switching modes starts fresh: manual drivers start online.
        'manualOffline': false,
      },
      driver.copyWith(
        availabilityMode: mode,
        workHours: hours,
        manualOffline: false,
        clearOverride: true,
      ),
    );
    await applyAvailability();
  }

  Future<void> _writeFields(
    Map<String, dynamic> fields,
    models.Driver updated,
  ) async {
    await FirebaseFirestore.instance
        .collection('drivers')
        .doc(updated.id)
        .update({...fields, 'updatedAt': Timestamp.now()});
    _driver = updated.copyWith(updatedAt: DateTime.now());
    notifyListeners();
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
        print(
          '[DriverProvider] Location sharing enabled for driver: $driverId',
        );
      } else {
        // If driver not loaded, update directly in Firestore
        await FirebaseFirestore.instance
            .collection('drivers')
            .doc(driverId)
            .update({
              'isLocationSharingEnabled': true,
              'updatedAt': FieldValue.serverTimestamp(),
            });
        print(
          '[DriverProvider] Location sharing enabled directly in Firestore for driver: $driverId',
        );
      }

      await LocationTrackingService.startTracking(driverId);
      _locationError = null;
      notifyListeners();

      // Phones also keep sharing in the background; browsers have no
      // background service, and the open tab keeps sharing instead.
      if (!kIsWeb) {
        try {
          await BackgroundTrackingService.initialize();
          await BackgroundTrackingService.start(driverId);
        } catch (e) {
          print('Background service warning: $e');
        }
      }
    } catch (e) {
      print('Error starting location tracking: $e');
      // Kept apart from [error]: the dashboard and orders still work without
      // location; the dashboard shows a warning instead of failing.
      _locationError =
          'Location is off, so stores cannot see how close you are. '
          'Allow location for this site in your browser or phone settings.';
      notifyListeners();
      return;
    }
    if (_locationError != null) {
      _locationError = null;
      notifyListeners();
    }
  }

  String? _locationError;
  String? get locationError => _locationError;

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
        print(
          '[DriverProvider] Location sharing disabled for driver: ${_driver!.id}',
        );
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
    final todayOrders =
        completedOrders.where((order) {
          return order.actualDeliveryTime != null &&
              order.actualDeliveryTime!.year == today.year &&
              order.actualDeliveryTime!.month == today.month &&
              order.actualDeliveryTime!.day == today.day;
        }).toList();

    // The driver earns the whole delivery fee set by Snako (road distance).
    return todayOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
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
    final thisMonthOrders =
        completedOrders.where((order) {
          return order.actualDeliveryTime != null &&
              order.actualDeliveryTime!.year == now.year &&
              order.actualDeliveryTime!.month == now.month;
        }).toList();

    // The driver earns the whole delivery fee set by Snako (road distance).
    return thisMonthOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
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
    // The driver earns the whole delivery fee set by Snako (road distance).
    return completedOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
  }
}
