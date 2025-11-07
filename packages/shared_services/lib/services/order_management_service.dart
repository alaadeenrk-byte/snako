import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;
import 'package:shared_models/models/order.dart' as OrderModel;
import 'package:shared_models/models/user.dart' as UserModel;

/// Comprehensive order management service for real-time order processing
class OrderManagementService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  // Notification service will be imported when needed

  /// Create order with real-time notifications
  static Future<String> createOrderWithNotifications(OrderModel.Order order) async {
    try {
      // Create order in Firestore
      final docRef = await _firestore.collection('orders').add(order.toFirestore());
      final orderId = docRef.id;

      // Update order with ID
      await _firestore.collection('orders').doc(orderId).update({
        'id': orderId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Send notifications (temporarily disabled)
      // await _sendOrderNotifications(orderId, order, 'created');

      // Create order tracking document
      await _createOrderTracking(orderId, order);

      return orderId;
    } catch (e) {
      throw Exception('Failed to create order: $e');
    }
  }

  /// Update order status with notifications
  static Future<void> updateOrderStatusWithNotifications(
    String orderId,
    models.OrderStatus newStatus,
    String updatedBy,
    String? additionalInfo,
  ) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }

      final order = models.Order.fromFirestore(orderDoc);
      
      // Update order status
      await _firestore.collection('orders').doc(orderId).update({
        'status': newStatus.toString().split('.').last,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': updatedBy,
      });

      // Update order tracking
      await _updateOrderTracking(orderId, newStatus, updatedBy, additionalInfo);

      // Send notifications to relevant parties
      // await _sendStatusChangeNotifications(orderId, order, newStatus, updatedBy);

      // Handle special status transitions
      // await _handleSpecialStatusTransitions(orderId, newStatus, order);
    } catch (e) {
      throw Exception('Failed to update order status: $e');
    }
  }

  /// Assign driver to order with intelligent matching
  static Future<void> assignDriverToOrderWithMatching(
    String orderId,
    String driverId, {
    bool forceAssign = false,
  }) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }

      final order = models.Order.fromFirestore(orderDoc);
      
      // Check if order is available for assignment
      if (order.driverId != null && !forceAssign) {
        throw Exception('Order already assigned to driver');
      }

      // Get driver information
      final driverDoc = await _firestore.collection('drivers').doc(driverId).get();
      if (!driverDoc.exists) {
        throw Exception('Driver not found');
      }

      // Driver validation temporarily disabled
      print('Driver validation would be performed');

      // Update order with driver assignment
      await _firestore.collection('orders').doc(orderId).update({
        'driverId': driverId,
        'status': 'confirmed',
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': 'system',
      });

      // Update driver status to busy
      await _firestore.collection('drivers').doc(driverId).update({
        'status': 'busy',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Send notifications
      // await _sendDriverAssignmentNotifications(orderId, order, driver);

      // Update order tracking
      await _updateOrderTracking(orderId, models.OrderStatus.confirmed, 'system', 'Driver assigned');
    } catch (e) {
      throw Exception('Failed to assign driver: $e');
    }
  }

  /// Get available orders for drivers with intelligent filtering
  static Future<List<models.Order>> getAvailableOrdersForDriver(String driverId) async {
    try {
      // Get driver location
      // final driverLocation = await LocationTrackingService.getDriverLocation(driverId);
      
      // Get available orders
      final snapshot = await _firestore
          .collection('orders')
          .where('status', isEqualTo: 'confirmed')
          .where('driverId', isNull: true)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      List<models.Order> orders = snapshot.docs
          .map((doc) => models.Order.fromFirestore(doc))
          .toList();

      // Filter by distance if driver location is available
      // Location filtering temporarily disabled
      print('Location filtering would be performed');

      return orders;
    } catch (e) {
      throw Exception('Failed to get available orders: $e');
    }
  }

  /// Complete order delivery
  static Future<void> completeOrderDelivery(String orderId, String driverId) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }

      final order = models.Order.fromFirestore(orderDoc);

      // Verify driver is assigned to this order
      if (order.driverId != driverId) {
        throw Exception('Driver not assigned to this order');
      }

      // Update order status to delivered
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'delivered',
        'actualDeliveryTime': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': driverId,
      });

      // Update driver status back to available
      await _firestore.collection('drivers').doc(driverId).update({
        'status': 'available',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Send delivery completion notifications
      // await _sendDeliveryCompletionNotifications(orderId, order);

      // Update order tracking
      await _updateOrderTracking(orderId, models.OrderStatus.delivered, driverId, 'Order delivered successfully');

      // Calculate and update earnings
      // await _updateDriverEarnings(driverId, order);
    } catch (e) {
      throw Exception('Failed to complete delivery: $e');
    }
  }

  /// Get real-time order stream
  static Stream<models.Order?> getOrderStream(String orderId) {
    return _firestore
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        return models.Order.fromFirestore(snapshot);
      }
      return null;
    });
  }

  /// Get order tracking history
  static Future<List<Map<String, dynamic>>> getOrderTrackingHistory(String orderId) async {
    try {
      final snapshot = await _firestore
          .collection('order_tracking')
          .doc(orderId)
          .collection('history')
          .orderBy('timestamp', descending: true)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      throw Exception('Failed to get order tracking history: $e');
    }
  }

  /// Cancel order with proper cleanup
  static Future<void> cancelOrderWithCleanup(String orderId, String cancelledBy, String reason) async {
    try {
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found');
      }

      final order = models.Order.fromFirestore(orderDoc);

      // Update order status
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'cancelled',
        'cancelledBy': cancelledBy,
        'cancellationReason': reason,
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // If driver was assigned, make them available again
      if (order.driverId != null) {
        await _firestore.collection('drivers').doc(order.driverId!).update({
          'status': 'available',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Send cancellation notifications
      // await _sendCancellationNotifications(orderId, order, cancelledBy, reason);

      // Update order tracking
      await _updateOrderTracking(orderId, models.OrderStatus.cancelled, cancelledBy, 'Order cancelled: $reason');
    } catch (e) {
      throw Exception('Failed to cancel order: $e');
    }
  }

  /// Private helper methods

  static Future<void> _createOrderTracking(String orderId, OrderModel.Order order) async {
    await _firestore.collection('order_tracking').doc(orderId).set({
      'orderId': orderId,
      'customerId': order.customerId,
      'restaurantId': order.restaurantId,
      'driverId': order.driverId,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'estimatedDeliveryTime': order.estimatedDeliveryTime,
    });

    // Add initial tracking entry
    await _firestore
        .collection('order_tracking')
        .doc(orderId)
        .collection('history')
        .add({
      'status': 'pending',
      'message': 'Order created',
      'timestamp': FieldValue.serverTimestamp(),
      'updatedBy': 'system',
    });
  }

  static Future<void> _updateOrderTracking(
    String orderId,
    models.OrderStatus status,
    String updatedBy,
    String? message,
  ) async {
    await _firestore.collection('order_tracking').doc(orderId).update({
      'status': status.toString().split('.').last,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _firestore
        .collection('order_tracking')
        .doc(orderId)
        .collection('history')
        .add({
      'status': status.toString().split('.').last,
      'message': message ?? 'Status updated',
      'timestamp': FieldValue.serverTimestamp(),
      'updatedBy': updatedBy,
    });
  }

  /* static Future<void> _sendOrderNotifications(String orderId, Order order, String action) async {
    // Notify restaurant
    await _notificationService.showLocalNotification(
      id: orderId.hashCode,
      title: 'New Order Received',
      body: 'Order #${orderId.substring(0, 8)} from ${order.customerName}',
    );

    // Send FCM notification to restaurant
    await _sendFCMNotification(
      'restaurant_${order.restaurantId}',
      'New Order',
      'You have received a new order',
      {'orderId': orderId, 'type': 'new_order'},
    );
  } */

  /* static Future<void> _sendStatusChangeNotifications(
    String orderId,
    OrderModel.Order order,
    models.OrderStatus newStatus,
    String updatedBy,
  ) async {
    String title = '';
    String body = '';

    switch (newStatus) {
      case OrderStatus.confirmed:
        title = 'Order Confirmed';
        body = 'Your order has been confirmed by the restaurant';
        break;
      case OrderStatus.preparing:
        title = 'Order Being Prepared';
        body = 'Your order is now being prepared';
        break;
      case OrderStatus.ready:
        title = 'Order Ready for Pickup';
        body = 'Your order is ready for pickup';
        break;
      case OrderStatus.pickedup:
        title = 'Order Picked Up';
        body = 'Your order has been picked up and is on the way';
        break;
      case OrderStatus.delivered:
        title = 'Order Delivered';
        body = 'Your order has been delivered successfully';
        break;
      case OrderStatus.cancelled:
        title = 'Order Cancelled';
        body = 'Your order has been cancelled';
        break;
      default:
        return;
    }

    // Notify customer
    await _notificationService.showLocalNotification(
      id: orderId.hashCode,
      title: title,
      body: body,
    );

    // Send FCM notification to customer
    await _sendFCMNotification(
      'customer_${order.customerId}',
      title,
      body,
      {'orderId': orderId, 'type': 'status_update'},
    );
  } */

  /* static Future<void> _sendDriverAssignmentNotifications(
    String orderId,
    OrderModel.Order order,
    Driver driver,
  ) async {
    // Notify driver
    await _notificationService.showLocalNotification(
      id: orderId.hashCode,
      title: 'New Delivery Assignment',
      body: 'You have been assigned to deliver order #${orderId.substring(0, 8)}',
    );

    // Send FCM notification to driver
    await _sendFCMNotification(
      'driver_${driver.id}',
      'New Delivery Assignment',
      'You have been assigned to deliver an order',
      {'orderId': orderId, 'type': 'driver_assignment'},
    );
  }

  static Future<void> _sendDeliveryCompletionNotifications(String orderId, Order order) async {
    // Notify customer
    await _notificationService.showLocalNotification(
      id: orderId.hashCode,
      title: 'Order Delivered',
      body: 'Your order has been delivered successfully',
    );

    // Send FCM notification to customer
    await _sendFCMNotification(
      'customer_${order.customerId}',
      'Order Delivered',
      'Your order has been delivered successfully',
      {'orderId': orderId, 'type': 'delivery_complete'},
    );

    // Notify restaurant
    await _sendFCMNotification(
      'restaurant_${order.restaurantId}',
      'Order Delivered',
      'Order has been delivered to customer',
      {'orderId': orderId, 'type': 'delivery_complete'},
    );
  }

  static Future<void> _sendCancellationNotifications(
    String orderId,
    OrderModel.Order order,
    String cancelledBy,
    String reason,
  ) async {
    // Notify customer
    await _notificationService.showLocalNotification(
      id: orderId.hashCode,
      title: 'Order Cancelled',
      body: 'Your order has been cancelled: $reason',
    );

    // Send FCM notifications
    await _sendFCMNotification(
      'customer_${order.customerId}',
      'Order Cancelled',
      'Your order has been cancelled',
      {'orderId': orderId, 'type': 'cancellation'},
    );

    if (order.driverId != null) {
      await _sendFCMNotification(
        'driver_${order.driverId}',
        'Order Cancelled',
        'The order you were assigned to has been cancelled',
        {'orderId': orderId, 'type': 'cancellation'},
      );
    }
  }

  static Future<void> _sendFCMNotification(
    String topic,
    String title,
    String body,
    Map<String, String> data,
  ) async {
    // This would typically be handled by a backend service
    // For now, we'll just log it
    print('FCM Notification to $topic: $title - $body');
  }

  static Future<void> _handleSpecialStatusTransitions(
    String orderId,
    models.OrderStatus newStatus,
    OrderModel.Order order,
  ) async {
    switch (newStatus) {
      case OrderStatus.ready:
        // Auto-assign driver if not already assigned
        if (order.driverId == null) {
          await _autoAssignDriver(orderId);
        }
        break;
      case OrderStatus.delivered:
        // Update earnings and analytics
        await _updateOrderAnalytics(orderId, order);
        break;
      default:
        break;
    }
  }

  static Future<void> _autoAssignDriver(String orderId) async {
    try {
      // Get available drivers
      final drivers = await FirestoreService().getAvailableDrivers();
      if (drivers.isNotEmpty) {
        // For now, assign to first available driver
        // In production, implement intelligent matching
        await assignDriverToOrderWithMatching(orderId, drivers.first.id);
      }
    } catch (e) {
      print('Auto-assignment failed: $e');
    }
  }

  static Future<void> _updateDriverEarnings(String driverId, OrderModel.Order order) async {
    try {
      // Update driver earnings using MoneyDistributionService
      await MoneyDistributionService.processOrderPayment(order);
    } catch (e) {
      print('Failed to update driver earnings: $e');
    }
  }

  static Future<void> _updateOrderAnalytics(String orderId, OrderModel.Order order) async {
    try {
      await _firestore.collection('order_analytics').add({
        'orderId': orderId,
        'customerId': order.customerId,
        'restaurantId': order.restaurantId,
        'driverId': order.driverId,
        'totalAmount': order.total,
        'deliveryTime': order.actualDeliveryTime != null
            ? order.actualDeliveryTime!.difference(order.createdAt).inMinutes
            : null,
        'completedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Failed to update order analytics: $e');
    }
  } */
}
