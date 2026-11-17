import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class MenuProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<MenuItem> _menuItems = [];
  bool _isLoading = false;
  String? _error;

  List<MenuItem> get menuItems => _menuItems;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadMenuItems(String restaurantId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final menuItems = await _firestoreService.getMenuItems(restaurantId);
      _menuItems = menuItems;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addMenuItem(MenuItem menuItem) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.addMenuItem(menuItem);
      // Reload menu items to avoid duplicates
      await loadMenuItems(menuItem.restaurantId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateMenuItem(MenuItem menuItem) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateMenuItem(menuItem);
      final index = _menuItems.indexWhere((item) => item.id == menuItem.id);
      if (index != -1) {
        _menuItems[index] = menuItem;
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> deleteMenuItem(String menuItemId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.deleteMenuItem(menuItemId);
      _menuItems.removeWhere((item) => item.id == menuItemId);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleMenuItemAvailability(String menuItemId) async {
    final menuItem = _menuItems.firstWhere((item) => item.id == menuItemId);
    final updatedMenuItem = menuItem.copyWith(
      isAvailable: !menuItem.isAvailable,
      updatedAt: DateTime.now(),
    );
    await updateMenuItem(updatedMenuItem);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
