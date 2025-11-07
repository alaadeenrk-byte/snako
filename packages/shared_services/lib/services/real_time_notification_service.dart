import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart';

/// Real-time notification service for order management
class RealTimeNotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = 
      FlutterLocalNotificationsPlugin();
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Initialize notification service
  static Future<void> initialize() async {
    // Request permissions
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Initialize local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(initSettings);

    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle notification taps
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
  }

  /// Send order status notification
  static Future<void> sendOrderStatusNotification({
    required String orderId,
    required String userId,
    required UserType userType,
    required OrderStatus status,
    required String title,
    required String body,
    Map<String, String>? data,
  }) async {
    try {
      // Send local notification
      await _localNotifications.show(
        orderId.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'order_updates',
            'Order Updates',
            channelDescription: 'Notifications for order status updates',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: orderId,
      );

      // Send FCM notification
      // Notification temporarily disabled
      print('Notification would be sent to $userId');

      // Store notification in database
      await _storeNotification(
        userId: userId,
        userType: userType,
        title: title,
        body: body,
        orderId: orderId,
        status: status,
      );
    } catch (e) {
      print('Error sending order status notification: $e');
    }
  }

  /// Send new order notification to restaurant
  static Future<void> sendNewOrderNotification({
    required String orderId,
    required String restaurantId,
    required String customerName,
    required double totalAmount,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: restaurantId,
      userType: UserType.restaurant,
      status: OrderStatus.pending,
      title: 'New Order Received',
      body: 'Order from $customerName - \$${totalAmount.toStringAsFixed(2)}',
      data: {'action': 'view_order'},
    );
  }

  /// Send order confirmation to customer
  static Future<void> sendOrderConfirmationNotification({
    required String orderId,
    required String customerId,
    required String restaurantName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.confirmed,
      title: 'Order Confirmed',
      body: 'Your order from $restaurantName has been confirmed',
      data: {'action': 'track_order'},
    );
  }

  /// Send order preparation notification
  static Future<void> sendOrderPreparationNotification({
    required String orderId,
    required String customerId,
    required String restaurantName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.preparing,
      title: 'Order Being Prepared',
      body: '$restaurantName is preparing your order',
      data: {'action': 'track_order'},
    );
  }

  /// Send order ready notification
  static Future<void> sendOrderReadyNotification({
    required String orderId,
    required String customerId,
    required String restaurantName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.ready,
      title: 'Order Ready',
      body: 'Your order from $restaurantName is ready for pickup',
      data: {'action': 'track_order'},
    );
  }

  /// Send driver assignment notification
  Future<void> sendDriverAssignmentNotification({
    required String orderId,
    required String driverId,
    required String customerName,
    required String restaurantName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: driverId,
      userType: UserType.driver,
      status: OrderStatus.confirmed,
      title: 'New Delivery Assignment',
      body: 'Pickup from $restaurantName for $customerName',
      data: {'action': 'view_order'},
    );
  }

  /// Send pickup notification
  static Future<void> sendPickupNotification({
    required String orderId,
    required String customerId,
    required String driverName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.pickedup,
      title: 'Order Picked Up',
      body: '$driverName has picked up your order and is on the way',
      data: {'action': 'track_delivery'},
    );
  }

  /// Send delivery notification
  static Future<void> sendDeliveryNotification({
    required String orderId,
    required String customerId,
    required String driverName,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.delivered,
      title: 'Order Delivered',
      body: 'Your order has been delivered by $driverName',
      data: {'action': 'rate_order'},
    );
  }

  /// Send order cancellation notification
  Future<void> sendCancellationNotification({
    required String orderId,
    required String userId,
    required UserType userType,
    required String reason,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: userId,
      userType: userType,
      status: OrderStatus.cancelled,
      title: 'Order Cancelled',
      body: 'Your order has been cancelled: $reason',
      data: {'action': 'view_order'},
    );
  }

  /// Send driver location update notification
  static Future<void> sendLocationUpdateNotification({
    required String orderId,
    required String customerId,
    required String driverName,
    required double distance,
    required int estimatedTime,
  }) async {
    await sendOrderStatusNotification(
      orderId: orderId,
      userId: customerId,
      userType: UserType.customer,
      status: OrderStatus.pickedup,
      title: 'Driver Location Update',
      body: '$driverName is $distance km away, ETA: $estimatedTime minutes',
      data: {'action': 'track_delivery'},
    );
  }

  /// Get user notifications
  static Future<List<Map<String, dynamic>>> getUserNotifications(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) => {
        'id': doc.id,
        ...doc.data(),
      }).toList();
    } catch (e) {
      print('Error getting user notifications: $e');
      return [];
    }
  }

  /// Mark notification as read
  static Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }

  /// Clear all notifications for user
  static Future<void> clearAllNotifications(String userId) async {
    try {
      final batch = _firestore.batch();
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();

      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    } catch (e) {
      print('Error clearing notifications: $e');
    }
  }

  /// Private helper methods

  static Future<void> _sendFCMNotification({
    required String userId,
    required UserType userType,
    required String title,
    required String body,
    required Map<String, String> data,
  }) async {
    try {
      // In a real implementation, this would be handled by a backend service
      // For now, we'll just log the notification
      print('FCM Notification to $userType ($userId): $title - $body');
      print('Data: $data');
    } catch (e) {
      print('Error sending FCM notification: $e');
    }
  }

  static Future<void> _storeNotification({
    required String userId,
    required UserType userType,
    required String title,
    required String body,
    required String orderId,
    required OrderStatus status,
  }) async {
    try {
      await _firestore.collection('notifications').add({
        'userId': userId,
        'userType': userType.toString().split('.').last,
        'title': title,
        'body': body,
        'orderId': orderId,
        'status': status.toString().split('.').last,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error storing notification: $e');
    }
  }

  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('Received foreground message: ${message.messageId}');
    
    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'Food Delivery',
      message.notification?.body ?? '',
      NotificationDetails(
        android: AndroidNotificationDetails(
          'foreground_messages',
          'Foreground Messages',
          channelDescription: 'Messages received while app is in foreground',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: message.data.toString(),
    );
  }

  static Future<void> _handleNotificationTap(RemoteMessage message) async {
    print('Notification tapped: ${message.messageId}');
    
    // Handle navigation based on notification data
    final data = message.data;
    final orderId = data['orderId'];
    final type = data['type'];
    
    if (orderId != null) {
      // Navigate to order details
      print('Navigate to order: $orderId');
    }
  }

}

/// Background message handler (must be top-level function)
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling background message: ${message.messageId}');
  
  // Store notification in database
  try {
    final firestore = FirebaseFirestore.instance;
    await firestore.collection('background_notifications').add({
      'messageId': message.messageId,
      'title': message.notification?.title,
      'body': message.notification?.body,
      'data': message.data,
      'receivedAt': FieldValue.serverTimestamp(),
    });
  } catch (e) {
    print('Error storing background notification: $e');
  }

  /// Send driver assignment notification
  Future<void> sendDriverAssignmentNotification({
    required String orderId,
    required String driverId,
    required String customerId,
    required String restaurantId,
  }) async {
    try {
      // Send to driver
      // Notification temporarily disabled
      print('Driver assignment notification would be sent to driver_$driverId');

      // Send to customer
      // Notification temporarily disabled
      print('Customer notification would be sent to customer_$customerId');

      // Send to restaurant
      // Notification temporarily disabled
      print('Restaurant notification would be sent to restaurant_$restaurantId');
    } catch (e) {
      print('Error sending driver assignment notification: $e');
    }
  }

  /// Send cancellation notification
  Future<void> sendCancellationNotification({
    required String orderId,
    required String userId,
    required UserType userType,
    required String reason,
  }) async {
    try {
      // Notification temporarily disabled
      print('Cancellation notification would be sent to $userId');
    } catch (e) {
      print('Error sending cancellation notification: $e');
    }
  }
}
