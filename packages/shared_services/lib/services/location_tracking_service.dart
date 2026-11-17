import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

class LocationTrackingService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static StreamSubscription<Position>? _positionStream;
  static Timer? _updateTimer;

  /// Start tracking driver location
  static Future<void> startTracking(String driverId) async {
    // A retry must not leave a second stream and timer running.
    await stopTracking();
    try {
      // Request location permissions
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied');
      }

      // Start location updates
      _positionStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // Update every 10 meters
        ),
      ).listen(
        (Position position) {
          _updateDriverLocation(driverId, position);
        },
        onError: (error) {
          print('Location tracking error: $error');
        },
      );

      // Also update every 30 seconds as backup
      _updateTimer = Timer.periodic(const Duration(seconds: 30), (timer) async {
        try {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );
          _updateDriverLocation(driverId, position);
        } catch (e) {
          print('Error getting current position: $e');
        }
      });

    } catch (e) {
      print('Error starting location tracking: $e');
      rethrow;
    }
  }

  /// Stop tracking driver location
  static Future<void> stopTracking() async {
    await _positionStream?.cancel();
    _positionStream = null;
    _updateTimer?.cancel();
    _updateTimer = null;
  }

  /// Update driver location in Firestore (public method for manual updates)
  /// Only updates if driver has location sharing enabled
  static Future<void> updateDriverLocation(String driverId, Position position) async {
    try {
      print('[LocationTracking] Updating location for driver $driverId: ${position.latitude}, ${position.longitude}');
      
      // Check if driver has location sharing enabled
      final driverDoc = await _firestore.collection('drivers').doc(driverId).get();
      if (driverDoc.exists) {
        final driverData = driverDoc.data();
        final isLocationSharingEnabled = driverData?['isLocationSharingEnabled'] ?? false;
        
        print('[LocationTracking] Driver $driverId - isLocationSharingEnabled: $isLocationSharingEnabled');
        
        if (!isLocationSharingEnabled) {
          print('[LocationTracking] ERROR: Driver $driverId has location sharing disabled - not updating location');
          return;
        }
      } else {
        print('[LocationTracking] WARNING: Driver document not found: $driverId');
        return;
      }
      
      print('[LocationTracking]  Location sharing enabled - updating driver_locations collection');
      
      await _firestore.collection('driver_locations').doc(driverId).set({
        'driverId': driverId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'timestamp': FieldValue.serverTimestamp(),
        'accuracy': position.accuracy,
        'heading': position.heading,
        'speed': position.speed,
      }, SetOptions(merge: true));
      
      print('[LocationTracking]  Location updated successfully to driver_locations/$driverId');
    } catch (e) {
      print('[LocationTracking] ERROR: Error updating driver location: $e');
    }
  }

  /// Update driver location in Firestore (private method for internal use)
  static Future<void> _updateDriverLocation(String driverId, Position position) async {
    await updateDriverLocation(driverId, position);
  }

  /// Get driver's current location
  static Future<Map<String, dynamic>?> getDriverLocation(String driverId) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection('driver_locations')
          .doc(driverId)
          .get();
      
      if (doc.exists) {
        return doc.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error getting driver location: $e');
      return null;
    }
  }

  /// Stream driver location updates
  static Stream<Map<String, dynamic>?> streamDriverLocation(String driverId) {
    return _firestore
        .collection('driver_locations')
        .doc(driverId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        return snapshot.data() as Map<String, dynamic>;
      }
      return null;
    });
  }

  /// Calculate distance between driver and destination
  static double calculateDistance(
    double driverLat,
    double driverLng,
    double destLat,
    double destLng,
  ) {
    return Geolocator.distanceBetween(driverLat, driverLng, destLat, destLng);
  }

  /// Get estimated arrival time
  static Duration getEstimatedArrivalTime(
    double driverLat,
    double driverLng,
    double destLat,
    double destLng,
    double averageSpeedKmh,
  ) {
    double distanceKm = calculateDistance(driverLat, driverLng, destLat, destLng) / 1000;
    double timeHours = distanceKm / averageSpeedKmh;
    return Duration(minutes: (timeHours * 60).round());
  }
}
