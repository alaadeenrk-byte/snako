import 'dart:async';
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
  bool _isLoadingSelectedRestaurant = false;
  // Menu items load separately so an empty menu never re-shows the
  // restaurants spinner, and a finished load is not retried on every build.
  bool _isLoadingMenuItems = false;
  bool _allMenuItemsLoaded = false;
  String? _error;
  StreamSubscription<List<MenuItemModel.MenuItem>>? _menuItemsSubscription;

  List<RestaurantModel.Restaurant> get restaurants =>
      _filteredRestaurants.isNotEmpty ? _filteredRestaurants : _restaurants;
  List<MenuItemModel.MenuItem> get menuItems => _menuItems;
  List<MenuItemModel.MenuItem> get allMenuItems => _allMenuItems;
  List<MenuItemModel.MenuItem> get categoryMenuItems => _categoryMenuItems;
  RestaurantModel.Restaurant? get selectedRestaurant => _selectedRestaurant;
  bool get isLoading => _isLoading;
  bool get isLoadingSelectedRestaurant => _isLoadingSelectedRestaurant;
  bool get isLoadingMenuItems => _isLoadingMenuItems;
  bool get allMenuItemsLoaded => _allMenuItemsLoaded;
  bool isCategoryLoaded(String category) =>
      _categoryCache.containsKey(category);
  String? get error => _error;

  Future<void> loadRestaurants() async {
    _isLoading = true;
    _error = null;
    // Refreshing restaurants also refreshes menus (partners add dishes live).
    _allMenuItemsLoaded = false;
    _categoryCache.clear();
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

  Future<List<MenuItemModel.MenuItem>> getRestaurantMenu(
    String restaurantId,
  ) async {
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

  /// Start listening to real-time menu item updates for a restaurant
  void startMenuItemsStream(String restaurantId) {
    // Cancel existing subscription if any
    _menuItemsSubscription?.cancel();

    print(
      '[RestaurantProvider] Starting real-time menu items stream for restaurant: $restaurantId',
    );

    // Subscribe to real-time updates
    _menuItemsSubscription = _firestoreService
        .streamMenuItems(restaurantId)
        .listen(
          (menuItems) {
            print(
              '[RestaurantProvider] Menu items updated: ${menuItems.length} items',
            );
            _menuItems = menuItems;
            // Clear category cache when menu items change
            _categoryCache.clear();
            _categoryMenuItems = [];
            _currentCategory = '';
            notifyListeners();
          },
          onError: (error) {
            print('[RestaurantProvider] Error in menu items stream: $error');
            _error = error.toString();
            notifyListeners();
          },
        );
  }

  /// Stop listening to menu items stream
  void stopMenuItemsStream() {
    _menuItemsSubscription?.cancel();
    _menuItemsSubscription = null;
    print('[RestaurantProvider] Stopped menu items stream');
  }

  void selectRestaurant(String restaurantId) async {
    // Stop previous stream if any
    stopMenuItemsStream();

    _isLoadingSelectedRestaurant = true;
    _selectedRestaurant = null;
    _error = null;
    notifyListeners();

    try {
      _selectedRestaurant = await getRestaurant(restaurantId);
      if (_selectedRestaurant != null) {
        // Load menu items initially
        await getRestaurantMenu(restaurantId);
        // Start real-time stream for updates
        startMenuItemsStream(restaurantId);
      }
    } finally {
      _isLoadingSelectedRestaurant = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _menuItemsSubscription?.cancel();
    super.dispose();
  }

  // Load all menu items from all restaurants
  Future<void> loadAllMenuItems() async {
    if (_isLoadingMenuItems) return;
    _isLoadingMenuItems = true;
    notifyListeners();

    try {
      _allMenuItems = await _firestoreService.getAllMenuItems();
    } catch (e) {
      debugPrint('Could not load menu items: $e');
      _allMenuItems = [];
    } finally {
      _isLoadingMenuItems = false;
      _allMenuItemsLoaded = true;
      notifyListeners();
    }
  }

  // Load menu items by category
  Future<void> loadMenuItemsByCategory(String category) async {
    // Check if we already have this category cached
    if (_categoryCache.containsKey(category)) {
      _categoryMenuItems = _categoryCache[category]!;
      _currentCategory = category;
      return;
    }
    if (_isLoadingMenuItems) return;

    _isLoadingMenuItems = true;
    notifyListeners();

    try {
      _categoryMenuItems = await _firestoreService.getMenuItemsByCategory(
        category,
      );
    } catch (e) {
      debugPrint('Could not load menu items for $category: $e');
      _categoryMenuItems = [];
    } finally {
      // Cache empty results too, so the screen does not reload forever.
      _categoryCache[category] = _categoryMenuItems;
      _currentCategory = category;
      _isLoadingMenuItems = false;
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
      _filteredRestaurants =
          _restaurants
              .where(
                (restaurant) =>
                    restaurant.name.toLowerCase().contains(
                      query.toLowerCase(),
                    ) ||
                    restaurant.description.toLowerCase().contains(
                      query.toLowerCase(),
                    ) ||
                    restaurant.categories.any(
                      (category) =>
                          category.toLowerCase().contains(query.toLowerCase()),
                    ),
              )
              .toList();
    }
    notifyListeners();
    return _filteredRestaurants;
  }
}
