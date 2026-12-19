import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<Order> _availableOrders = [];
  List<Order> _myOrders = [];
  bool _isLoading = false;
  String? _error;
  StreamSubscription<List<Order>>? _availableOrdersSubscription;

  List<Order> get availableOrders => _availableOrders;

  /// Open orders plus those the store offered to [driverId]; orders offered
  /// to another driver are hidden.
  List<Order> availableOrdersFor(String driverId) =>
      _availableOrders
          .where(
            (o) =>
                (o.pendingDriverId == null || o.pendingDriverId == driverId) &&
                // A multi-store cart is one trip: it is taken through the
                // first store's order, the others follow automatically.
                !(o.isGroupDelivery && !o.deliveryLead),
          )
          .toList();
  List<Order> get myOrders => _myOrders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  @override
  void dispose() {
    _availableOrdersSubscription?.cancel();
    _myOrdersSubscription?.cancel();
    super.dispose();
  }

  void loadAvailableOrders() {
    try {
      print('[OrderProvider] ========================================');
      print('[OrderProvider] loadAvailableOrders() called');
      print('[OrderProvider] Current state:');
      print('  - _availableOrders.length: ${_availableOrders.length}');
      print('  - _isLoading: $_isLoading');
      print('  - _error: $_error');
      print('[OrderProvider] ========================================');

      _isLoading = true;
      _error = null;
      notifyListeners();

      // Cancel existing subscription if any
      _availableOrdersSubscription?.cancel();
      print('[OrderProvider] Cancelled previous subscription (if any)');

      // Subscribe to available orders stream
      print('[OrderProvider] Creating new stream subscription...');
      _availableOrdersSubscription = _firestoreService.getAvailableOrders().listen(
        (orders) {
          print('[OrderProvider] ========================================');
          print('[OrderProvider] Stream emitted: ${orders.length} orders');
          print(
            '[OrderProvider] Order IDs: ${orders.map((o) => o.id.substring(0, 8)).join(", ")}',
          );
          print('[OrderProvider] Calling notifyListeners()...');

          _availableOrders = orders;
          _isLoading = false;
          _error = null;

          // Force notify listeners
          notifyListeners();

          print('[OrderProvider] notifyListeners() called');
          print(
            '[OrderProvider] Current _availableOrders.length: ${_availableOrders.length}',
          );
          print('[OrderProvider] ========================================');
        },
        onError: (e, stackTrace) {
          print('[OrderProvider] ✗✗✗ STREAM ERROR ✗✗✗');
          print('[OrderProvider] Error: $e');
          print(
            '[OrderProvider] Stack: ${stackTrace.toString().split('\n').take(3).join('\n')}',
          );
          _error = 'Failed to load available orders: ${e.toString()}';
          _isLoading = false;
          notifyListeners();
        },
        cancelOnError: false, // Keep listening even if there's an error
      );

      print('[OrderProvider] Stream subscription created');
    } catch (e) {
      print('[OrderProvider] Exception loading available orders: $e');
      _error = 'Failed to load available orders: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
    }
  }

  StreamSubscription<List<Order>>? _myOrdersSubscription;

  void loadMyOrders(String driverId) {
    try {
      print('[OrderProvider] Loading driver orders for driverId: $driverId');

      // Cancel existing subscription
      _myOrdersSubscription?.cancel();

      // Don't set loading to true immediately - let the stream handle it
      // This prevents infinite loading if stream never emits
      _error = null;
      notifyListeners();

      _myOrdersSubscription = _firestoreService
          .getDriverOrders(driverId)
          .listen(
            (orders) {
              print(
                '[OrderProvider] Received ${orders.length} orders for driver $driverId',
              );
              for (final order in orders) {
                print(
                  '   - Order ${order.id.substring(0, 8)}: status=${order.status.name}, driverId=${order.driverId}',
                );
              }
              _myOrders = orders;
              _isLoading = false;
              _error = null;
              notifyListeners();
            },
            onError: (e) {
              print('Error loading driver orders: $e');
              _error = e.toString();
              _isLoading = false;
              notifyListeners();
            },
          );
    } catch (e) {
      print('Exception loading driver orders: $e');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> acceptOrder(String orderId, String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.claimOrder(orderId, driverId);

      // Remove from available orders
      _availableOrders.removeWhere((order) => order.id == orderId);

      // Add to my orders
      final order = await _firestoreService.getOrder(orderId);
      if (order != null) {
        _myOrders.add(order);
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> declineOffer(String orderId) async {
    try {
      _error = null;
      await _firestoreService.declineOrderOffer(orderId);
      _availableOrders.removeWhere((order) => order.id == orderId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> rejectOrder(String orderId, {String? driverId}) async {
    try {
      print('[OrderProvider] ========================================');
      print('[OrderProvider] rejectOrder called');
      print('[OrderProvider] Order ID: $orderId');
      print('[OrderProvider] Driver ID: $driverId');

      _isLoading = true;
      _error = null;
      notifyListeners();

      // Always fetch the latest order state from Firestore
      final order = await _firestoreService.getOrder(orderId);
      print('[OrderProvider] Current order state from Firestore:');
      print('  - Order exists: ${order != null}');
      if (order != null) {
        print('  - Order driverId: ${order.driverId}');
        print('  - Order status: ${order.status.name}');
        print('  - Order restaurantId: ${order.restaurantId}');
      }

      // Check if this order is assigned to the driver
      if (order != null &&
          order.driverId != null &&
          driverId != null &&
          order.driverId == driverId) {
        // Order is assigned to this driver - unassign it and return to restaurant
        print(
          '[OrderProvider] ✓ Order is assigned to this driver - unassigning...',
        );
        await _firestoreService.unassignDriverFromOrder(orderId, driverId);
        print('[OrderProvider] ✓ Unassign completed successfully');

        // Remove from my orders
        _myOrders.removeWhere((order) => order.id == orderId);
        print('[OrderProvider] ✓ Removed from local myOrders list');
      } else if (order != null && order.driverId != null) {
        // Order is assigned to a different driver - can't reject
        print(
          '[OrderProvider] ✗ Order is assigned to a different driver (${order.driverId}), not this driver ($driverId)',
        );
        _error = 'This order is assigned to a different driver';
      } else {
        // Order is not assigned (available order) - just remove from local list
        // The order stays available for other drivers
        print(
          '[OrderProvider] Order is not assigned (available order) - removing from local list only',
        );
        _availableOrders.removeWhere((order) => order.id == orderId);
      }

      _isLoading = false;
      notifyListeners();
      print('[OrderProvider] ========================================');
    } catch (e, stackTrace) {
      print('[OrderProvider] ✗✗✗ ERROR rejecting order ✗✗✗');
      print('[OrderProvider] Error: $e');
      print(
        '[OrderProvider] Stack: ${stackTrace.toString().split('\n').take(5).join('\n')}',
      );
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateOrderStatus(
        orderId,
        status.toString().split('.').last,
      );

      // Update in my orders
      final index = _myOrders.indexWhere((order) => order.id == orderId);
      if (index != -1) {
        _myOrders[index] = _myOrders[index].copyWith(
          status: status,
          updatedAt: DateTime.now(),
        );
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Records a pickup the server already confirmed (HandoverScanScreen).
  Future<void> pickupOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Update local order
      final orderIndex = _myOrders.indexWhere((order) => order.id == orderId);
      if (orderIndex != -1) {
        _myOrders[orderIndex] = _myOrders[orderIndex].copyWith(
          status: OrderStatus.pickedup,
          updatedAt: DateTime.now(),
        );
      }

      _isLoading = false;
      notifyListeners();
      print('Order $orderId picked up successfully');
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      print('Error picking up order: $e');
    }
  }

  /// Records a delivery the server already confirmed (HandoverScanScreen).
  Future<void> deliverOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Update local order
      final orderIndex = _myOrders.indexWhere((order) => order.id == orderId);
      if (orderIndex != -1) {
        _myOrders[orderIndex] = _myOrders[orderIndex].copyWith(
          status: OrderStatus.delivered,
          actualDeliveryTime: DateTime.now(),
          updatedAt: DateTime.now(),
        );
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  List<Order> get activeOrders =>
      _myOrders
          .where(
            (order) =>
                order.status == OrderStatus.confirmed ||
                order.status == OrderStatus.preparing ||
                order.status == OrderStatus.ready ||
                order.status == OrderStatus.pickedup ||
                order.status == OrderStatus.pickedUp,
          )
          .toList();

  List<Order> get completedOrders =>
      _myOrders
          .where((order) => order.status == OrderStatus.delivered)
          .toList();

  Future<Order?> getOrderById(String orderId) async {
    try {
      return await _firestoreService.getOrder(orderId);
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Load today's orders for the driver
  void loadTodayOrders(String driverId) {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _firestoreService
          .getDriverOrders(driverId)
          .listen(
            (orders) {
              _myOrders = orders;
              _isLoading = false;
              notifyListeners();
            },
            onError: (e) {
              _error = e.toString();
              _isLoading = false;
              notifyListeners();
            },
          );
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Get orders by status
  List<Order> getOrdersByStatus(OrderStatus status) {
    return _myOrders.where((order) => order.status == status).toList();
  }

  /// Get total earnings from completed orders
  double getTotalEarnings() {
    // The driver earns the whole delivery fee set by Snako (road distance).
    return completedOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
  }

  /// Soft delete an order - marks it as deleted but preserves analytics data
  Future<void> deleteOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.deleteOrder(orderId, 'driver');

      // Remove from local list
      _myOrders.removeWhere((order) => order.id == orderId);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  // Track which orders are hidden from UI (doesn't affect analytics)
  final Set<String> _hiddenOrderIds = {};

  Set<String> get hiddenOrderIds => _hiddenOrderIds;

  /// Hide all orders from UI (does NOT delete - preserves analytics completely)
  /// This only affects the UI display, orders remain in database for analytics
  Future<bool> hideAllOrders() async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Mark all current orders as hidden (only affects UI, not database)
      _hiddenOrderIds.addAll(_myOrders.map((order) => order.id));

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

  /// Show hidden orders again
  void showAllOrders() {
    _hiddenOrderIds.clear();
    notifyListeners();
  }

  /// Get visible orders (excluding hidden ones)
  List<Order> get visibleOrders {
    return _myOrders
        .where((order) => !_hiddenOrderIds.contains(order.id))
        .toList();
  }
}
