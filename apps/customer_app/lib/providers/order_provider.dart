import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/models/order.dart' as OrderModel;
import 'package:shared_models/models/order_item.dart' as OrderItemModel;
// import 'package:shared_models/models/enums.dart';
import '../services/notification_service.dart';

class OrderProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  static const String _cartKey = 'cart_items';

  List<OrderModel.Order> _orders = [];
  List<OrderModel.Order> _customerOrders = [];
  List<OrderItemModel.OrderItem> _cartItems = [];
  bool _isLoading = false;
  String? _error;
  bool _cartLoaded = false;

  List<OrderModel.Order> get orders => _orders;
  List<OrderModel.Order> get customerOrders => _customerOrders;
  List<OrderItemModel.OrderItem> get cartItems => _cartItems;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get cartItemCount =>
      _cartItems.fold(0, (sum, item) => sum + item.quantity);
  double get cartTotal =>
      _cartItems.fold(0.0, (sum, item) => sum + item.totalPrice);

  // Orders stay subscribed, so store and driver updates (preparing, picked
  // up, delivered...) reach the customer without a refresh.
  StreamSubscription<List<OrderModel.Order>>? _customerOrdersSubscription;
  String? _subscribedCustomerId;

  Future<void> loadOrders(String customerId) => loadCustomerOrders(customerId);

  Future<void> loadCustomerOrders(String customerId) async {
    if (_subscribedCustomerId == customerId &&
        _customerOrdersSubscription != null) {
      return;
    }
    _setLoading(true);
    _clearError();
    await _customerOrdersSubscription?.cancel();
    _subscribedCustomerId = customerId;

    final firstUpdate = Completer<void>();
    _customerOrdersSubscription = _firestoreService
        .getCustomerOrders(customerId)
        .listen(
          (orders) {
            _orders = orders;
            _customerOrders = orders;
            _isLoading = false;
            notifyListeners();
            if (!firstUpdate.isCompleted) firstUpdate.complete();
          },
          onError: (Object e) {
            _setError(e.toString());
            _setLoading(false);
            if (!firstUpdate.isCompleted) firstUpdate.complete();
          },
        );
    await firstUpdate.future;
  }

  @override
  void dispose() {
    _customerOrdersSubscription?.cancel();
    super.dispose();
  }

  // Load cart from local storage
  Future<void> loadCart() async {
    if (_cartLoaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final cartJson = prefs.getString(_cartKey);

      if (cartJson != null) {
        final List<dynamic> cartList = json.decode(cartJson);
        _cartItems =
            cartList
                .map(
                  (item) => OrderItemModel.OrderItem.fromMap(
                    item as Map<String, dynamic>,
                  ),
                )
                .toList();
        notifyListeners();
      }
      _cartLoaded = true;
    } catch (e) {
      print('Error loading cart: $e');
      _cartLoaded = true;
    }
  }

  // Save cart to local storage
  Future<void> _saveCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cartJson = json.encode(
        _cartItems.map((item) => item.toMap()).toList(),
      );
      await prefs.setString(_cartKey, cartJson);
    } catch (e) {
      print('Error saving cart: $e');
    }
  }

  void addToCart(OrderItemModel.OrderItem item) {
    final existingIndex = _cartItems.indexWhere(
      (cartItem) => cartItem.menuItemId == item.menuItemId,
    );

    if (existingIndex != -1) {
      // Same dish again: add the quantity; a new note replaces the old one.
      _cartItems[existingIndex] = _cartItems[existingIndex].copyWith(
        quantity: _cartItems[existingIndex].quantity + item.quantity,
        customizations: [
          ..._cartItems[existingIndex].customizations,
          ...item.customizations,
        ],
        specialInstructions:
            item.specialInstructions ??
            _cartItems[existingIndex].specialInstructions,
      );
    } else {
      _cartItems.add(item);
    }

    notifyListeners();
    _saveCart();
  }

  void removeFromCart(String menuItemId) {
    _cartItems.removeWhere((item) => item.menuItemId == menuItemId);
    notifyListeners();
    _saveCart();
  }

  void updateCartItemQuantity(String menuItemId, int quantity) {
    final index = _cartItems.indexWhere(
      (item) => item.menuItemId == menuItemId,
    );
    if (index != -1) {
      if (quantity <= 0) {
        _cartItems.removeAt(index);
      } else {
        _cartItems[index] = _cartItems[index].copyWith(quantity: quantity);
      }
      notifyListeners();
      _saveCart();
    }
  }

  void clearCart() {
    _cartItems.clear();
    notifyListeners();
    _saveCart();
  }

  Future<String?> createOrder({
    required String customerId,
    required String restaurantId,
    required String deliveryAddress,
    required firestore.GeoPoint deliveryLocation,
    String? specialInstructions,
    OrderModel.PaymentMethod paymentMethod = OrderModel.PaymentMethod.cash,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? restaurantName,
    String? restaurantPhone,
    String? restaurantAddress,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      print('OrderProvider: Starting order creation');
      print('Cart items count: ${_cartItems.length}');
      print('Customer ID: $customerId');
      print('Restaurant ID: $restaurantId');

      if (_cartItems.isEmpty) {
        throw Exception('Cart is empty');
      }

      final subtotal = _cartItems.fold(
        0.0,
        (sum, item) => sum + item.totalPrice,
      );
      final deliveryFee = AppConstants.defaultDeliveryFee;
      final tax = subtotal * AppConstants.defaultTaxRate;
      final total = subtotal + deliveryFee + tax;

      print(
        'OrderProvider: Order calculations - Subtotal: $subtotal, Delivery: $deliveryFee, Tax: $tax, Total: $total',
      );

      // Get customer information from auth provider
      // Note: In a real implementation, you'd pass the customer info as parameters
      // Use actual customer data passed as parameters
      final finalCustomerName = customerName ?? 'Customer';
      final finalCustomerPhone = customerPhone ?? 'Not provided';
      final finalCustomerEmail = customerEmail ?? 'Not provided';

      final order = OrderModel.Order(
        id: '', // Will be set by Firestore
        customerId: customerId,
        restaurantId: restaurantId,
        items: List.from(_cartItems),
        subtotal: subtotal,
        deliveryFee: deliveryFee,
        tax: tax,
        total: total,
        deliveryAddress: deliveryAddress,
        deliveryLocation: deliveryLocation,
        specialInstructions: specialInstructions,
        paymentMethod: paymentMethod,
        estimatedDeliveryTime: DateTime.now().add(
          const Duration(minutes: AppConstants.defaultEstimatedDeliveryTime),
        ),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        customerName: finalCustomerName,
        customerPhone: finalCustomerPhone,
        customerEmail: finalCustomerEmail,
        restaurantName: restaurantName ?? 'Restaurant',
        restaurantPhone: restaurantPhone ?? 'Not available',
        restaurantAddress: restaurantAddress ?? 'Not available',
      );

      print('OrderProvider: Order object created successfully');
      print('OrderProvider: Calling FirestoreService.createOrder');

      final orderId = await _firestoreService.createOrder(order);
      print('OrderProvider: Order created with ID: $orderId');

      // Send notification about order creation
      await LocalNotificationService.sendOrderUpdateNotification(
        orderId: orderId,
        status: 'created',
        message:
            'Your order has been placed successfully! Order #${orderId.substring(0, 8)}',
      );

      clearCart();
      _setLoading(false);
      return orderId;
    } catch (e) {
      print('OrderProvider: Error creating order: $e');
      print('OrderProvider: Error type: ${e.runtimeType}');
      _setError(e.toString());
      _setLoading(false);
      return null;
    }
  }

  Future<List<String>> createOrdersForMultipleRestaurants({
    required String customerId,
    required String deliveryAddress,
    required firestore.GeoPoint deliveryLocation,
    String? specialInstructions,
    OrderModel.PaymentMethod paymentMethod = OrderModel.PaymentMethod.cash,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    Map<String, StoreOffer> offers = const {},
    String? recipientName,
    String? recipientPhone,
    DeliveryQuote? quote,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      print('OrderProvider: Starting order creation for multiple restaurants');
      print('Cart items count: ${_cartItems.length}');
      print('Customer ID: $customerId');

      if (_cartItems.isEmpty) {
        throw Exception('Cart is empty');
      }

      // Group cart items by restaurant
      final Map<String, List<OrderItemModel.OrderItem>> restaurantItems = {};
      for (final item in _cartItems) {
        if (!restaurantItems.containsKey(item.restaurantId)) {
          restaurantItems[item.restaurantId] = [];
        }
        restaurantItems[item.restaurantId]!.add(item);
      }

      print(
        'OrderProvider: Grouped items by restaurant: ${restaurantItems.keys}',
      );

      final List<String> orderIds = [];

      // Create separate order for each restaurant
      for (final restaurantId in restaurantItems.keys) {
        final orderItems = restaurantItems[restaurantId]!;

        print('OrderProvider: Creating order for restaurant: $restaurantId');
        print('OrderProvider: Order items count: ${orderItems.length}');

        final subtotal = orderItems.fold(
          0.0,
          (sum, item) => sum + item.totalPrice,
        );
        // The store's running offer comes off the food price.
        final offer = offers[restaurantId];
        final discount = offer?.discountFor(subtotal) ?? 0;
        // The delivery fee comes from the server quote (road distance); one
        // cart is one driver, so only the first store's order carries it.
        // The server checks and sets it again when the order is created.
        final lead = quote == null || quote.leadStoreId == restaurantId;
        final deliveryFee = quote == null ? 0.0 : (lead ? quote.fee : 0.0);
        final tax = (subtotal - discount) * AppConstants.defaultTaxRate;
        final total = subtotal - discount + deliveryFee + tax;

        print(
          'OrderProvider: Order calculations for restaurant $restaurantId - Subtotal: $subtotal, Delivery: $deliveryFee, Tax: $tax, Total: $total',
        );

        // Get restaurant details for this order
        final restaurant = await _firestoreService.getRestaurant(restaurantId);

        final order = OrderModel.Order(
          id: '', // Will be set by Firestore
          customerId: customerId,
          restaurantId: restaurantId,
          items: orderItems,
          subtotal: subtotal,
          deliveryFee: deliveryFee,
          tax: tax,
          total: total,
          deliveryAddress: deliveryAddress,
          deliveryLocation: deliveryLocation,
          specialInstructions: specialInstructions,
          paymentMethod: paymentMethod,
          estimatedDeliveryTime: DateTime.now().add(
            Duration(
              minutes:
                  quote?.etaMin ?? AppConstants.defaultEstimatedDeliveryTime,
            ),
          ),
          deliveryQuoteId: quote?.quoteId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          customerName: customerName ?? 'Customer',
          customerPhone: customerPhone ?? 'Not provided',
          customerEmail: customerEmail ?? 'Not provided',
          restaurantName: restaurant?.name ?? 'Restaurant',
          restaurantPhone: restaurant?.phone ?? 'Not available',
          restaurantAddress: restaurant?.address ?? 'Not available',
          discount: discount,
          offerTitle: discount > 0 ? offer?.title : null,
          recipientName: recipientName,
          recipientPhone: recipientPhone,
        );

        print(
          'OrderProvider: Calling FirestoreService.createOrder for restaurant: $restaurantId',
        );

        final orderId = await _firestoreService.createOrder(order);
        orderIds.add(orderId);
        print(
          'OrderProvider: Order created with ID: $orderId for restaurant: $restaurantId',
        );

        // Send notification about order creation
        await LocalNotificationService.sendOrderUpdateNotification(
          orderId: orderId,
          status: 'created',
          message:
              'Your order has been placed successfully! Order #${orderId.substring(0, 8)}',
        );
      }

      clearCart();
      _setLoading(false);
      return orderIds;
    } catch (e) {
      print('OrderProvider: Error creating orders: $e');
      print('OrderProvider: Error type: ${e.runtimeType}');
      _setError(e.toString());
      _setLoading(false);
      return [];
    }
  }

  Future<void> cancelOrder(String orderId) async {
    _setLoading(true);
    _clearError();

    try {
      final order = await _firestoreService.getOrder(orderId);
      if (order != null) {
        final updatedOrder = order.copyWith(
          status: OrderModel.OrderStatus.cancelled,
          updatedAt: DateTime.now(),
        );
        await _firestoreService.updateOrder(updatedOrder);
      }
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  Future<OrderModel.Order?> getOrderById(String orderId) async {
    try {
      return await _firestoreService.getOrder(orderId);
    } catch (e) {
      _setError(e.toString());
      return null;
    }
  }

  /// Soft delete an order - marks it as deleted but preserves analytics data
  Future<void> deleteOrder(String orderId) async {
    _setLoading(true);
    _clearError();

    try {
      await _firestoreService.deleteOrder(orderId, 'customer');

      // Remove from local lists to hide from UI
      _customerOrders.removeWhere((order) => order.id == orderId);
      _orders.removeWhere((order) => order.id == orderId);

      notifyListeners();
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  /// Delete all orders for the customer
  Future<void> deleteAllOrders(String customerId) async {
    _setLoading(true);
    _clearError();

    try {
      // Get all orders that are not already deleted
      final ordersToDelete =
          _customerOrders.where((order) {
            return !(order.specialInstructions?.contains(
                  '[DELETED BY CUSTOMER]',
                ) ??
                false);
          }).toList();

      // Delete each order
      for (final order in ordersToDelete) {
        await _firestoreService.deleteOrder(order.id, 'customer');
      }

      // Clear local lists
      _customerOrders.clear();
      _orders.clear();

      notifyListeners();
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      rethrow;
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}
