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

  Future<void> acceptOrder(String orderId, String driverId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.assignOrderToDriver(orderId, driverId);
      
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
    await updateOrderStatus(orderId, OrderStatus.pickedup);
  }

  Future<void> deliverOrder(String orderId) async {
    await updateOrderStatus(orderId, OrderStatus.delivered);
  }

  List<Order> get activeOrders => _myOrders.where((order) => 
    order.status == OrderStatus.pickedup || 
    order.status == OrderStatus.ready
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
}



