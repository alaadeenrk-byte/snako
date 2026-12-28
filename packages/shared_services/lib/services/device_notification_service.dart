import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'notification_tap_router.dart';
import 'web_app_badge.dart';
import 'web_system_notifications.dart';
import 'device_profile.dart';
import 'admin_session.dart';
import 'firebase_emulator.dart' show useFirebaseEmulator;

/// Registers this installation with FCM and handles foreground/tap behavior.
class DeviceNotificationService {
  static const channelId = 'snako_notifications_v3';
  // The Web Push application key is public by design and is scoped to Snako's
  // Firebase project. Override it at build time only when rotating the key.
  static const _vapidKey = String.fromEnvironment(
    'FCM_VAPID_KEY',
    defaultValue:
        'BB64Saiq147OE2jbD0YGYHno_1avwofu5ZLTzir4TDc4r7gcny5Ve9nnY0FIVA9ny0TkWtBmiWjiNnSu7wtQEAQ',
  );
  static final _messaging = FirebaseMessaging.instance;
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static StreamSubscription<String>? _tokenRefresh;
  static StreamSubscription<RemoteMessage>? _foregroundMessages;
  static StreamSubscription<RemoteMessage>? _openedMessages;
  static String? _registeredUserId;

  /// 'granted', 'denied', 'default', 'unsupported', or on the web
  /// 'ios-home-screen' / 'ios-update' (see [webPushSupport]).
  static Future<String> permissionState() async {
    if (kIsWeb) {
      final support = webPushSupport();
      if (support != 'ok') return support;
    }
    try {
      final settings = await _messaging.getNotificationSettings();
      switch (settings.authorizationStatus) {
        case AuthorizationStatus.authorized:
        case AuthorizationStatus.provisional:
          return 'granted';
        case AuthorizationStatus.denied:
          return 'denied';
        case AuthorizationStatus.notDetermined:
          return 'default';
      }
    } catch (error) {
      debugPrint('Could not read notification permission: $error');
      return 'unsupported';
    }
  }

  static Future<String> requestPermissionAndRegister(String userId) async {
    if (kIsWeb) {
      final support = webPushSupport();
      if (support != 'ok') return support;
      // Asked first, straight from the tap: Safari only shows the prompt
      // while handling the user's touch.
      final browser = await requestSystemNotificationPermission();
      if (browser == 'denied') return 'denied';
    }
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return settings.authorizationStatus == AuthorizationStatus.denied
            ? 'denied'
            : 'default';
      }
      await _initializeHandlers();
      await _registerToken(userId);
      return 'granted';
    } catch (error) {
      debugPrint('Could not enable device notifications: $error');
      if (kIsWeb && _vapidKey.isEmpty) return 'setup-required';
      return 'error';
    }
  }

  static Future<String> statusForUser(String userId) async {
    final state = await permissionState();
    if (state != 'granted') return state;
    try {
      await _initializeHandlers();
      await _registerToken(userId);
      return 'granted';
    } catch (error) {
      debugPrint('Notification registration is incomplete: $error');
      if (kIsWeb && _vapidKey.isEmpty) return 'setup-required';
      return 'error';
    }
  }

  static Future<void> completePermissionSetup() async {
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('completePermissionSetup').call();
  }

  static bool _guestRegistered = false;

  /// A device used without an account ([app] is customer, driver or
  /// partner): asks once for notifications and lets Snako send it sign-up
  /// reminders. Signing in on the device removes it from that list.
  static Future<void> registerGuestDevice(String app) async {
    if (_guestRegistered || FirebaseAuth.instance.currentUser != null) return;
    _guestRegistered = true;
    try {
      var state = await permissionState();
      if (state == 'default') {
        final settings = await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        state =
            settings.authorizationStatus == AuthorizationStatus.authorized ||
                    settings.authorizationStatus ==
                        AuthorizationStatus.provisional
                ? 'granted'
                : 'denied';
      }
      if (state != 'granted') return;
      await _initializeHandlers();
      final token = await _messaging.getToken(
        vapidKey: kIsWeb && _vapidKey.isNotEmpty ? _vapidKey : null,
      );
      if (token == null || token.isEmpty) return;
      // Signed in meanwhile: the account registration takes over.
      if (FirebaseAuth.instance.currentUser != null) return;
      await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('registerGuestDevice').call({
        'token': token,
        'app': app,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
        'device': DeviceProfile.current(),
      });
    } catch (error) {
      debugPrint('Could not register this device for reminders: $error');
    }
  }

  /// Refreshes a token only after the user has already granted permission.
  static Future<void> registerIfAllowed(String userId) async {
    final state = await permissionState();
    if (state != 'granted') return;
    try {
      await _initializeHandlers();
      await _registerToken(userId);
    } catch (error) {
      debugPrint('Could not register notification token: $error');
    }
  }

  static Future<void> _registerToken(String userId) async {
    // An admin setting up a store must never get the partner's alerts.
    if (AdminSession.active) return;
    if (kIsWeb && _vapidKey.isEmpty) {
      throw StateError('Web Push VAPID key is not configured.');
    }
    final token = await _deviceToken();
    if (token == null || token.isEmpty) {
      if (kIsWeb && _vapidKey.isEmpty)
        throw StateError('Web Push VAPID key is not configured.');
      throw StateError('The push service did not return a device token.');
    }
    await FirebaseFunctions.instanceFor(
      region: 'europe-west1',
    ).httpsCallable('registerPushToken').call({
      'token': token,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
    });
    _registeredUserId = userId;
    await _tokenRefresh?.cancel();
    _tokenRefresh = _messaging.onTokenRefresh.listen((refreshedToken) {
      if (_registeredUserId != userId) return;
      FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('registerPushToken').call({
        'token': refreshedToken,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
      });
    });
  }

  /// The FCM token for this device. On an iPhone, Apple's push token can
  /// arrive a few seconds after the user allows notifications, and FCM
  /// fails until it does, so wait for it instead of failing right away.
  static Future<String?> _deviceToken() async {
    final apple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    Object? lastError;
    for (var attempt = 0; attempt < (apple ? 8 : 2); attempt++) {
      try {
        if (apple && await _messaging.getAPNSToken() == null) {
          throw StateError('Apple has not given this device a push token yet.');
        }
        final token = await _messaging.getToken(
          vapidKey: kIsWeb && _vapidKey.isNotEmpty ? _vapidKey : null,
        );
        if (token != null && token.isNotEmpty) return token;
      } catch (error) {
        lastError = error;
      }
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    // Test builds against the local Firebase emulators only (never set in
    // store builds): simulators cannot get a real push token, so use a
    // stand-in that the local test server accepts.
    if (useFirebaseEmulator) {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'device';
      return 'emulator-test-device-token-$uid-'.padRight(96, 'x');
    }
    if (lastError != null) throw lastError;
    return null;
  }

  static Future<void> unregisterCurrentUser() async {
    final token = await _messaging.getToken(
      vapidKey: kIsWeb && _vapidKey.isNotEmpty ? _vapidKey : null,
    );
    if (token != null &&
        token.isNotEmpty &&
        FirebaseAuth.instance.currentUser != null) {
      await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('unregisterPushToken').call({'token': token});
    }
    _registeredUserId = null;
  }

  static Future<void> _initializeHandlers() async {
    if (_initialized) return;
    const initialization = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _local.initialize(
      initialization,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null) return;
        try {
          final data = Map<String, dynamic>.from(jsonDecode(payload) as Map);
          unawaited(markOpened(data['notificationId'] as String?));
          NotificationTapRouter.handle(data);
        } catch (_) {}
      },
    );
    final android =
        _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        'Snako notifications',
        description: 'Order and account notifications from Snako',
        importance: Importance.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('snako_notification'),
      ),
    );
    _foregroundMessages = FirebaseMessaging.onMessage.listen((message) {
      if (!kIsWeb) unawaited(_showForeground(message));
    });
    _openedMessages = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(markOpened(message.data['notificationId']));
      NotificationTapRouter.handle(message.data);
    });
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      NotificationTapRouter.handle(initialMessage.data);
      await markOpened(initialMessage.data['notificationId']);
    }
    // The app was started by tapping one of its own local alerts.
    if (!kIsWeb) {
      final launch = await _local.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if (launch?.didNotificationLaunchApp == true && payload != null) {
        try {
          NotificationTapRouter.handle(
            Map<String, dynamic>.from(jsonDecode(payload) as Map),
          );
        } catch (_) {}
      }
    }
    _initialized = true;
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    await _local.show(
      message.hashCode,
      notification.title ?? 'Snako',
      notification.body ?? '',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Snako notifications',
          channelDescription: 'Order and account notifications from Snako',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('snako_notification'),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          sound: 'snako_notification.caf',
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  /// Native apps: shows a local alert on the Snako channel, which always
  /// plays the Snako order sound. Re-using the order's id replaces the
  /// previous reminder instead of stacking them.
  static Future<void> showOrderAlert(
    String orderId,
    String title,
    String body,
  ) async {
    if (kIsWeb) return;
    await _initializeHandlers();
    await _local.show(
      orderId.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Snako notifications',
          channelDescription: 'Order and account notifications from Snako',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('snako_notification'),
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          sound: 'snako_notification.caf',
        ),
      ),
      payload: jsonEncode({'orderId': orderId, 'type': 'new_order'}),
    );
  }

  static Future<void> markOpened(Object? notificationId) async {
    if (notificationId is! String || notificationId.isEmpty) return;
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    final ref = FirebaseFirestore.instance
        .collection('notifications')
        .doc(notificationId);
    final snapshot = await ref.get();
    if (snapshot.data()?['userId'] != currentUser.uid) return;
    await ref.update({
      'read': true,
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
    final allNotifications =
        await FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: currentUser.uid)
            .get();
    final unread =
        allNotifications.docs.where((doc) {
          final data = doc.data();
          return data['read'] != true && data['isRead'] != true;
        }).length;
    await setWebAppBadge(unread);
  }

  static Future<void> updateWebBadge(int unreadCount) =>
      setWebAppBadge(unreadCount);
}
