import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:shared_utils/shared_utils.dart';

/// Driving routes from the Google Routes API.
class DirectionsService {
  static final PolylinePoints _polylinePoints = PolylinePoints();

  static String _apiKey = MapsConfig.apiKey;

  /// Overrides the Google Maps API key (defaults to [MapsConfig.apiKey]).
  static void setApiKey(String key) {
    if (key.isNotEmpty) _apiKey = key;
  }

  static Future<Map<String, dynamic>?> _computeRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    required String mode,
  }) async {
    final travelMode = switch (mode) {
      'walking' => 'WALK',
      'bicycling' => 'BICYCLE',
      'two_wheeler' => 'TWO_WHEELER',
      _ => 'DRIVE',
    };
    final response = await http.post(
      Uri.https('routes.googleapis.com', '/directions/v2:computeRoutes'),
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': _apiKey,
        'X-Goog-FieldMask':
            'routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline',
      },
      body: jsonEncode({
        'origin': {
          'location': {
            'latLng': {'latitude': startLat, 'longitude': startLng},
          },
        },
        'destination': {
          'location': {
            'latLng': {'latitude': endLat, 'longitude': endLng},
          },
        },
        'travelMode': travelMode,
      }),
    );
    if (response.statusCode != 200) {
      debugPrint('[Navigation] Routes API error ${response.statusCode}');
      return null;
    }
    final routes =
        (jsonDecode(response.body) as Map<String, dynamic>)['routes'] as List?;
    if (routes == null || routes.isEmpty) return null;
    return routes.first as Map<String, dynamic>;
  }

  /// Route points between two places; empty when no route is found.
  static Future<List<LatLng>> getRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving',
  }) async {
    try {
      final route = await _computeRoute(
        startLat: startLat,
        startLng: startLng,
        endLat: endLat,
        endLng: endLng,
        mode: mode,
      );
      final encoded = route?['polyline']?['encodedPolyline'] as String?;
      if (encoded == null) return [];
      return _polylinePoints
          .decodePolyline(encoded)
          .map((p) => LatLng(p.latitude, p.longitude))
          .toList();
    } catch (e) {
      debugPrint('[Navigation] Route fetch failed: $e');
      return [];
    }
  }

  /// Route polyline for display on the map.
  static Future<Polyline?> getRoutePolyline({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving',
    Color? color,
    int width = 5,
  }) async {
    final points = await getRoute(
      startLat: startLat,
      startLng: startLng,
      endLat: endLat,
      endLng: endLng,
      mode: mode,
    );
    if (points.isEmpty) return null;
    return Polyline(
      polylineId: const PolylineId('route'),
      points: points,
      color: color ?? Colors.blue,
      width: width,
      geodesic: true,
    );
  }

  /// Distance and travel time of the route.
  static Future<Map<String, dynamic>?> getRouteInfo({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving',
  }) async {
    try {
      final route = await _computeRoute(
        startLat: startLat,
        startLng: startLng,
        endLat: endLat,
        endLng: endLng,
        mode: mode,
      );
      if (route == null) return null;
      final meters = (route['distanceMeters'] as num?)?.toInt() ?? 0;
      final seconds =
          int.tryParse(
            (route['duration'] as String? ?? '0s').replaceAll('s', ''),
          ) ??
          0;
      final minutes = (seconds / 60).round();
      return {
        'distance':
            meters >= 1000
                ? '${(meters / 1000).toStringAsFixed(1)} km'
                : '$meters m',
        'distanceMeters': meters,
        'duration':
            minutes >= 60
                ? '${minutes ~/ 60} h ${minutes % 60} min'
                : '${minutes < 1 ? 1 : minutes} min',
        'durationSeconds': seconds,
      };
    } catch (e) {
      debugPrint('Error getting route info: $e');
      return null;
    }
  }
}
