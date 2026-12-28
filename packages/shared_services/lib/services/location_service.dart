import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LocationService {
  // Check if location services are enabled
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Check location permissions
  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  // Request location permission
  Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  // Get current position
  Future<Position> getCurrentPosition() async {
    bool serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    LocationPermission permission = await checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied');
    }

    // A GPS fix can take very long indoors or never come; without a limit
    // the screens waiting on it stay on "Please wait" forever. After the
    // limit, use the device's last known position when it has one.
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      Position? last;
      try {
        last = await Geolocator.getLastKnownPosition();
      } catch (_) {
        // Not available on the web.
      }
      if (last != null) return last;
      rethrow;
    }
  }

  // Get address from coordinates
  Future<String> getAddressFromCoordinates(double lat, double lng) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        return '${place.street}, ${place.locality}, ${place.administrativeArea}';
      }
      return 'Unknown location';
    } catch (e) {
      return 'Unknown location';
    }
  }

  // Get coordinates from address
  Future<Position?> getCoordinatesFromAddress(String address) async {
    try {
      List<Location> locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        return Position(
          latitude: locations.first.latitude,
          longitude: locations.first.longitude,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // Calculate distance between two points
  double calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }

  // Get GeoPoint from Position
  GeoPoint positionToGeoPoint(Position position) {
    return GeoPoint(position.latitude, position.longitude);
  }

  // Get Position from GeoPoint
  Position geoPointToPosition(GeoPoint geoPoint) {
    return Position(
      latitude: geoPoint.latitude,
      longitude: geoPoint.longitude,
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  // Stream of position updates with memory optimization
  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium, // Reduced accuracy to save memory
        distanceFilter: 50, // Update every 50 meters to reduce frequency
      ),
    );
  }

  // Calculate estimated delivery time based on distance
  int calculateEstimatedDeliveryTime(double distanceInMeters) {
    // Assuming average speed of 30 km/h in city traffic
    const double averageSpeedKmh = 30.0;
    const double averageSpeedMs = averageSpeedKmh * 1000 / 3600; // Convert to m/s
    
    double timeInSeconds = distanceInMeters / averageSpeedMs;
    int timeInMinutes = (timeInSeconds / 60).round();
    
    // Add buffer time for pickup and delivery
    return timeInMinutes + 10;
  }

  // Check if location is within delivery radius
  bool isWithinDeliveryRadius(
    double userLat,
    double userLng,
    double restaurantLat,
    double restaurantLng,
    double radiusKm,
  ) {
    double distance = calculateDistance(
      userLat,
      userLng,
      restaurantLat,
      restaurantLng,
    );
    
    return distance <= (radiusKm * 1000); // Convert km to meters
  }
}

