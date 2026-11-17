import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'notification_service.dart';

/// Service that automatically monitors orders and opens tracking when driver is assigned
class OrderTrackingService {
  static final Map<String, StreamSubscription> _subscriptions = {};
  static final Map<String, String?> _lastDriverIds =
      {}; // Track last known driver ID per order

  /// Start monitoring an order for driver assignment
  static Future<void> startMonitoringOrder(
    String orderId,
    Function(String) onDriverAssigned,
  ) async {
    // Cancel existing subscription if any
    stopMonitoringOrder(orderId);

    // First, get the current order state to initialize lastDriverId
    // This prevents false positives when monitoring already-assigned orders
    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('orders')
              .doc(orderId)
              .get();

      if (snapshot.exists) {
        final order = Order.fromFirestore(snapshot);
        // Initialize with current driver ID if it exists
        // This way we only trigger on NEW assignments, not existing ones
        _lastDriverIds[orderId] = order.driverId;
      } else {
        _lastDriverIds[orderId] = null;
      }
    } catch (error) {
      print('Error initializing order monitoring: $error');
      _lastDriverIds[orderId] = null;
    }

    // Now start listening to changes (after initialization is complete)
    final subscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(orderId)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists) {
            final order = Order.fromFirestore(snapshot);
            final currentDriverId = order.driverId;
            final lastDriverId = _lastDriverIds[orderId];

            // Only trigger if driver was JUST assigned (was null, now has value)
            // Don't trigger if driver was already assigned when monitoring started
            if (currentDriverId != null && lastDriverId == null) {
              _lastDriverIds[orderId] = currentDriverId;

              // Show notification and trigger callback
              LocalNotificationService.sendDeliveryTrackingNotification(
                orderId: orderId,
                driverName: 'Your driver',
                estimatedTime: 'Soon',
              ).then((_) {
                // Call the callback to open tracking
                onDriverAssigned(orderId);
              });
            } else if (currentDriverId != null) {
              // Update last known driver ID (driver already assigned, just updating)
              _lastDriverIds[orderId] = currentDriverId;
            } else {
              // Driver removed (shouldn't happen, but handle it)
              _lastDriverIds[orderId] = null;
            }
          }
        });

    _subscriptions[orderId] = subscription;
  }

  /// Stop monitoring an order
  static void stopMonitoringOrder(String orderId) {
    _subscriptions[orderId]?.cancel();
    _subscriptions.remove(orderId);
    _lastDriverIds.remove(orderId);
  }

  /// Stop monitoring all orders
  static void stopAllMonitoring() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _lastDriverIds.clear();
  }
}
