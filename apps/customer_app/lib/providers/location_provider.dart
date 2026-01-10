import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';

class LocationProvider extends ChangeNotifier {
  final LocationService _locationService = LocationService();
  
  Position? _currentPosition;
  String? _currentAddress;
  bool _isLoading = false;
  String? _error;
  bool _locationPermissionGranted = false;

  Position? get currentPosition => _currentPosition;
  String? get currentAddress => _currentAddress;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get locationPermissionGranted => _locationPermissionGranted;

  Future<void> initializeLocation() async {
    _setLoading(true);
    _clearError();

    try {
      // Check if location services are enabled
      final serviceEnabled = await _locationService.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled');
      }

      // Check permissions
      final permission = await _locationService.checkPermission();
      if (permission == LocationPermission.denied) {
        final newPermission = await _locationService.requestPermission();
        if (newPermission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied');
      }

      _locationPermissionGranted = true;
      await getCurrentLocation();
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  Future<void> getCurrentLocation() async {
    _setLoading(true);
    _clearError();

    try {
      _currentPosition = await _locationService.getCurrentPosition();
      
      if (_currentPosition != null) {
        _currentAddress = await _locationService.getAddressFromCoordinates(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
        );
      }
      
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  Future<String?> getAddressFromCoordinates(double lat, double lng) async {
    try {
      return await _locationService.getAddressFromCoordinates(lat, lng);
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  Future<Position?> getCoordinatesFromAddress(String address) async {
    try {
      return await _locationService.getCoordinatesFromAddress(address);
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  double calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    return _locationService.calculateDistance(lat1, lng1, lat2, lng2);
  }

  bool isWithinDeliveryRadius(
    double restaurantLat,
    double restaurantLng,
    double radiusKm,
  ) {
    if (_currentPosition == null) return false;
    
    return _locationService.isWithinDeliveryRadius(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      restaurantLat,
      restaurantLng,
      radiusKm,
    );
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}





























































