import 'package:cloud_firestore/cloud_firestore.dart';

/// Simple notification service for basic functionality
class SimpleNotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Send simple notification
  static Future<void> sendNotification({
    required String userId,
    required String title,
    required String body,
    String? orderId,
    String? type,
  }) async {
    try {
      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': title,
        'message': body,
        'body': body,
        'orderId': orderId,
        'type': type ?? 'general',
        'read': false,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error sending notification: $e');
    }
  }

  /// Send order status notification
  static Future<void> sendOrderNotification({
    required String userId,
    required String orderId,
    required String status,
    String? message,
  }) async {
    await sendNotification(
      userId: userId,
      title: 'Order Update',
      body: message ?? 'Your order status is now $status',
      orderId: orderId,
      type: 'order_update',
    );
  }

  /// Send driver assignment notification
  static Future<void> sendDriverAssignmentNotification({
    required String customerId,
    required String orderId,
    String? driverName,
  }) async {
    await sendNotification(
      userId: customerId,
      title: 'Driver Assigned',
      body: 'Your order has been assigned to ${driverName ?? 'a driver'}',
      orderId: orderId,
      type: 'driver_assignment',
    );
  }

  /// Send cancellation notification
  static Future<void> sendCancellationNotification({
    required String userId,
    required String orderId,
    required String reason,
  }) async {
    await sendNotification(
      userId: userId,
      title: 'Order Cancelled',
      body: 'Your order has been cancelled. Reason: $reason',
      orderId: orderId,
      type: 'order_cancellation',
    );
  }
}








