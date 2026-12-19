import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart' as models;

/// The store's Snako orders, kept live from Firestore.
///
/// One listener per store: screens that call [loadRestaurantOrders] again
/// reuse it, so switching tabs never empties the list or shows a spinner.
/// [isLoading] is only true until the first result arrives; actions such as
/// accepting or assigning use [isBusy] instead, so the list stays on screen.
class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  /// How long to wait for the first result before showing an error with a
  /// Retry button instead of an endless spinner.
  static const _firstLoadTimeout = Duration(seconds: 12);

  List<models.Order> _orders = [];
  bool _isLoading = false;
  bool _isBusy = false;
  bool _hasData = false;
  String? _error;
  String? _restaurantId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  Timer? _slowLoad;
  bool _disposed = false;

  List<models.Order> get orders => _orders;
  bool get isLoading => _isLoading && !_hasData;
  bool get isBusy => _isBusy;
  String? get error => _error;

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _slowLoad?.cancel();
    super.dispose();
  }

  /// Screens call this from initState, which runs while Flutter is building:
  /// notifying then would rebuild other screens mid-build, so it waits for
  /// the frame to end.
  void _notify() {
    if (_disposed) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  /// Starts listening to the store's orders, or keeps the listener that is
  /// already running. [force] restarts it (pull to refresh, Retry).
  void loadRestaurantOrders(String restaurantId, {bool force = false}) {
    final sameStore = _restaurantId == restaurantId;
    if (!force && sameStore && _subscription != null && _error == null) return;

    _subscription?.cancel();
    _subscription = null;
    if (!sameStore) {
      _orders = [];
      _hasData = false;
    }
    _restaurantId = restaurantId;
    _error = null;
    _isLoading = !_hasData;
    _notify();

    _slowLoad?.cancel();
    _slowLoad = Timer(_firstLoadTimeout, () {
      if (_hasData || _restaurantId != restaurantId) return;
      _error =
          'Orders are taking too long to load. Check your internet connection and try again.';
      _isLoading = false;
      _notify();
    });

    // Equality on one field only: needs no composite index, and the list is
    // sorted here.
    _subscription = FirebaseFirestore.instance
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots()
        .listen(
          (snapshot) {
            final orders = <models.Order>[];
            for (final doc in snapshot.docs) {
              try {
                final order = models.Order.fromFirestore(doc);
                if (order.specialInstructions?.contains(
                      '[DELETED BY RESTAURANT]',
                    ) ??
                    false) {
                  continue;
                }
                orders.add(order);
              } catch (e) {
                debugPrint('Could not read order ${doc.id}: $e');
              }
            }
            orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            _orders = orders;
            _hasData = true;
            _isLoading = false;
            _error = null;
            _slowLoad?.cancel();
            _notify();
          },
          onError: (Object e) {
            debugPrint('Orders listener failed: $e');
            _error = e.toString();
            _isLoading = false;
            _slowLoad?.cancel();
            // A Retry starts a new listener.
            _subscription?.cancel();
            _subscription = null;
            _notify();
          },
        );
  }

  /// Restarts the listener (pull to refresh).
  void refreshOrders(String restaurantId) {
    loadRestaurantOrders(restaurantId, force: true);
  }

  Future<T> _busy<T>(Future<T> Function() action) async {
    _isBusy = true;
    _error = null;
    _notify();
    try {
      return await action();
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  Future<List<models.Driver>> getAvailableDrivers() async {
    try {
      return await _firestoreService.getAvailableDrivers();
    } catch (e) {
      debugPrint('Error getting available drivers: $e');
      return [];
    }
  }

  Future<void> assignDriverToOrder(String orderId, String driverId) async {
    await _busy(() async {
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
    });
  }

  Future<void> updateOrderStatus(
    String orderId,
    models.OrderStatus status,
  ) async {
    try {
      await _busy(() async {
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
      });
    } catch (e) {
      _error = e.toString();
      _notify();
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
      await _busy(() async {
        await _firestoreService.deleteOrder(orderId, 'restaurant');
        _orders.removeWhere((order) => order.id == orderId);
      });
      return true;
    } catch (e) {
      _error = e.toString();
      _notify();
      return false;
    }
  }

  Future<bool> deleteMultipleOrders(List<String> orderIds) async {
    try {
      await _busy(() async {
        for (final orderId in orderIds) {
          await _firestoreService.deleteOrder(orderId, 'restaurant');
        }
        _orders.removeWhere((order) => orderIds.contains(order.id));
      });
      return true;
    } catch (e) {
      _error = e.toString();
      _notify();
      return false;
    }
  }

  // Track which orders are hidden from UI (doesn't affect analytics)
  final Set<String> _hiddenOrderIds = {};

  Set<String> get hiddenOrderIds => _hiddenOrderIds;

  /// Hide all orders from UI (does NOT delete - preserves analytics completely)
  /// This only affects the UI display, orders remain in database for analytics
  Future<bool> hideAllOrders() async {
    _hiddenOrderIds.addAll(_orders.map((order) => order.id));
    _notify();
    return true;
  }

  /// Show hidden orders again
  void showAllOrders() {
    _hiddenOrderIds.clear();
    _notify();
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
    _notify();
  }
}
