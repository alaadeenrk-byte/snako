import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'driver_provider.dart';

class LocationProvider extends ChangeNotifier {
  Position? _currentPosition;
  String? _currentAddress;
  bool _isLoading = false;
  String? _error;
  bool _isLocationEnabled = false;

  Position? get currentPosition => _currentPosition;
  String? get currentAddress => _currentAddress;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isLocationEnabled => _isLocationEnabled;

  Future<void> initializeLocation() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _error = 'Location services are disabled.';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Check permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _error = 'Location permissions are denied';
          _isLoading = false;
          notifyListeners();
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _error = 'Location permissions are permanently denied';
        _isLoading = false;
        notifyListeners();
        return;
      }

      _isLocationEnabled = true;
      await getCurrentLocation();
    } catch (e) {
      _error = 'Error initializing location: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> getCurrentLocation() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _currentPosition = position;
      await _getAddressFromPosition(position);
      
      // Update driver location in database
      await _updateDriverLocation(position);
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Error getting location: $e';
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> _updateDriverLocation(Position position) async {
    try {
      // This will be called from the home screen with the driver provider
      // The actual update will be handled by the driver provider
    } catch (e) {
      print('Error updating driver location: $e');
    }
  }

  Future<void> _getAddressFromPosition(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        final placemark = placemarks.first;
        _currentAddress = '${placemark.street}, ${placemark.locality}, ${placemark.country}';
      }
    } catch (e) {
      _currentAddress = 'Address not available';
    }
  }

  Future<void> startLocationTracking() async {
    if (!_isLocationEnabled) {
      await initializeLocation();
    }

    if (_isLocationEnabled) {
      // Start listening to location changes
      Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // Update every 10 meters
        ),
      ).listen((position) {
        _currentPosition = position;
        _getAddressFromPosition(position);
        notifyListeners();
      });
    }
  }

  void stopLocationTracking() {
    // Stop location tracking
    // Note: In a real app, you would need to properly manage the stream subscription
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}



