import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart' as models;

class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<models.Order> _orders = [];
  bool _isLoading = false;
  String? _error;
  StreamSubscription<List<models.Order>>? _ordersSubscription;

  List<models.Order> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  @override
  void dispose() {
    _ordersSubscription?.cancel();
    _ordersSubscription = null;
    super.dispose();
  }

  void loadRestaurantOrders(String restaurantId) {
    // Cancel existing subscription if any
    _ordersSubscription?.cancel();

    // Fetch orders directly (more reliable than stream)
    _fetchOrdersDirectly(restaurantId);

    // Also set up stream for real-time updates
    _ordersSubscription = _firestoreService
        .getRestaurantOrders(restaurantId)
        .listen(
          (orders) {
            _orders = orders;
            _isLoading = false;
            notifyListeners();
          },
          onError: (e, stackTrace) {
            print('Stream error: $e');
            _error = e.toString();
            _isLoading = false;
            notifyListeners();
          },
          cancelOnError: false,
        );
  }

  Future<void> _fetchOrdersDirectly(String restaurantId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      print(' DIRECT FETCH: Getting orders for restaurant $restaurantId');
      final firestore = FirebaseFirestore.instance;
      final snapshot =
          await firestore
              .collection('orders')
              .where('restaurantId', isEqualTo: restaurantId)
              .get();

      print(
        ' DIRECT FETCH: Found ${snapshot.docs.length} documents in Firestore',
      );

      final orders = <models.Order>[];
      int unassignedCount = 0;

      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          final order = models.Order.fromFirestore(doc);

          // Check if deleted
          if (order.specialInstructions?.contains('[DELETED BY RESTAURANT]') ??
              false) {
            continue;
          }

          orders.add(order);

          // Check if unassigned
          if (order.driverId == null) {
            unassignedCount++;
            print(
              ' WARNING: UNASSIGNED ORDER: ${doc.id.substring(0, 8)} status=${order.status.name}',
            );
            print('   Raw data driverId: ${data['driverId']}');
            print('   Parsed driverId: ${order.driverId}');
          }
        } catch (e) {
          print(' Error parsing order ${doc.id}: $e');
        }
      }

      print(
        ' DIRECT FETCH RESULT: ${orders.length} orders, ${unassignedCount} unassigned',
      );

      _orders = orders;
      _isLoading = false;
      notifyListeners();

      print(' Orders list updated, UI should refresh');
    } catch (e, stackTrace) {
      print(' ERROR in direct fetch: $e');
      print('Stack: ${stackTrace.toString().split('\n').take(3).join('\n')}');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Force refresh orders by reloading the stream
  void refreshOrders(String restaurantId) {
    print(' Force refreshing orders for restaurant: $restaurantId');
    loadRestaurantOrders(restaurantId);
  }

  Future<List<models.Driver>> getAvailableDrivers() async {
    try {
      return await _firestoreService.getAvailableDrivers();
    } catch (e) {
      // Don't call notifyListeners() here as it might be called during build
      print('Error getting available drivers: $e');
      return [];
    }
  }

  Future<void> assignDriverToOrder(String orderId, String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.assignDriverToOrder(orderId, driverId);

      final index = _orders.indexWhere((order) => order.id == orderId);
      if (index != -1) {
        // The driver has only been offered the order (pendingDriverId);
        // driverId is set when they accept, so do not fake it locally.
        _orders[index] = _orders[index].copyWith(
          status: models.OrderStatus.confirmed,
          updatedAt: DateTime.now(),
        );
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      print('Error assigning driver: $e');
    }
  }

  Future<void> updateOrderStatus(
    String orderId,
    models.OrderStatus status,
  ) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateOrderStatus(
        orderId,
        status.toString().split('.').last,
      );

      final index = _orders.indexWhere((order) => order.id == orderId);
      if (index != -1) {
        _orders[index] = _orders[index].copyWith(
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

  Future<void> acceptOrder(String orderId) async {
    await updateOrderStatus(orderId, models.OrderStatus.confirmed);
  }

  Future<void> startPreparing(String orderId) async {
    await updateOrderStatus(orderId, models.OrderStatus.preparing);
  }

  Future<void> markReady(String orderId) async {
    await updateOrderStatus(orderId, models.OrderStatus.ready);
  }

  Future<void> cancelOrder(String orderId) async {
    await updateOrderStatus(orderId, models.OrderStatus.cancelled);
  }

  Future<bool> deleteOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.deleteOrder(orderId, 'restaurant');

      // Remove from local list
      _orders.removeWhere((order) => order.id == orderId);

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

  Future<bool> deleteMultipleOrders(List<String> orderIds) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      for (String orderId in orderIds) {
        await _firestoreService.deleteOrder(orderId, 'restaurant');
      }

      // Remove from local list
      _orders.removeWhere((order) => orderIds.contains(order.id));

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
      _hiddenOrderIds.addAll(_orders.map((order) => order.id));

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
  List<models.Order> get visibleOrders {
    return _orders
        .where((order) => !_hiddenOrderIds.contains(order.id))
        .toList();
  }

  List<models.Order> get pendingOrders =>
      _orders
          .where((order) => order.status == models.OrderStatus.pending)
          .toList();
  List<models.Order> get confirmedOrders =>
      _orders
          .where((order) => order.status == models.OrderStatus.confirmed)
          .toList();
  List<models.Order> get preparingOrders =>
      _orders
          .where((order) => order.status == models.OrderStatus.preparing)
          .toList();
  List<models.Order> get readyOrders =>
      _orders
          .where((order) => order.status == models.OrderStatus.ready)
          .toList();

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
