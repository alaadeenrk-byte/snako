import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<Order> _availableOrders = [];
  List<Order> _myOrders = [];
  bool _isLoading = false;
  String? _error;

  List<Order> get availableOrders => _availableOrders;
  List<Order> get myOrders => _myOrders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void loadAvailableOrders() {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      _firestoreService.getAvailableOrders().listen(
        (orders) {
          _availableOrders = orders;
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

  void loadMyOrders(String driverId) {
    try {
      print('Loading driver orders for driverId: $driverId');
      _isLoading = true;
      _error = null;
      notifyListeners();

      _firestoreService.getDriverOrders(driverId).listen(
        (orders) {
          print('Received ${orders.length} orders for driver $driverId');
          for (final order in orders) {
            print('   - Order ${order.id.substring(0, 8)}: status=${order.status.name}, driverId=${order.driverId}');
          }
          _myOrders = orders;
          _isLoading = false;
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

      // Use the proper method to assign driver to order
      await _firestoreService.assignDriverToOrder(orderId, driverId);
      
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

  Future<void> rejectOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Remove from available orders (driver won't see it again)
      _availableOrders.removeWhere((order) => order.id == orderId);
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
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

      await _firestoreService.updateOrderStatus(orderId, status.toString().split('.').last);
      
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

  Future<void> pickupOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      // Find the order and get driver ID
      final order = _myOrders.firstWhere((order) => order.id == orderId);
      if (order.driverId == null) {
        throw Exception('Order is not assigned to a driver');
      }

      await _firestoreService.driverPickupOrder(orderId, order.driverId!);
      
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

  Future<void> deliverOrder(String orderId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.driverDeliverOrder(orderId, _myOrders.firstWhere((order) => order.id == orderId).driverId!);
      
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

  List<Order> get activeOrders => _myOrders.where((order) =>
    order.status == OrderStatus.confirmed ||
    order.status == OrderStatus.preparing ||
    order.status == OrderStatus.ready ||
    order.status == OrderStatus.pickedup ||
    order.status == OrderStatus.pickedUp
  ).toList();

  List<Order> get completedOrders => _myOrders.where((order) => 
    order.status == OrderStatus.delivered
  ).toList();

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

      _firestoreService.getDriverOrders(driverId).listen(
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
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return completedOrders.length * deliveryFee;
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
}



