import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;

class FirestoreService {
  // ...existing code...

  // Get a driver by ID
  // ...existing code...
  // Get a driver by ID
  Future<models.Driver?> getDriver(String driverId) async {
    try {
      final doc = await _firestore.collection('drivers').doc(driverId).get();
      if (doc.exists) {
        return models.Driver.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get driver: $e');
    }
  }

  // Assign an order to a driver
  Future<void> assignOrderToDriver(String orderId, String driverId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'driverId': driverId,
        'status': 'pickedUp',
      });
    } catch (e) {
      throw Exception('Failed to assign order to driver: $e');
    }
  }

  // Update order status
  Future<void> updateOrderStatus(String orderId, String status) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': status,
      });
    } catch (e) {
      throw Exception('Failed to update order status: $e');
    }
  }
  final firestore.FirebaseFirestore _firestore = firestore.FirebaseFirestore.instance;

  // Restaurant operations
  Future<List<models.Restaurant>> getRestaurants() async {
    try {
      final snapshot = await _firestore
          .collection('restaurants')
          .where('isOpen', isEqualTo: true)
          .get();
      
      return snapshot.docs
          .map((doc) => models.Restaurant.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get restaurants: $e');
    }
  }

  Future<models.Restaurant?> getRestaurant(String id) async {
    try {
      final doc = await _firestore.collection('restaurants').doc(id).get();
      if (doc.exists) {
        return models.Restaurant.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get restaurant: $e');
    }
  }

  Future<void> updateRestaurant(models.Restaurant restaurant) async {
    try {
      await _firestore
          .collection('restaurants')
          .doc(restaurant.id)
          .update(restaurant.toFirestore());
    } catch (e) {
      throw Exception('Failed to update restaurant: $e');
    }
  }

  // Menu item operations
  Future<List<models.MenuItem>> getMenuItems(String restaurantId) async {
    try {
      final snapshot = await _firestore
          .collection('menuItems')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('isAvailable', isEqualTo: true)
          .get();
      
      return snapshot.docs
          .map((doc) => models.MenuItem.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get menu items: $e');
    }
  }

  // Get all menu items from all restaurants
  Future<List<models.MenuItem>> getAllMenuItems() async {
    try {
      final snapshot = await _firestore
          .collection('menuItems')
          .where('isAvailable', isEqualTo: true)
          .get();
      
      return snapshot.docs
          .map((doc) => models.MenuItem.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get all menu items: $e');
    }
  }

  // Get menu items by category
  Future<List<models.MenuItem>> getMenuItemsByCategory(String category) async {
    try {
      print('Querying menuItems collection for category: "$category"');
      
      // First, let's get all menu items to see what's actually in the database
      final allSnapshot = await _firestore
          .collection('menuItems')
          .get();
      
      print('Total menu items in database: ${allSnapshot.docs.length}');
      
      // Show all categories that exist
      Set<String> existingCategories = {};
      for (var doc in allSnapshot.docs) {
        final data = doc.data();
        final categories = data['categories'] as List<dynamic>? ?? [];
        for (var cat in categories) {
          existingCategories.add(cat.toString());
        }
      }
      print('Existing categories in database: ${existingCategories.toList()}');
      
      // Now try the specific query - use 'categories' array field
      final snapshot = await _firestore
          .collection('menuItems')
          .where('categories', arrayContains: category)
          .where('isAvailable', isEqualTo: true)
          .get();
      
      print('Found ${snapshot.docs.length} documents for category: "$category"');
      
      // If no results, try case-insensitive search
      if (snapshot.docs.isEmpty) {
        print('No results found, trying case-insensitive search...');
        final allItems = allSnapshot.docs
            .where((doc) {
              final data = doc.data();
              final categories = data['categories'] as List<dynamic>? ?? [];
              final isAvailable = data['isAvailable'] ?? false;
              return categories.any((cat) => cat.toString().toLowerCase() == category.toLowerCase()) && isAvailable;
            })
            .toList();
        print('Found ${allItems.length} items with case-insensitive search');
        
        if (allItems.isNotEmpty) {
          final items = allItems
              .map((doc) => models.MenuItem.fromFirestore(doc))
              .toList();
          return items;
        }
      }
      
      final items = snapshot.docs
          .map((doc) => models.MenuItem.fromFirestore(doc))
          .toList();
      
      print('Successfully parsed ${items.length} menu items for category: "$category"');
      return items;
    } catch (e) {
      print('Error in getMenuItemsByCategory: $e');
      throw Exception('Failed to get menu items by category: $e');
    }
  }

  Future<void> addMenuItem(models.MenuItem menuItem) async {
    try {
      await _firestore
          .collection('menuItems')
          .add(menuItem.toFirestore());
    } catch (e) {
      throw Exception('Failed to add menu item: $e');
    }
  }

  Future<void> updateMenuItem(models.MenuItem menuItem) async {
    try {
      await _firestore
          .collection('menuItems')
          .doc(menuItem.id)
          .update(menuItem.toFirestore());
    } catch (e) {
      throw Exception('Failed to update menu item: $e');
    }
  }

  Future<void> deleteMenuItem(String menuItemId) async {
    try {
      await _firestore
          .collection('menuItems')
          .doc(menuItemId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete menu item: $e');
    }
  }

  // Order operations
  Future<String> createOrder(models.Order order) async {
    try {
      print('FirestoreService: Creating order with data: ${order.toFirestore()}');
      final docRef = await _firestore
          .collection('orders')
          .add(order.toFirestore());
      print('FirestoreService: Order created with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('FirestoreService: Error creating order: $e');
      print('FirestoreService: Error type: ${e.runtimeType}');
      throw Exception('Failed to create order: $e');
    }
  }

  Future<models.Order?> getOrder(String orderId) async {
    try {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists) {
        return models.Order.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get order: $e');
    }
  }

  Future<void> updateOrder(models.Order order) async {
    try {
      await _firestore
          .collection('orders')
          .doc(order.id)
          .update(order.toFirestore());
    } catch (e) {
      throw Exception('Failed to update order: $e');
    }
  }

  Stream<List<models.Order>> getCustomerOrders(String customerId) {
    return _firestore
        .collection('orders')
        .where('customerId', isEqualTo: customerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => models.Order.fromFirestore(doc))
            .toList());
  }

  Stream<List<models.Order>> getRestaurantOrders(String restaurantId) {
    return _firestore
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => models.Order.fromFirestore(doc))
            .toList());
  }

  Stream<List<models.Order>> getDriverOrders(String driverId) {
    return _firestore
        .collection('orders')
        .where('driverId', isEqualTo: driverId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => models.Order.fromFirestore(doc))
            .toList());
  }

  Stream<List<models.Order>> getAvailableOrders() {
    return _firestore
        .collection('orders')
        .where('status', isEqualTo: 'confirmed')
        .where('driverId', isNull: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => models.Order.fromFirestore(doc))
            .toList());
  }

  // Driver operations
  Future<List<models.Driver>> getAvailableDrivers() async {
    try {
      // Get all drivers and filter them in the app
      // This is more flexible and doesn't require specific status/verification
      final snapshot = await _firestore
          .collection('drivers')
          .get();
      
      final drivers = snapshot.docs
          .map((doc) => models.Driver.fromFirestore(doc))
          .toList();
      
      // Filter for available drivers (status = available OR offline with basic info)
      return drivers.where((driver) {
        // Include drivers that are available OR offline but have basic info filled
        return (driver.status == models.DriverStatus.available) ||
               (driver.status == models.DriverStatus.offline && 
                driver.name.isNotEmpty && 
                driver.phone.isNotEmpty);
      }).toList();
    } catch (e) {
      throw Exception('Failed to get available drivers: $e');
    }
  }

  Future<void> updateDriver(models.Driver driver) async {
    try {
      await _firestore
          .collection('drivers')
          .doc(driver.id)
          .update(driver.toFirestore());
    } catch (e) {
      throw Exception('Failed to update driver: $e');
    }
  }

  // Real-time updates
  Stream<firestore.DocumentSnapshot> getOrderStream(String orderId) {
    return _firestore.collection('orders').doc(orderId).snapshots();
  }

  Stream<firestore.DocumentSnapshot> getRestaurantStream(String restaurantId) {
    return _firestore.collection('restaurants').doc(restaurantId).snapshots();
  }

  // Driver assignment
  Future<void> assignDriverToOrder(String orderId, String driverId) async {
    try {
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update({
        'driverId': driverId,
        'status': 'confirmed',
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      throw Exception('Failed to assign driver to order: $e');
    }
  }
}

