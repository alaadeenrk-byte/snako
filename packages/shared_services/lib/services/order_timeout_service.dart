import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;
import 'package:shared_models/models/order.dart' as OrderModel;
import 'package:shared_models/models/user.dart' as UserModel;

/// Order timeout service for handling automatic order cancellations and timeouts
class OrderTimeoutService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  // Notification service temporarily disabled

  /// Check for timed out orders and handle them
  static Future<void> checkAndHandleTimeouts() async {
    try {
      final now = DateTime.now();
      
      // Check for orders that have been pending for too long (15 minutes)
      await _handlePendingTimeouts(now);
      
      // Check for orders that have been confirmed but not picked up (30 minutes)
      await _handleConfirmedTimeouts(now);
      
      // Check for orders that have been picked up but not delivered (2 hours)
      await _handlePickedUpTimeouts(now);
      
      // Check for orders that are ready but not picked up (1 hour)
      await _handleReadyTimeouts(now);
    } catch (e) {
      print('Error checking timeouts: $e');
    }
  }

  /// Handle pending order timeouts
  static Future<void> _handlePendingTimeouts(DateTime now) async {
    try {
      final timeoutThreshold = now.subtract(const Duration(minutes: 15));
      
      final snapshot = await _firestore
          .collection('orders')
          .where('status', isEqualTo: 'pending')
          .where('createdAt', isLessThan: Timestamp.fromDate(timeoutThreshold))
          .get();

      for (final doc in snapshot.docs) {
        final order = OrderModel.Order.fromFirestore(doc);
        await _cancelTimedOutOrder(order, 'Order timed out - restaurant did not respond');
      }
    } catch (e) {
      print('Error handling pending timeouts: $e');
    }
  }

  /// Handle confirmed order timeouts
  static Future<void> _handleConfirmedTimeouts(DateTime now) async {
    try {
      final timeoutThreshold = now.subtract(const Duration(minutes: 30));
      
      final snapshot = await _firestore
          .collection('orders')
          .where('status', isEqualTo: 'confirmed')
          .where('updatedAt', isLessThan: Timestamp.fromDate(timeoutThreshold))
          .get();

      for (final doc in snapshot.docs) {
        final order = OrderModel.Order.fromFirestore(doc);
        
        // If no driver assigned, try to auto-assign or cancel
        if (order.driverId == null) {
          await _handleUnassignedOrder(order);
        } else {
          // If driver assigned but not picked up, check driver status
          await _handleAssignedButNotPickedUp(order);
        }
      }
    } catch (e) {
      print('Error handling confirmed timeouts: $e');
    }
  }

  /// Handle picked up order timeouts
  static Future<void> _handlePickedUpTimeouts(DateTime now) async {
    try {
      final timeoutThreshold = now.subtract(const Duration(hours: 2));
      
      final snapshot = await _firestore
          .collection('orders')
          .where('status', isEqualTo: 'pickedup')
          .where('updatedAt', isLessThan: Timestamp.fromDate(timeoutThreshold))
          .get();

      for (final doc in snapshot.docs) {
        final order = OrderModel.Order.fromFirestore(doc);
        await _handleLongDeliveryTime(order);
      }
    } catch (e) {
      print('Error handling picked up timeouts: $e');
    }
  }

  /// Handle ready order timeouts
  static Future<void> _handleReadyTimeouts(DateTime now) async {
    try {
      final timeoutThreshold = now.subtract(const Duration(hours: 1));
      
      final snapshot = await _firestore
          .collection('orders')
          .where('status', isEqualTo: 'ready')
          .where('updatedAt', isLessThan: Timestamp.fromDate(timeoutThreshold))
          .get();

      for (final doc in snapshot.docs) {
        final order = OrderModel.Order.fromFirestore(doc);
        await _handleReadyButNotPickedUp(order);
      }
    } catch (e) {
      print('Error handling ready timeouts: $e');
    }
  }

  /// Handle unassigned orders
  static Future<void> _handleUnassignedOrder(OrderModel.Order order) async {
    try {
      // Try to find an available driver
      // final availableDrivers = await FirestoreService().getAvailableDrivers();
      
      // Driver assignment temporarily disabled
      print('Driver assignment would be attempted');
    } catch (e) {
      print('Error handling unassigned order: $e');
      // Cancel order if auto-assignment fails
      await _cancelTimedOutOrder(order, 'Auto-assignment failed');
    }
  }

  /// Handle assigned but not picked up orders
  static Future<void> _handleAssignedButNotPickedUp(OrderModel.Order order) async {
    try {
      if (order.driverId == null) return;
      
      // Check driver status
      final driverDoc = await _firestore.collection('drivers').doc(order.driverId!).get();
      if (!driverDoc.exists) {
        await _cancelTimedOutOrder(order, 'Assigned driver not found');
        return;
      }
      
      // Driver validation temporarily disabled
      print('Driver validation would be performed');
    } catch (e) {
      print('Error handling assigned but not picked up: $e');
    }
  }

  /// Handle long delivery times
  static Future<void> _handleLongDeliveryTime(OrderModel.Order order) async {
    try {
      // Send notification to customer about delay
      // Send notification to customer about delay (temporarily disabled)
      print('Order delay notification would be sent to customer');
      
      // Send notification to restaurant (temporarily disabled)
      print('Order delay notification would be sent to restaurant');
      
      // Update order with delay flag
      await _firestore.collection('orders').doc(order.id).update({
        'isDelayed': true,
        'delayReason': 'Long delivery time',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error handling long delivery time: $e');
    }
  }

  /// Handle ready but not picked up orders
  static Future<void> _handleReadyButNotPickedUp(OrderModel.Order order) async {
    try {
      if (order.driverId == null) {
        // No driver assigned, try to assign one
        await _handleUnassignedOrder(order);
        return;
      }
      
      // Send reminder to driver
      await _sendDriverReminder(order);
      
      // Send notification to restaurant
      // Send notification to restaurant (temporarily disabled)
      print('Order ready notification would be sent to restaurant');
    } catch (e) {
      print('Error handling ready but not picked up: $e');
    }
  }

  /// Reassign order to another driver
  static Future<void> _reassignOrder(OrderModel.Order order) async {
    try {
      // Get available drivers (excluding current driver)
      // final availableDrivers = await FirestoreService().getAvailableDrivers();
      // Driver reassignment temporarily disabled
      print('Driver reassignment would be attempted');
    } catch (e) {
      print('Error reassigning order: $e');
    }
  }

  /// Send reminder to driver
  static Future<void> _sendDriverReminder(OrderModel.Order order) async {
    try {
      if (order.driverId == null) return;
      
      // Send reminder to driver (temporarily disabled)
      print('Driver reminder notification would be sent');
    } catch (e) {
      print('Error sending driver reminder: $e');
    }
  }

  /// Cancel timed out order
  static Future<void> _cancelTimedOutOrder(OrderModel.Order order, String reason) async {
    try {
      // Order cancellation temporarily disabled
      print('Order cancellation would be attempted');
      
      // Send notifications to all parties (temporarily disabled)
      // Notifications will be re-enabled once the core app is working
      
      // Log timeout event
      await _logTimeoutEvent(order, reason);
    } catch (e) {
      print('Error cancelling timed out order: $e');
    }
  }

  /// Log timeout event
  static Future<void> _logTimeoutEvent(OrderModel.Order order, String reason) async {
    try {
      await _firestore.collection('timeout_events').add({
        'orderId': order.id,
        'customerId': order.customerId,
        'restaurantId': order.restaurantId,
        'driverId': order.driverId,
        'status': order.status.toString().split('.').last,
        'reason': reason,
        'timestamp': FieldValue.serverTimestamp(),
        'orderCreatedAt': order.createdAt,
        'orderUpdatedAt': order.updatedAt,
      });
    } catch (e) {
      print('Error logging timeout event: $e');
    }
  }

  /// Get timeout statistics
  static Future<Map<String, dynamic>> getTimeoutStatistics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      final snapshot = await _firestore
          .collection('timeout_events')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final totalTimeouts = snapshot.docs.length;
      Map<String, int> reasonCounts = {};
      Map<String, int> statusCounts = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final reason = data['reason'] ?? 'Unknown';
        final status = data['status'] ?? 'Unknown';
        
        reasonCounts[reason] = (reasonCounts[reason] ?? 0) + 1;
        statusCounts[status] = (statusCounts[status] ?? 0) + 1;
      }

      return {
        'totalTimeouts': totalTimeouts,
        'reasonCounts': reasonCounts,
        'statusCounts': statusCounts,
        'period': {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
        },
      };
    } catch (e) {
      print('Error getting timeout statistics: $e');
      return {};
    }
  }

  /// Schedule timeout checks (call this periodically)
  static void scheduleTimeoutChecks() {
    // This would typically be called by a background service
    // For now, we'll just log that it should be called
    print('Timeout checks should be scheduled to run every 5 minutes');
  }
}
