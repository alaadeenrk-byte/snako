import 'package:flutter/foundation.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/models/restaurant.dart' as RestaurantModel;
import 'package:shared_models/models/menu_item.dart' as MenuItemModel;

class RestaurantProvider with ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
  List<RestaurantModel.Restaurant> _restaurants = [];
  List<RestaurantModel.Restaurant> _filteredRestaurants = [];
  List<MenuItemModel.MenuItem> _menuItems = [];
  List<MenuItemModel.MenuItem> _allMenuItems = [];
  List<MenuItemModel.MenuItem> _categoryMenuItems = [];
  String _currentCategory = '';
  Map<String, List<MenuItemModel.MenuItem>> _categoryCache = {};
  RestaurantModel.Restaurant? _selectedRestaurant;
  bool _isLoading = false;
  String? _error;

  List<RestaurantModel.Restaurant> get restaurants => _filteredRestaurants.isNotEmpty ? _filteredRestaurants : _restaurants;
  List<MenuItemModel.MenuItem> get menuItems => _menuItems;
  List<MenuItemModel.MenuItem> get allMenuItems => _allMenuItems;
  List<MenuItemModel.MenuItem> get categoryMenuItems => _categoryMenuItems;
  RestaurantModel.Restaurant? get selectedRestaurant => _selectedRestaurant;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadRestaurants() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _restaurants = await _firestoreService.getRestaurants();
      _error = null;
    } catch (e) {
      _error = e.toString();
      _restaurants = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Load all restaurants including closed ones
  Future<void> loadAllRestaurants() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _restaurants = await _firestoreService.getAllRestaurants();
      _error = null;
    } catch (e) {
      _error = e.toString();
      _restaurants = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Get only open restaurants
  List<RestaurantModel.Restaurant> get openRestaurants {
    return _restaurants.where((restaurant) => restaurant.isOpen).toList();
  }

  // Get only closed restaurants
  List<RestaurantModel.Restaurant> get closedRestaurants {
    return _restaurants.where((restaurant) => !restaurant.isOpen).toList();
  }

  Future<RestaurantModel.Restaurant?> getRestaurant(String restaurantId) async {
    try {
      return await _firestoreService.getRestaurant(restaurantId);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<List<MenuItemModel.MenuItem>> getRestaurantMenu(String restaurantId) async {
    try {
      _menuItems = await _firestoreService.getMenuItems(restaurantId);
      notifyListeners();
      return _menuItems;
    } catch (e) {
      _error = e.toString();
      _menuItems = [];
      notifyListeners();
      return [];
    }
  }

  void selectRestaurant(String restaurantId) async {
    _selectedRestaurant = await getRestaurant(restaurantId);
    if (_selectedRestaurant != null) {
      await getRestaurantMenu(restaurantId);
    }
    notifyListeners();
  }

  // Load all menu items from all restaurants
  Future<void> loadAllMenuItems() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _allMenuItems = await _firestoreService.getAllMenuItems();
      _error = null;
    } catch (e) {
      _error = e.toString();
      _allMenuItems = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Load menu items by category
  Future<void> loadMenuItemsByCategory(String category) async {
    // Check if we already have this category cached
    if (_categoryCache.containsKey(category) && _currentCategory == category) {
      _categoryMenuItems = _categoryCache[category]!;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      print('Loading menu items for category: $category');
      _categoryMenuItems = await _firestoreService.getMenuItemsByCategory(category);
      print('Found ${_categoryMenuItems.length} items for category: $category');
      _categoryCache[category] = _categoryMenuItems;
      _currentCategory = category;
      _error = null;
    } catch (e) {
      print('Error loading menu items for category $category: $e');
      _error = e.toString();
      _categoryMenuItems = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Clear category cache
  void clearCategoryCache() {
    _categoryCache.clear();
    _categoryMenuItems = [];
    _currentCategory = '';
    notifyListeners();
  }

  // Get menu items for a specific category (from cache or load)
  List<MenuItemModel.MenuItem> getMenuItemsForCategory(String category) {
    if (_categoryCache.containsKey(category)) {
      return _categoryCache[category]!;
    }
    return [];
  }

  List<RestaurantModel.Restaurant> searchRestaurants(String query) {
    if (query.isEmpty) {
      _filteredRestaurants = [];
    } else {
      _filteredRestaurants = _restaurants.where((restaurant) =>
        restaurant.name.toLowerCase().contains(query.toLowerCase()) ||
        restaurant.description.toLowerCase().contains(query.toLowerCase()) ||
        restaurant.categories.any((category) => 
          category.toLowerCase().contains(query.toLowerCase())
        )
      ).toList();
    }
    notifyListeners();
    return _filteredRestaurants;
  }
}