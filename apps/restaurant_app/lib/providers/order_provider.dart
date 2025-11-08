import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<Order> _orders = [];
  bool _isLoading = false;
  String? _error;

  List<Order> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void loadRestaurantOrders(String restaurantId) {
    try {
      print('🔄 Loading restaurant orders for restaurantId: $restaurantId');
      _isLoading = true;
      _error = null;
      notifyListeners();

      _firestoreService.getRestaurantOrders(restaurantId).listen(
        (orders) {
          print(' ========================================');
          print(' RESTAURANT: Received ${orders.length} orders for restaurant $restaurantId');
          print(' ========================================');
          
          // Count unassigned orders
          int unassignedCount = 0;
          for (final order in orders) {
            final isUnassigned = order.driverId == null;
            final needsDriver = isUnassigned && (order.status == OrderStatus.confirmed || 
                                                 order.status == OrderStatus.preparing || 
                                                 order.status == OrderStatus.ready);
            
            print('   - Order ${order.id.substring(0, 8)}:');
            print('     status=${order.status.name}, driverId=${order.driverId ?? "NULL"}');
            if (needsDriver) {
              unassignedCount++;
              print('           UNASSIGNED - NEEDS DRIVER!     ');
            }
          }
          
          if (unassignedCount > 0) {
            print('   TOTAL: $unassignedCount unassigned orders need drivers!');
          }
          print(' ========================================');
          
          _orders = orders;
          _isLoading = false;
          notifyListeners();
        },
        onError: (e) {
          print('Error loading restaurant orders: $e');
          _error = e.toString();
          _isLoading = false;
          notifyListeners();
        },
      );
    } catch (e) {
      print('Exception loading restaurant orders: $e');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<Driver>> getAvailableDrivers() async {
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
        // Update the order with the new status from the service
        _orders[index] = _orders[index].copyWith(
          driverId: driverId,
          status: OrderStatus.confirmed, // The service will set the appropriate status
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

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateOrderStatus(orderId, status.toString().split('.').last);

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
    await updateOrderStatus(orderId, OrderStatus.confirmed);
  }

  Future<void> startPreparing(String orderId) async {
    await updateOrderStatus(orderId, OrderStatus.preparing);
  }

  Future<void> markReady(String orderId) async {
    await updateOrderStatus(orderId, OrderStatus.ready);
  }

  Future<void> cancelOrder(String orderId) async {
    await updateOrderStatus(orderId, OrderStatus.cancelled);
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
  List<Order> get visibleOrders {
    return _orders.where((order) => !_hiddenOrderIds.contains(order.id)).toList();
  }

  List<Order> get pendingOrders => _orders.where((order) => order.status == OrderStatus.pending).toList();
  List<Order> get confirmedOrders => _orders.where((order) => order.status == OrderStatus.confirmed).toList();
  List<Order> get preparingOrders => _orders.where((order) => order.status == OrderStatus.preparing).toList();
  List<Order> get readyOrders => _orders.where((order) => order.status == OrderStatus.ready).toList();

  void clearError() {
    _error = null;
    notifyListeners();
  }

}



