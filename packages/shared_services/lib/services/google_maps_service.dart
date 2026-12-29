import 'dart:developer' as developer;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Comprehensive Google Maps service for navigation and location services
class GoogleMapsService {
  static const String _googleMapsUrl = 'https://www.google.com/maps/dir/';
  static const String _googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'YOUR_GOOGLE_MAPS_API_KEY',
  );

  /// Initialize Google Maps with API key
  static Future<void> initialize() async {
    // In a real implementation, you would initialize Google Maps here
    // For now, we'll just validate the API key
    if (_googleMapsApiKey == 'YOUR_GOOGLE_MAPS_API_KEY') {
      throw Exception(
        'Google Maps API key not configured. Set the API key in constants.dart',
      );
    }
  }

  /// Current location, or null when it could not be found. See [locate]
  /// for the reason.
  static Future<Position?> getCurrentLocation() async =>
      (await locate()).position;

  /// Finds the device's location and says why when it can't:
  /// 1. GPS (high accuracy, 12 s);
  /// 2. the phone's own location manager, network accuracy (12 s) — for
  ///    phones whose Google location service is slow or missing;
  /// 3. the last known position.
  static Future<LocationLookup> locate() async {
    try {
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        return const LocationLookup(LocationProblem.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationLookup(LocationProblem.deniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const LocationLookup(LocationProblem.denied);
      }
    } catch (error) {
      developer.log('Location permission check failed', error: error);
      return const LocationLookup(LocationProblem.denied);
    }

    try {
      return LocationLookup.found(
        await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 12),
        ),
      );
    } catch (error) {
      developer.log('GPS position failed', error: error);
      if (error is PermissionDeniedException) {
        return const LocationLookup(LocationProblem.denied);
      }
      if (error is LocationServiceDisabledException) {
        return const LocationLookup(LocationProblem.serviceOff);
      }
    }
    if (kIsWeb) return const LocationLookup(LocationProblem.notFound);

    try {
      return LocationLookup.found(
        await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          forceAndroidLocationManager: true,
          timeLimit: const Duration(seconds: 12),
        ),
      );
    } catch (error) {
      developer.log('Network position failed', error: error);
    }
    // Some phones (and the iPhone simulator) only report a position as a
    // location update, never to a one-off request: wait for the first one.
    try {
      return LocationLookup.found(
        await Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
          ),
        ).first.timeout(const Duration(seconds: 15)),
      );
    } catch (error) {
      developer.log('Position update failed', error: error);
    }
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return LocationLookup.found(last);
      final lastManager = await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: true,
      );
      if (lastManager != null) return LocationLookup.found(lastManager);
    } catch (error) {
      developer.log('Last known position failed', error: error);
    }
    return const LocationLookup(LocationProblem.notFound);
  }

  /// Get location stream for real-time tracking
  static Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }

  /// Open Google Maps navigation
  static Future<void> openNavigation({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String? startAddress,
    String? endAddress,
    String mode = 'driving', // driving, walking, transit
  }) async {
    try {
      String url;

      if (mode == 'driving') {
        url = '$_googleMapsUrl$startLat,$startLng/$endLat,$endLng';
      } else {
        url =
            '$_googleMapsUrl$startLat,$startLng/$endLat,$endLng?travelmode=$mode';
      }

      final uri = Uri.parse(url);

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception(
          'Could not launch Google Maps. Please install Google Maps app.',
        );
      }
    } catch (e) {
      developer.log('Error opening navigation', error: e);
      rethrow;
    }
  }

  /// Open Google Maps with specific location
  static Future<void> openLocation({
    required double latitude,
    required double longitude,
    String? address,
    int zoom = 15,
  }) async {
    try {
      final url = 'https://www.google.com/maps/@$latitude,$longitude,${zoom}z';
      final uri = Uri.parse(url);

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception(
          'Could not launch Google Maps. Please install Google Maps app.',
        );
      }
    } catch (e) {
      developer.log('Error opening location', error: e);
      rethrow;
    }
  }

  /// Calculate distance between two points in meters
  static double calculateDistance(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  /// Calculate distance in kilometers
  static double calculateDistanceKm(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return calculateDistance(startLat, startLng, endLat, endLng) / 1000;
  }

  /// Get address from coordinates
  static Future<String?> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        return '${place.street}, ${place.locality}, ${place.administrativeArea}';
      }
      return null;
    } catch (e) {
      developer.log('Error getting address', error: e);
      return null;
    }
  }

  /// Get detailed address from coordinates
  static Future<Map<String, String?>> getDetailedAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        return {
          'street': place.street,
          'locality': place.locality,
          'administrativeArea': place.administrativeArea,
          'country': place.country,
          'postalCode': place.postalCode,
          'fullAddress':
              '${place.street}, ${place.locality}, ${place.administrativeArea}',
        };
      }
      return {};
    } catch (e) {
      developer.log('Error getting detailed address', error: e);
      return {};
    }
  }

  /// Get coordinates from address
  static Future<Position?> getCoordinatesFromAddress(String address) async {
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
      developer.log('Error getting coordinates', error: e);
      return null;
    }
  }

  /// Calculate estimated travel time
  static Duration calculateEstimatedTravelTime(
    double startLat,
    double startLng,
    double endLat,
    double endLng, {
    double averageSpeedKmh = 30.0, // Average speed in km/h
  }) {
    final distanceKm = calculateDistanceKm(startLat, startLng, endLat, endLng);
    final timeHours = distanceKm / averageSpeedKmh;
    return Duration(minutes: (timeHours * 60).round());
  }

  /// Get directions between two points
  static Future<List<LatLng>> getDirections(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) async {
    try {
      // In a real implementation, you would use Google Directions API
      // For now, we'll return a simple straight line
      return [LatLng(startLat, startLng), LatLng(endLat, endLng)];
    } catch (e) {
      developer.log('Error getting directions', error: e);
      return [];
    }
  }

  /// Create markers for map
  static Set<Marker> createMarkers({
    required LatLng currentLocation,
    LatLng? restaurantLocation,
    LatLng? customerLocation,
    String? restaurantName,
    String? customerName,
  }) {
    Set<Marker> markers = {};

    // Current location marker
    markers.add(
      Marker(
        markerId: const MarkerId('current'),
        position: currentLocation,
        infoWindow: const InfoWindow(
          title: 'Your Location',
          snippet: 'Current position',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ),
    );

    // Restaurant location marker
    if (restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: restaurantLocation,
          infoWindow: InfoWindow(
            title: restaurantName ?? 'Restaurant',
            snippet: 'Pickup location',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }

    // Customer location marker
    if (customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: customerLocation,
          infoWindow: InfoWindow(
            title: customerName ?? 'Customer',
            snippet: 'Delivery location',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      );
    }

    return markers;
  }

  /// Create polylines for route
  static Set<Polyline> createPolylines(List<LatLng> points) {
    return {
      Polyline(
        polylineId: const PolylineId('route'),
        points: points,
        color: const Color(0xFF2196F3), // Blue color
        width: 5,
        patterns: [PatternItem.dash(20), PatternItem.gap(10)],
      ),
    };
  }

  /// Get camera position for map
  static CameraPosition getCameraPosition(LatLng center, {double zoom = 15.0}) {
    return CameraPosition(target: center, zoom: zoom);
  }

  /// Get bounds for multiple locations
  static LatLngBounds getBounds(List<LatLng> locations) {
    if (locations.isEmpty) {
      throw Exception('No locations provided');
    }

    double minLat = locations.first.latitude;
    double maxLat = locations.first.latitude;
    double minLng = locations.first.longitude;
    double maxLng = locations.first.longitude;

    for (LatLng location in locations) {
      minLat = minLat < location.latitude ? minLat : location.latitude;
      maxLat = maxLat > location.latitude ? maxLat : location.latitude;
      minLng = minLng < location.longitude ? minLng : location.longitude;
      maxLng = maxLng > location.longitude ? maxLng : location.longitude;
    }

    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }

  /// Check if location is within delivery radius
  static bool isWithinDeliveryRadius(
    double restaurantLat,
    double restaurantLng,
    double customerLat,
    double customerLng,
    double radiusKm,
  ) {
    final distance = calculateDistanceKm(
      restaurantLat,
      restaurantLng,
      customerLat,
      customerLng,
    );
    return distance <= radiusKm;
  }

  /// Get nearby restaurants within radius
  static Future<List<Map<String, dynamic>>> getNearbyRestaurants(
    double userLat,
    double userLng,
    double radiusKm,
  ) async {
    try {
      // In a real implementation, you would query your database
      // For now, we'll return an empty list
      return [];
    } catch (e) {
      developer.log('Error getting nearby restaurants', error: e);
      return [];
    }
  }

  /// Validate coordinates
  static bool isValidCoordinates(double latitude, double longitude) {
    return latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }

  /// Format distance for display
  static String formatDistance(double distanceMeters) {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()}m';
    } else {
      return '${(distanceMeters / 1000).toStringAsFixed(1)}km';
    }
  }

  /// Format duration for display
  static String formatDuration(Duration duration) {
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
    } else {
      return '${duration.inMinutes}m';
    }
  }

  /// Get location permission status
  static Future<LocationPermission> getLocationPermissionStatus() async {
    return await Geolocator.checkPermission();
  }

  /// Request location permission
  static Future<LocationPermission> requestLocationPermission() async {
    return await Geolocator.requestPermission();
  }

  /// Check if location services are enabled
  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Open location settings
  static Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  /// Open app settings
  static Future<void> openAppSettings() async {
    await Geolocator.openAppSettings();
  }
}

/// Why [GoogleMapsService.locate] found no position.
enum LocationProblem {
  /// Location (GPS) is switched off on the phone.
  serviceOff,

  /// Snako is not allowed to use location (can be asked again).
  denied,

  /// Blocked for good: only the phone's app settings can allow it.
  deniedForever,

  /// Allowed and on, but no position came (indoors, no signal).
  notFound,
}

/// A position, or the [problem] that stopped it.
class LocationLookup {
  final Position? position;
  final LocationProblem? problem;

  const LocationLookup(this.problem) : position = null;
  const LocationLookup.found(Position this.position) : problem = null;
}
