import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class RestaurantProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  Restaurant? _restaurant;
  bool _isLoading = false;
  String? _error;

  Restaurant? get restaurant => _restaurant;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadRestaurant(String restaurantId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final restaurant = await _firestoreService.getRestaurant(restaurantId);
      _restaurant = restaurant;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateRestaurant(Restaurant restaurant) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateRestaurant(restaurant);
      _restaurant = restaurant;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateRestaurantStatus(bool isOpen) async {
    if (_restaurant != null) {
      final updatedRestaurant = _restaurant!.copyWith(
        isOpen: isOpen,
        updatedAt: DateTime.now(),
      );
      await updateRestaurant(updatedRestaurant);
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}




























































