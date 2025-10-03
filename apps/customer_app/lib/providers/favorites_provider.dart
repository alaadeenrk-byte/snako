import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';

class FavoritesProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
  List<MenuItem> _favorites = [];
  bool _isLoading = false;
  String? _error;

  List<MenuItem> get favorites => _favorites;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Load user's favorite items
  Future<void> loadFavorites(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      // In a real app, you would load from Firestore
      // _favorites = await _firestoreService.getUserFavorites(userId);
      
      // For now, return empty list
      _favorites = [];
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Add item to favorites
  Future<void> addToFavorites(String userId, MenuItem menuItem) async {
    _setLoading(true);
    _clearError();

    try {
      // Check if already in favorites
      if (!_favorites.any((item) => item.id == menuItem.id)) {
        _favorites.add(menuItem);
        
        // In a real app, you would save to Firestore
        // await _firestoreService.addToFavorites(userId, menuItem);
        
        notifyListeners();
      }
      
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Remove item from favorites
  Future<void> removeFromFavorites(String userId, String menuItemId) async {
    _setLoading(true);
    _clearError();

    try {
      _favorites.removeWhere((item) => item.id == menuItemId);
      
      // In a real app, you would remove from Firestore
      // await _firestoreService.removeFromFavorites(userId, menuItemId);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Check if item is in favorites
  bool isFavorite(String menuItemId) {
    return _favorites.any((item) => item.id == menuItemId);
  }

  // Search favorites
  List<MenuItem> searchFavorites(String query) {
    if (query.isEmpty) return _favorites;
    
    return _favorites.where((item) {
      return item.name.toLowerCase().contains(query.toLowerCase()) ||
             item.description.toLowerCase().contains(query.toLowerCase());
    }).toList();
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
