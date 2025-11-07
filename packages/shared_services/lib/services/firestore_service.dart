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

  // Get all restaurants (including closed ones) for admin purposes
  Future<List<models.Restaurant>> getAllRestaurants() async {
    try {
      final snapshot = await _firestore
          .collection('restaurants')
          .get();
      
      return snapshot.docs
          .map((doc) => models.Restaurant.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get all restaurants: $e');
    }
  }

  // Get restaurants with status filter
  Future<List<models.Restaurant>> getRestaurantsByStatus(bool isOpen) async {
    try {
      final snapshot = await _firestore
          .collection('restaurants')
          .where('isOpen', isEqualTo: isOpen)
          .get();
      
      return snapshot.docs
          .map((doc) => models.Restaurant.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get restaurants by status: $e');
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
            .where((order) => !(order.specialInstructions?.contains('[DELETED BY CUSTOMER]') ?? false))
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
            .where((order) => !(order.specialInstructions?.contains('[DELETED BY RESTAURANT]') ?? false))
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
            .where((order) => !(order.specialInstructions?.contains('[DELETED BY DRIVER]') ?? false))
            .toList());
  }

  Stream<List<models.Order>> getAvailableOrders() {
    // Consider orders available if unassigned and in any of these statuses
    final List<String> availableStatuses = ['confirmed', 'ready', 'preparing'];
    return _firestore
        .collection('orders')
        .where('status', whereIn: availableStatuses)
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
      // Get drivers who are currently active and available
      final snapshot = await _firestore
          .collection('drivers')
          .where('isActive', isEqualTo: true)
          .where('status', isEqualTo: 'available')
          .get();
      
      return snapshot.docs
          .map((doc) => models.Driver.fromFirestore(doc))
          .toList();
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
      // Get current order to check status
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }
      
      final orderData = orderDoc.data() as Map<String, dynamic>;
      final currentStatus = orderData['status'] as String;
      
      // Allow assignment from pending/confirmed/ready/preparing. If pending, move to confirmed.
      final bool shouldConfirmOnAssign = currentStatus == 'pending';
      final bool canAssign = currentStatus == 'pending' || currentStatus == 'confirmed' || currentStatus == 'ready' || currentStatus == 'preparing';
      if (!canAssign) {
        throw Exception('Cannot assign driver to order with status: $currentStatus');
      }

      final Map<String, dynamic> updateData = {
        'driverId': driverId,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'restaurant',
      };
      if (shouldConfirmOnAssign) {
        updateData['status'] = 'confirmed';
      }

      await _firestore
          .collection('orders')
          .doc(orderId)
          .update(updateData);
      
      // Update driver status to busy only if driver is active and not offline
      final driverSnap = await _firestore.collection('drivers').doc(driverId).get();
      if (driverSnap.exists) {
        final data = driverSnap.data() as Map<String, dynamic>;
        final isActive = (data['isActive'] as bool?) ?? true;
        final currentDriverStatus = (data['status'] as String?) ?? 'available';
        if (isActive && currentDriverStatus != 'offline') {
          await _firestore.collection('drivers').doc(driverId).update({
            'status': 'busy',
            'updatedAt': Timestamp.fromDate(DateTime.now()),
          });
        }
      }
    } catch (e) {
      throw Exception('Failed to assign driver to order: $e');
    }
  }

  // Driver pickup order
  Future<void> driverPickupOrder(String orderId, String driverId) async {
    try {
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update({
        'status': 'pickedUp',
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'driver',
      });
    } catch (e) {
      throw Exception('Failed to mark order as picked up: $e');
    }
  }

  // Driver deliver order
  Future<void> driverDeliverOrder(String orderId, String driverId) async {
    try {
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update({
        'status': 'delivered',
        'actualDeliveryTime': Timestamp.fromDate(DateTime.now()),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'driver',
      });
      
      // Update driver status back to available
      await _firestore.collection('drivers').doc(driverId).update({
        'status': 'available',
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      throw Exception('Failed to mark order as delivered: $e');
    }
  }

  // Favorites operations
  Future<List<Map<String, dynamic>>> getUserFavorites(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('favorites')
          .orderBy('createdAt', descending: true)
          .get();
      
      return snapshot.docs.map((doc) => {
        'id': doc.id,
        ...doc.data(),
      }).toList();
    } catch (e) {
      throw Exception('Failed to get user favorites: $e');
    }
  }

  Future<void> addToFavorites(String userId, models.MenuItem menuItem) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('favorites')
          .doc(menuItem.id)
          .set({
        'id': menuItem.id,
        'name': menuItem.name,
        'description': menuItem.description,
        'price': menuItem.price,
        'imageUrl': menuItem.imageUrl,
        'rating': menuItem.rating,
        'preparationTime': menuItem.preparationTime,
        'isAvailable': menuItem.isAvailable,
        'allergens': menuItem.allergens,
        'categories': menuItem.categories,
        'restaurantId': menuItem.restaurantId,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      throw Exception('Failed to add to favorites: $e');
    }
  }

  Future<void> removeFromFavorites(String userId, String menuItemId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('favorites')
          .doc(menuItemId)
          .delete();
    } catch (e) {
      throw Exception('Failed to remove from favorites: $e');
    }
  }

  /// Soft delete an order - marks it as deleted but preserves data for analytics
  /// deletedBy should be one of: 'customer', 'restaurant', 'driver'
  Future<void> deleteOrder(String orderId, String deletedBy) async {
    try {
      final order = await getOrder(orderId);
      if (order == null) {
        throw Exception('Order not found');
      }

      // Add deletion marker to specialInstructions without removing existing data
      final deletionMarker = '[DELETED BY ${deletedBy.toUpperCase()}]';
      final updatedInstructions = order.specialInstructions != null
          ? '${order.specialInstructions}\n$deletionMarker'
          : deletionMarker;

      // Update order with deletion marker (soft delete - order remains in database for analytics)
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update({
        'specialInstructions': updatedInstructions,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (e) {
      throw Exception('Failed to delete order: $e');
    }
  }

}

