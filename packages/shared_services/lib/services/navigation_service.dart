import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';

class NavigationService {
  static const String _googleMapsUrl = 'https://www.google.com/maps/dir/';
  
  /// Get current location
  static Future<Position?> getCurrentLocation() async {
    try {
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

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      print('Error getting current location: $e');
      return null;
    }
  }

  /// Open Google Maps for navigation
  static Future<void> openGoogleMapsNavigation({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String? startAddress,
    String? endAddress,
  }) async {
    try {
      print('[Navigation] start=$startLat,$startLng end=$endLat,$endLng');
      // 1) Try native Google Maps intent on Android
      final androidUri = Uri.parse('google.navigation:q=$endLat,$endLng');
      final canAndroid = await canLaunchUrl(androidUri);
      print('[Navigation] google.navigation canLaunch=$canAndroid uri=$androidUri');
      if (canAndroid) {
        if (await launchUrl(androidUri, mode: LaunchMode.externalApplication)) return;
        if (await launchUrl(androidUri, mode: LaunchMode.platformDefault)) return;
      }

      // 2) Try Apple Maps scheme on iOS
      final appleUri = Uri.parse('http://maps.apple.com/?daddr=$endLat,$endLng&dirflg=d');
      final canApple = await canLaunchUrl(appleUri);
      print('[Navigation] apple maps canLaunch=$canApple uri=$appleUri');
      if (canApple) {
        if (await launchUrl(appleUri, mode: LaunchMode.externalApplication)) return;
        if (await launchUrl(appleUri, mode: LaunchMode.platformDefault)) return;
      }

      // 3) Try geo: URI
      final geoUri = Uri.parse('geo:0,0?q=$endLat,$endLng');
      final canGeo = await canLaunchUrl(geoUri);
      print('[Navigation] geo canLaunch=$canGeo uri=$geoUri');
      if (canGeo) {
        if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) return;
        if (await launchUrl(geoUri, mode: LaunchMode.platformDefault)) return;
      }

      // 4) Try Google Maps Directions API style URL
      final webDirections = Uri.parse('https://www.google.com/maps/dir/?api=1&origin=$startLat,$startLng&destination=$endLat,$endLng&travelmode=driving');
      final canWebDir = await canLaunchUrl(webDirections);
      print('[Navigation] web directions canLaunch=$canWebDir uri=$webDirections');
      if (canWebDir) {
        if (await launchUrl(webDirections, mode: LaunchMode.externalApplication)) return;
        if (await launchUrl(webDirections, mode: LaunchMode.platformDefault)) return;
      }

      // 5) Basic web dir URL fallback
      final webUri = Uri.parse('$_googleMapsUrl$startLat,$startLng/$endLat,$endLng');
      final canWeb = await canLaunchUrl(webUri);
      print('[Navigation] web basic canLaunch=$canWeb uri=$webUri');
      if (canWeb) {
        if (await launchUrl(webUri, mode: LaunchMode.externalApplication)) return;
        if (await launchUrl(webUri, mode: LaunchMode.platformDefault)) return;
      }

      throw Exception('Could not launch Google Maps');
    } catch (e) {
      print('Error opening Google Maps: $e');
      rethrow;
    }
  }

  /// Calculate distance between two points
  static double calculateDistance(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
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
      print('Error getting address: $e');
      return null;
    }
  }

  /// Get coordinates from address
  // The geocoding plugin has no web implementation, so the web (and any
  // address the platform geocoder cannot find) uses OpenStreetMap Nominatim.
  static Future<Position?> getCoordinatesFromAddress(String address) async {
    if (!kIsWeb) {
      try {
        final locations = await locationFromAddress(address);
        if (locations.isNotEmpty) {
          return _position(locations.first.latitude, locations.first.longitude);
        }
      } catch (e) {
        debugPrint('Platform geocoding failed: $e');
      }
    }
    return _geocodeWithNominatim(address);
  }

  static Future<Position?> _geocodeWithNominatim(String address) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': address,
        'format': 'json',
        'limit': '1',
        // Snako operates in Algeria; never place an address in another country.
        'countrycodes': 'dz',
      });
      // Browsers send their own User-Agent; apps must identify themselves.
      final response = await http.get(
        uri,
        headers: kIsWeb ? null : const {'User-Agent': 'snako-delivery-app'},
      );
      if (response.statusCode != 200) return null;
      final results = jsonDecode(response.body) as List<dynamic>;
      if (results.isEmpty) return null;
      final first = results.first as Map<String, dynamic>;
      return _position(
        double.parse(first['lat'] as String),
        double.parse(first['lon'] as String),
      );
    } catch (e) {
      debugPrint('Address lookup failed: $e');
      return null;
    }
  }

  static Position _position(double latitude, double longitude) => Position(
    latitude: latitude,
    longitude: longitude,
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
