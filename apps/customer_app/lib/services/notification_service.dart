import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotificationService {
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    // Permission is requested from the notification settings control.
    await _initializeLocalNotifications();
  }

  static Future<void> _requestPermission() async {
    final settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('User granted permission for notifications');
    } else if (settings.authorizationStatus ==
        AuthorizationStatus.provisional) {
      print('User granted provisional permission for notifications');
    } else {
      print('User declined or has not accepted permission for notifications');
    }
  }

  static Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
  }

  static void _onNotificationTapped(NotificationResponse response) {
    print('Notification tapped: ${response.payload}');
    // Handle notification tap - navigate to relevant screen
    if (response.payload != null) {
      final payload = response.payload!;
      if (payload.startsWith('delivery_tracking_')) {
        final orderId = payload.replaceFirst('delivery_tracking_', '');
        // Navigation will be handled by the app's navigation system
        // This is called from the notification tap handler
      }
    }
  }

  static void _configureMessageHandlers() {
    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Received foreground message: ${message.messageId}');
      _showLocalNotification(message);
    });

    // Handle notification taps when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print(
        'Notification tapped while app was in background: ${message.messageId}',
      );
      _handleNotificationTap(message);
    });
  }

  static Future<void> _firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    print('Handling background message: ${message.messageId}');
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    const androidDetails = AndroidNotificationDetails(
      'snako_notifications_v3',
      'snako Notifications',
      channelDescription: 'Notifications for food delivery app',
      importance: Importance.high,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound('snako_notification'),
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'snako_notification.mp3',
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'snako',
      message.notification?.body ?? 'You have a new notification',
      notificationDetails,
      payload: message.data.toString(),
    );
  }

  static void _handleNotificationTap(RemoteMessage message) {
    // Handle navigation based on notification data
    final data = message.data;
    if (data.containsKey('type')) {
      switch (data['type']) {
        case 'order_update':
          // Navigate to order details
          break;
        case 'promotion':
          // Navigate to promotions
          break;
        case 'delivery_update':
          // Navigate to order tracking
          break;
      }
    }
  }

  // Send order confirmation notification
  static Future<void> sendOrderConfirmationNotification({
    required String orderId,
    required String restaurantName,
  }) async {
    await _storeUserNotification(
      title: 'Order confirmed',
      body:
          'Your order from $restaurantName has been confirmed and is being prepared.',
      type: 'order_update',
      orderId: orderId,
    );
  }

  // Get FCM token
  static Future<String?> getToken() async {
    try {
      return await _firebaseMessaging.getToken();
    } catch (e) {
      print('Error getting FCM token: $e');
      return null;
    }
  }

  // Subscribe to topic
  static Future<void> subscribeToTopic(String topic) async {
    try {
      await _firebaseMessaging.subscribeToTopic(topic);
      print('Subscribed to topic: $topic');
    } catch (e) {
      print('Error subscribing to topic $topic: $e');
    }
  }

  // Unsubscribe from topic
  static Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      print('Unsubscribed from topic: $topic');
    } catch (e) {
      print('Error unsubscribing from topic $topic: $e');
    }
  }

  // Send order update notification
  static Future<void> sendOrderUpdateNotification({
    required String orderId,
    required String status,
    required String message,
  }) async {
    String title = 'Order Update';

    // Customize notification based on status
    switch (status.toLowerCase()) {
      case 'confirmed':
        title = 'Order Confirmed! ';
        break;
      case 'preparing':
        title = 'Order Being Prepared 👨‍🍳';
        break;
      case 'ready':
        title = 'Order Ready for Pickup! ';
        break;
      case 'picked_up':
        title = 'Order Picked Up! ';
        break;
      case 'delivered':
        title = 'Order Delivered! ';
        break;
      case 'delivery':
        title = 'Delivery Update 🚚';
        break;
    }

    await _storeUserNotification(
      title: title,
      body: message,
      type: 'order_update',
      orderId: orderId,
    );
  }

  // Send promotion notification
  static Future<void> sendPromotionNotification({
    required String title,
    required String message,
  }) async {
    await _storeUserNotification(
      title: title,
      body: message,
      type: 'promotion',
    );
  }

  // Send delivery tracking notification
  static Future<void> sendDeliveryTrackingNotification({
    required String orderId,
    required String driverName,
    required String estimatedTime,
  }) async {
    await _storeUserNotification(
      title: 'Delivery update',
      body: '$driverName is on the way! Estimated delivery: $estimatedTime',
      type: 'delivery_update',
      orderId: orderId,
    );
  }

  static Future<void> _storeUserNotification({
    required String title,
    required String body,
    required String type,
    String? orderId,
  }) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId,
      'title': title,
      'message': body,
      'body': body,
      'type': type,
      if (orderId != null) 'orderId': orderId,
      'read': false,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
