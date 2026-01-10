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

  // Stream menu items for real-time updates
  Stream<List<models.MenuItem>> streamMenuItems(String restaurantId) {
    return _firestore
        .collection('menuItems')
        .where('restaurantId', isEqualTo: restaurantId)
        .where('isAvailable', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => models.MenuItem.fromFirestore(doc))
          .toList();
    });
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
        final order = models.Order.fromFirestore(doc);
        print('[FirestoreService] getOrder($orderId):');
        print('  - driverId: ${order.driverId}');
        print('  - status: ${order.status.name}');
        print('  - restaurantId: ${order.restaurantId}');
        return order;
      }
      print('[FirestoreService] getOrder($orderId): Order not found');
      return null;
    } catch (e) {
      print('[FirestoreService] getOrder($orderId) ERROR: $e');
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
    print('[FirestoreService] Setting up stream for restaurant: $restaurantId');
    return _firestore
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          print('[FirestoreService] 🔔 Stream snapshot: ${snapshot.docs.length} documents');
          
          final orders = <models.Order>[];
          int unassignedCount = 0;
          
          for (final doc in snapshot.docs) {
            try {
              final order = models.Order.fromFirestore(doc);
              
              // Only filter out deleted orders
              if (!(order.specialInstructions?.contains('[DELETED BY RESTAURANT]') ?? false)) {
                orders.add(order);
                if (order.driverId == null) {
                  unassignedCount++;
                  print('[FirestoreService] WARNING: UNASSIGNED: ${doc.id.substring(0, 8)} status=${order.status.name}');
                }
              }
            } catch (e) {
              print('[FirestoreService] Error parsing order ${doc.id}: $e');
            }
          }
          
          print('[FirestoreService] Returning ${orders.length} orders (${unassignedCount} unassigned)');
          return orders;
        })
        .handleError((error, stackTrace) {
          print('[FirestoreService] ERROR in getRestaurantOrders: $error');
          return <models.Order>[];
        });
  }

  Stream<List<models.Order>> getDriverOrders(String driverId) {
    print('[FirestoreService] ========================================');
    print('[FirestoreService] getDriverOrders called');
    print('[FirestoreService] Driver ID: $driverId');
    print('[FirestoreService] Setting up stream for orders where driverId == $driverId');
    print('[FirestoreService] ========================================');
    
    // Use simpler query without orderBy to avoid index requirement
    // We'll sort in memory instead
    return _firestore
        .collection('orders')
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .map((snapshot) {
          print('[FirestoreService] ========================================');
          print('[FirestoreService] Stream snapshot received for driver $driverId');
          print('[FirestoreService] Found ${snapshot.docs.length} documents');
          
          final orders = <models.Order>[];
          for (final doc in snapshot.docs) {
            try {
              final order = models.Order.fromFirestore(doc);
              // Filter out deleted orders
              if (!(order.specialInstructions?.contains('[DELETED BY DRIVER]') ?? false)) {
                orders.add(order);
                print('[FirestoreService]  Order ${doc.id.substring(0, 8)}: status=${order.status.name}, driverId=${order.driverId}');
              } else {
                print('[FirestoreService]  Skipping deleted order ${doc.id.substring(0, 8)}');
              }
            } catch (e) {
              print('[FirestoreService] ERROR: Error parsing order ${doc.id}: $e');
            }
          }
          
          // Sort by createdAt descending in memory (newest first)
          orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          
          print('[FirestoreService] Returning ${orders.length} orders for driver $driverId (sorted by date)');
          print('[FirestoreService] ========================================');
          return orders;
        })
        .handleError((error, stackTrace) {
          print('[FirestoreService] ERROR: ERROR in getDriverOrders stream: $error');
          print('[FirestoreService] Stack: ${stackTrace.toString().split('\n').take(5).join('\n')}');
          return <models.Order>[];
        });
  }

  Stream<List<models.Order>> getAvailableOrders() {
    // Get orders that are either:
    // 1. Unassigned (driverId is null AND pendingDriverId is null)
    // 2. Pending assignment for this driver (pendingDriverId == driverId, but we need to filter by driverId in memory)
    // We'll fetch all unassigned orders and orders with pendingDriverId, then filter in memory
    final List<String> availableStatuses = ['pending', 'confirmed', 'preparing', 'ready'];
    
    print('[FirestoreService] ========================================');
    print('[FirestoreService] Fetching available orders');
    print('[FirestoreService] Statuses: $availableStatuses');
    print('[FirestoreService] Will include: unassigned orders AND orders pending for this driver');
    print('[FirestoreService] ========================================');
    
    try {
      // Fetch orders where driverId is null (unassigned or pending)
      return _firestore
          .collection('orders')
          .where('driverId', isNull: true)
          .snapshots()
          .map((snapshot) {
            print('[FirestoreService] Found ${snapshot.docs.length} orders with driverId == null');
            
            // Filter by status and check for pendingDriverId
            final filteredDocs = snapshot.docs.where((doc) {
              final data = doc.data();
              final status = data['status']?.toString().toLowerCase();
              final hasValidStatus = availableStatuses.any((s) => s.toLowerCase() == status);
              return hasValidStatus;
            }).toList();
            
            print('[FirestoreService] After status filter: ${filteredDocs.length} orders');
            
            final orders = filteredDocs
                .map((doc) {
                  try {
                    final data = doc.data();
                    final pendingDriverId = data['pendingDriverId'] as String?;
                    
                    // Include order if:
                    // 1. No pendingDriverId (unassigned - available to all drivers)
                    // 2. Has pendingDriverId (assigned but not accepted - will be filtered by driverId in provider)
                    // We'll filter by driverId in the provider since we don't have driverId here
                    
                    final order = models.Order.fromFirestore(doc);
                    if (pendingDriverId != null) {
                      print('[FirestoreService] ✓ Pending order ${doc.id}: pendingDriverId=$pendingDriverId');
                    } else {
                      print('[FirestoreService] ✓ Unassigned order ${doc.id}: available to all drivers');
                    }
                    return order;
                  } catch (e, stackTrace) {
                    print('[FirestoreService] ✗ Error parsing order ${doc.id}: $e');
                    return null;
                  }
                })
                .whereType<models.Order>()
                .toList();
            
            // Sort by createdAt descending
            orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            
            print('[FirestoreService] ========================================');
            print('[FirestoreService] Final result: ${orders.length} available orders');
            print('[FirestoreService] ========================================');
            
            return orders;
          })
          .handleError((error, stackTrace) {
            print('[FirestoreService] ✗✗✗ ERROR in getAvailableOrders stream ✗✗✗');
            print('[FirestoreService] Error: $error');
            return <models.Order>[];
          });
    } catch (e, stackTrace) {
      print('[FirestoreService] ✗✗✗ EXCEPTION in getAvailableOrders ✗✗✗');
      print('[FirestoreService] Exception: $e');
      return Stream.value(<models.Order>[]);
    }
  }
  
  // Get available orders for a specific driver (filters by pendingDriverId)
  Stream<List<models.Order>> getAvailableOrdersForDriver(String driverId) {
    return getAvailableOrders().map((orders) {
      // Filter to show:
      // 1. Orders with no pendingDriverId (unassigned - available to all)
      // 2. Orders with pendingDriverId == this driverId (assigned to this driver, waiting for acceptance)
      return orders.where((order) {
        // We need to check the pendingDriverId from Firestore
        // Since Order model might not have this field, we'll need to fetch it
        // For now, return all unassigned orders - the provider will filter by pendingDriverId
        return true; // Will be filtered in provider
      }).toList();
    });
  }

  // Driver operations
  Future<List<models.Driver>> getAvailableDrivers() async {
    try {
      // Get drivers who are currently active, available, AND have location sharing enabled
      final snapshot = await _firestore
          .collection('drivers')
          .where('isActive', isEqualTo: true)
          .where('status', isEqualTo: 'available')
          .where('isLocationSharingEnabled', isEqualTo: true)
          .get();
      
      final drivers = snapshot.docs
          .map((doc) => models.Driver.fromFirestore(doc))
          .toList();
      
      print('[FirestoreService] Found ${drivers.length} available drivers with location sharing enabled');
      
      // Fetch real-time locations from driver_locations collection
      final driversWithLocations = <models.Driver>[];
      for (final driver in drivers) {
        // CRITICAL: Clear old location from drivers collection first
        // We will only set currentLocation if we have a valid recent real-time location
        var driverToProcess = driver.copyWith(currentLocation: null);
        try {
          final locationDoc = await _firestore
              .collection('driver_locations')
              .doc(driver.id)
              .get();
          
          if (locationDoc.exists) {
            final locationData = locationDoc.data();
            final lat = (locationData?['latitude'] as num?)?.toDouble();
            final lng = (locationData?['longitude'] as num?)?.toDouble();
            final timestamp = locationData?['timestamp'] as Timestamp?;
            
            // Check if location is recent (within last 5 minutes - reasonable for delivery)
            bool isLocationRecent = false;
            int ageInMinutes = 999;
            int ageInSeconds = 999;
            if (timestamp != null) {
              final locationTime = timestamp.toDate();
              final now = DateTime.now();
              final age = now.difference(locationTime);
              ageInMinutes = age.inMinutes;
              ageInSeconds = age.inSeconds;
              isLocationRecent = ageInSeconds < 300; // Location must be less than 5 minutes old (300 seconds)
              
              print('[FirestoreService] Driver ${driver.id} location age: $ageInMinutes min ${ageInSeconds % 60} sec (${ageInSeconds} total seconds)');
            } else {
              print('[FirestoreService] WARNING: Driver ${driver.id}: No timestamp in location document');
            }
            
            // Validate location coordinates (should be in Hungary/Pécs area)
            // Pécs is around 46.0725, 18.2308
            // Hungary roughly: lat 45.7-48.6, lng 16.1-22.9
            // Pécs area: lat 45.8-46.3, lng 17.8-18.6 (more specific)
            final isValidHungaryLocation = lat != null && lng != null &&
                lat >= 45.0 && lat <= 49.0 &&
                lng >= 16.0 && lng <= 23.0 &&
                !(lat == 0.0 && lng == 0.0);
            
            // Additional check: if location is very far from Pécs (like Budapest), reject it
            // Budapest is around 47.4979, 19.0402
            // Distance from Pécs to Budapest is ~200km
            final isBudapest = lat != null && lng != null &&
                lat >= 47.0 && lat <= 48.0 &&
                lng >= 19.0 && lng <= 20.0;
            
            final isNearPecs = lat != null && lng != null &&
                lat >= 45.8 && lat <= 46.5 &&
                lng >= 17.8 && lng <= 18.6;
            
            if (lat != null && lng != null && isLocationRecent && isValidHungaryLocation) {
              // REJECT Budapest coordinates - they're too far for Pécs delivery
              if (isBudapest) {
                print('[FirestoreService] ERROR: REJECTING: Driver ${driver.id} location is in Budapest ($lat, $lng)');
                print('[FirestoreService]   Budapest is ~170km from Pécs - too far for local delivery');
                print('[FirestoreService]   Driver needs to be in Pécs area.');
                // Don't use this location - driverToProcess already has currentLocation: null
                driversWithLocations.add(driverToProcess);
              } else if (!isNearPecs) {
                // Calculate approximate distance from Pécs
                final approxDistance = ((lat - 46.0725).abs() * 111 + (lng - 18.2308).abs() * 111 * 0.6);
                print('[FirestoreService] WARNING: Driver ${driver.id}: Location is in Hungary but far from Pécs ($lat, $lng)');
                print('[FirestoreService]   Approximate distance from Pécs: ~${approxDistance.toStringAsFixed(1)} km');
                
                // If more than 30km from Pécs, reject it
                if (approxDistance > 30) {
                  print('[FirestoreService] ERROR: REJECTING: Location is more than 30km from Pécs - too far for local delivery');
                  // driverToProcess already has currentLocation: null
                  driversWithLocations.add(driverToProcess);
                } else {
                  // Within 30km but not near Pécs - still use it but log warning
                  print('[FirestoreService]  Using location (within 30km of Pécs): $lat, $lng');
                  final updatedDriver = driverToProcess.copyWith(
                    currentLocation: GeoPoint(lat, lng),
                  );
                  driversWithLocations.add(updatedDriver);
                }
              } else {
                // Near Pécs - use it
                print('[FirestoreService]  Using REAL-TIME location for driver ${driver.id}: $lat, $lng (age: $ageInMinutes min)');
                final updatedDriver = driverToProcess.copyWith(
                  currentLocation: GeoPoint(lat, lng),
                );
                driversWithLocations.add(updatedDriver);
              }
            } else {
              if (lat == null || lng == null) {
                print('[FirestoreService] WARNING: Driver ${driver.id}: Location data missing (lat: $lat, lng: $lng)');
              } else if (!isLocationRecent) {
                print('[FirestoreService] WARNING: Driver ${driver.id}: Location is too old ($ageInMinutes min ${ageInSeconds % 60} sec, max 5 min allowed) - NOT USING');
              } else if (!isValidHungaryLocation) {
                print('[FirestoreService] WARNING: Driver ${driver.id}: Location coordinates invalid or outside Hungary ($lat, $lng) - NOT USING');
              }
              // CRITICAL: Don't use old currentLocation from drivers collection
              // Only include driver if we have valid recent real-time location
              // Clear the currentLocation to prevent using stale data
              print('[FirestoreService] ERROR: Driver ${driver.id}: Clearing location - will show as "Location unavailable"');
              // driverToProcess already has currentLocation: null
              driversWithLocations.add(driverToProcess);
            }
          } else {
            print('[FirestoreService] WARNING: Driver ${driver.id}: No location document in driver_locations collection');
            // CRITICAL: Clear old location from drivers collection
            // driverToProcess already has currentLocation: null
            driversWithLocations.add(driverToProcess);
          }
        } catch (e) {
          print('[FirestoreService] Error fetching location for driver ${driver.id}: $e');
          // CRITICAL: Clear old location even on error
          // driverToProcess already has currentLocation: null
          driversWithLocations.add(driverToProcess);
        }
      }
      
      return driversWithLocations;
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

  // Driver assignment (from restaurant - creates pending assignment)
  Future<void> assignDriverToOrder(String orderId, String driverId) async {
    try {
      print('[FirestoreService] ========================================');
      print('[FirestoreService] assignDriverToOrder called (RESTAURANT ASSIGNMENT)');
      print('[FirestoreService] Order ID: $orderId');
      print('[FirestoreService] Driver ID: $driverId');
      print('[FirestoreService] This creates a PENDING assignment - driver must accept');
      print('[FirestoreService] ========================================');
      
      // Get current order to check status
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        print('[FirestoreService] ERROR: ERROR: Order not found: $orderId');
        throw Exception('Order not found');
      }
      
      final orderData = orderDoc.data() as Map<String, dynamic>;
      final currentStatus = orderData['status'] as String;
      final currentDriverId = orderData['driverId'] as String?;
      final currentPendingDriverId = orderData['pendingDriverId'] as String?;
      
      print('[FirestoreService] Current order state:');
      print('  - Status: $currentStatus');
      print('  - Current driverId: ${currentDriverId ?? "NULL"}');
      print('  - Current pendingDriverId: ${currentPendingDriverId ?? "NULL"}');
      
      // Allow assignment from pending/confirmed/ready/preparing. If pending, move to confirmed.
      final bool shouldConfirmOnAssign = currentStatus == 'pending';
      final bool canAssign = currentStatus == 'pending' || currentStatus == 'confirmed' || currentStatus == 'ready' || currentStatus == 'preparing';
      if (!canAssign) {
        print('[FirestoreService] ERROR: ERROR: Cannot assign driver to order with status: $currentStatus');
        throw Exception('Cannot assign driver to order with status: $currentStatus');
      }

      // CRITICAL: Use pendingDriverId instead of driverId
      // This allows the order to appear in "Available Orders" for the driver
      // driverId will only be set when the driver accepts the order
      final Map<String, dynamic> updateData = {
        'pendingDriverId': driverId, // Pending assignment - driver must accept
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'restaurant',
      };
      if (shouldConfirmOnAssign) {
        updateData['status'] = 'confirmed';
        print('[FirestoreService] Order status will be changed from pending to confirmed');
      }

      print('[FirestoreService] Updating order with:');
      print('  - pendingDriverId: $driverId (NOT driverId - driver must accept)');
      print('  - updatedBy: restaurant');
      if (shouldConfirmOnAssign) {
        print('  - status: confirmed');
      }

      await _firestore
          .collection('orders')
          .doc(orderId)
          .update(updateData);
      
      print('[FirestoreService]  Order updated with pending assignment');
      print('[FirestoreService] Order will appear in driver\'s "Available Orders" until accepted');
      
      // DON'T update driver status to busy yet - wait until driver accepts
      // The driver should remain available until they accept the order
      
      print('[FirestoreService] ========================================');
      print('[FirestoreService] Pending assignment complete. Driver must accept in app.');
      print('[FirestoreService] ========================================');
    } catch (e) {
      print('[FirestoreService] ERROR:ERROR:ERROR: ERROR in assignDriverToOrder: $e');
      throw Exception('Failed to assign driver to order: $e');
    }
  }
  
  // Driver accepts order (moves from pending to accepted)
  Future<void> acceptDriverAssignment(String orderId, String driverId) async {
    try {
      print('[FirestoreService] ========================================');
      print('[FirestoreService] acceptDriverAssignment called');
      print('[FirestoreService] Order ID: $orderId');
      print('[FirestoreService] Driver ID: $driverId');
      print('[FirestoreService] ========================================');
      
      // Get current order to verify pending assignment
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }
      
      final orderData = orderDoc.data() as Map<String, dynamic>;
      final pendingDriverId = orderData['pendingDriverId'] as String?;
      
      // Verify this order is pending for this driver
      if (pendingDriverId != driverId) {
        print('[FirestoreService] ERROR: ERROR: Order is not pending for this driver');
        print('  Expected pendingDriverId: $driverId');
        print('  Actual pendingDriverId: ${pendingDriverId ?? "NULL"}');
        throw Exception('Order is not pending for this driver');
      }
      
      // Move from pending to accepted
      final Map<String, dynamic> updateData = {
        'driverId': driverId, // Now officially assigned
        'pendingDriverId': FieldValue.delete(), // Remove pending field
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'driver',
      };
      
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update(updateData);
      
      print('[FirestoreService]  Order accepted - moved from pending to active');
      
      // NOW update driver status to busy
      final driverSnap = await _firestore.collection('drivers').doc(driverId).get();
      if (driverSnap.exists) {
        final data = driverSnap.data() as Map<String, dynamic>;
        final isActive = (data['isActive'] as bool?) ?? true;
        final currentDriverStatus = (data['status'] as String?) ?? 'available';
        if (isActive && currentDriverStatus != 'offline') {
          print('[FirestoreService] Updating driver status to busy');
          await _firestore.collection('drivers').doc(driverId).update({
            'status': 'busy',
            'updatedAt': Timestamp.fromDate(DateTime.now()),
          });
          print('[FirestoreService]  Driver status updated to busy');
        }
      }
      
      print('[FirestoreService] ========================================');
    } catch (e) {
      print('[FirestoreService] ERROR:ERROR:ERROR: ERROR in acceptDriverAssignment: $e');
      throw Exception('Failed to accept driver assignment: $e');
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

  // Driver reject order - unassigns driver and returns order to restaurant
  // Handles both pending assignments (pendingDriverId) and accepted assignments (driverId)
  Future<void> unassignDriverFromOrder(String orderId, String driverId) async {
    try {
      print('[FirestoreService] ========================================');
      print('[FirestoreService] unassignDriverFromOrder called');
      print('[FirestoreService] Order ID: $orderId');
      print('[FirestoreService] Driver ID: $driverId');
      print('[FirestoreService] This will ALWAYS return order to restaurant');
      
      // Get current order to check status
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }
      
      final orderData = orderDoc.data() as Map<String, dynamic>;
      final currentDriverId = orderData['driverId'] as String?;
      final currentPendingDriverId = orderData['pendingDriverId'] as String?;
      final currentStatus = orderData['status'] as String?;
      final restaurantId = orderData['restaurantId'] as String?;
      
      print('[FirestoreService] Current order state:');
      print('  - DriverId: ${currentDriverId ?? "NULL"}');
      print('  - PendingDriverId: ${currentPendingDriverId ?? "NULL"}');
      print('  - Status: $currentStatus');
      print('  - RestaurantId: $restaurantId');
      
      // Check if this is a pending assignment or accepted assignment
      final isPendingAssignment = currentPendingDriverId == driverId;
      final isAcceptedAssignment = currentDriverId == driverId;
      
      if (!isPendingAssignment && !isAcceptedAssignment) {
        print('[FirestoreService] ERROR: Driver $driverId is not assigned to this order');
        print('  Current driverId: ${currentDriverId ?? "NULL"}');
        print('  Current pendingDriverId: ${currentPendingDriverId ?? "NULL"}');
        throw Exception('Driver is not assigned to this order');
      }

      // ALWAYS return order to restaurant - remove both driverId and pendingDriverId
      // Always reset status to 'confirmed' when driver rejects, so restaurant can see it and reassign
      final Map<String, dynamic> updateData = {
        'driverId': FieldValue.delete(), // Remove accepted assignment
        'pendingDriverId': FieldValue.delete(), // Remove pending assignment
        'status': 'confirmed', // Always set to confirmed for reassignment
        'updatedAt': Timestamp.fromDate(DateTime.now()),
        'updatedBy': 'driver',
      };
      
      print('[FirestoreService] Order status reset to confirmed for reassignment');
      print('[FirestoreService] Removing driverId field using FieldValue.delete()');
      
      print('[FirestoreService] Unassigning driver...');
      print('[FirestoreService] Update data: driverId=FieldValue.delete(), status=confirmed');
      
      await _firestore
          .collection('orders')
          .doc(orderId)
          .update(updateData);
      
      print('[FirestoreService] ✓✓✓ UPDATE COMPLETED ✓✓✓');
      print('[FirestoreService] Order $orderId: driverId removed, status=confirmed');
      print('[FirestoreService] Restaurant $restaurantId should fetch this order now');
      
      // Immediately verify the update
      await Future.delayed(const Duration(milliseconds: 500));
      final verifyDoc = await _firestore.collection('orders').doc(orderId).get();
      final verifyData = verifyDoc.data();
      
      print('[FirestoreService] VERIFICATION:');
      print('  - Order exists: ${verifyDoc.exists}');
      print('  - driverId in document: ${verifyData?['driverId'] ?? "NULL (removed)"}');
      print('  - driverId field exists: ${verifyData?.containsKey('driverId')}');
      print('  - status: ${verifyData?['status']}');
      print('  - restaurantId: ${verifyData?['restaurantId']}');
      
      if (verifyData != null && !verifyData.containsKey('driverId') && verifyData['status'] == 'confirmed') {
        print('[FirestoreService]  VERIFIED: Order is correctly updated in Firestore ');
      } else {
        print('[FirestoreService] WARNING: WARNING: Order update may not be correct');
      }
      
      print('[FirestoreService] Order is now available for reassignment');
      print('[FirestoreService] Restaurant $restaurantId should see this order in their list');
      print('[FirestoreService] The stream should automatically update the restaurant app');
      print('[FirestoreService] If order does not appear, check stream logs in restaurant app');
      
      // Update driver status back to available
      final driverSnap = await _firestore.collection('drivers').doc(driverId).get();
      if (driverSnap.exists) {
        final data = driverSnap.data() as Map<String, dynamic>;
        final currentDriverStatus = (data['status'] as String?) ?? 'available';
        if (currentDriverStatus == 'busy') {
          print('[FirestoreService] Updating driver status from busy to available');
          await _firestore.collection('drivers').doc(driverId).update({
            'status': 'available',
            'updatedAt': Timestamp.fromDate(DateTime.now()),
          });
          print('[FirestoreService] ✓ Driver status updated to available');
        } else {
          print('[FirestoreService] Driver status is already $currentDriverStatus, no update needed');
        }
      }
      print('[FirestoreService] ========================================');
    } catch (e) {
      print('[FirestoreService] ✗✗✗ ERROR in unassignDriverFromOrder ✗✗✗');
      print('[FirestoreService] Error: $e');
      throw Exception('Failed to unassign driver from order: $e');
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

