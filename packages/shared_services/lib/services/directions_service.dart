import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';

/// Service to fetch directions from Google Directions API
class DirectionsService {
  static final PolylinePoints _polylinePoints = PolylinePoints();
  
  // API key - must be set via setApiKey() before use
  static String? _apiKey;
  
  /// Set the Google Maps API key (call this from app initialization)
  static void setApiKey(String key) {
    _apiKey = key;
  }
  
  /// Get the API key, throwing an error if not set
  static String get _requireApiKey {
    if (_apiKey == null || _apiKey!.isEmpty) {
      throw Exception('Google Maps API key not configured. Call DirectionsService.setApiKey() during app initialization.');
    }
    return _apiKey!;
  }

  /// Fetch route from Google Directions API
  static Future<List<LatLng>> getRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving', // driving, walking, bicycling, transit
  }) async {
    try {
      final uri = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json?'
        'origin=$startLat,$startLng&'
        'destination=$endLat,$endLng&'
        'mode=$mode&'
        'key=$_requireApiKey'
      );
      final response = await http.get(uri);
      if (response.statusCode != 200) {
        throw Exception('Failed to fetch directions: ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') {
        final errorMsg = data['error_message'] as String? ?? 'Unknown error';
        print('[Navigation] Directions API error: ${data['status']} - $errorMsg');
        throw Exception('Directions API returned: ${data['status']}');
      }
      if (data['routes'] == null || (data['routes'] as List).isEmpty) {
        throw Exception('No routes found');
      }
      final route = (data['routes'] as List).first as Map<String, dynamic>;
      final overviewPolyline = route['overview_polyline'] as Map<String, dynamic>;
      final points = overviewPolyline['points'] as String;
      // Decode polyline points
      final decoded = _polylinePoints.decodePolyline(points);   
      if (decoded.isEmpty) {
        throw Exception('Failed to decode polyline');
      }  
      return decoded.map((p) => LatLng(p.latitude, p.longitude)).toList();
    } catch (e) {
      print('[Navigation] Route fetch failed: $e, using fallback straight line'); // Return empty list on error
      return [];
    }}

  /// Get route polyline for display on map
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
    
    if (points.isEmpty) {
      return null;
    }
    
    return Polyline(
      polylineId: const PolylineId('route'),
      points: points,
      color: color ?? Colors.blue,
      width: width,
      geodesic: true,
    );
  }

  /// Get route information (distance, duration)
  static Future<Map<String, dynamic>?> getRouteInfo({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving',
  }) async {
    try {
      final uri = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json?'
        'origin=$startLat,$startLng&'
        'destination=$endLat,$endLng&'
        'mode=$mode&'
        'key=$_requireApiKey'
      );
      
      final response = await http.get(uri);
      
      if (response.statusCode != 200) {
        return null;
      }
      
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      
      if (data['status'] != 'OK' || 
          data['routes'] == null || 
          (data['routes'] as List).isEmpty) {
        return null;
      }
      
      final route = (data['routes'] as List).first as Map<String, dynamic>;
      final legs = route['legs'] as List;
      
      if (legs.isEmpty) {
        return null;
      }
      
      final leg = legs.first as Map<String, dynamic>;
      final distance = leg['distance'] as Map<String, dynamic>;
      final duration = leg['duration'] as Map<String, dynamic>;
      
      return {
        'distance': distance['text'] as String,
        'distanceMeters': distance['value'] as int,
        'duration': duration['text'] as String,
        'durationSeconds': duration['value'] as int,
      };
    } catch (e) {
      print('Error getting route info: $e');
      return null;
    }
  }
}

