import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';

/// Keeps system-message delivery active while an account is using the app.
class SystemNotificationListener extends StatefulWidget {
  final String userId;

  /// Opens the page for a notification the user tapped on their phone.
  final void Function(NotificationTap tap)? onNotificationTap;

  const SystemNotificationListener({
    super.key,
    required this.userId,
    this.onNotificationTap,
  });

  @override
  State<SystemNotificationListener> createState() =>
      _SystemNotificationListenerState();
}

class _SystemNotificationListenerState
    extends State<SystemNotificationListener> {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  StreamSubscription<RemoteMessage>? _foregroundPushSubscription;
  bool _firstSnapshot = true;

  @override
  void initState() {
    super.initState();
    unawaited(DeviceNotificationService.registerIfAllowed(widget.userId));
    final fragment = Uri.tryParse(Uri.base.fragment);
    final notificationId =
        Uri.base.queryParameters['notificationId'] ??
        fragment?.queryParameters['notificationId'];
    if (notificationId != null) {
      unawaited(DeviceNotificationService.markOpened(notificationId));
    }
    // Web pushes open the app with the notification in the address.
    final orderId =
        Uri.base.queryParameters['orderId'] ??
        fragment?.queryParameters['orderId'];
    if (notificationId != null || orderId != null) {
      NotificationTapRouter.handle({
        'notificationId': notificationId,
        'orderId': orderId,
      });
    }
    NotificationTapRouter.pending.addListener(_openTappedNotification);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openTappedNotification(),
    );
    _listen();
    _foregroundPushSubscription = FirebaseMessaging.onMessage.listen((message) {
      if (message.data['isOrderReminder'] != 'true') return;
      final notification = message.notification;
      unawaited(
        showSystemNotification(
          notification?.title ?? 'Snako order waiting',
          notification?.body ?? 'An order is waiting for your response.',
        ),
      );
    });
  }

  @override
  void didUpdateWidget(covariant SystemNotificationListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      unawaited(DeviceNotificationService.registerIfAllowed(widget.userId));
      _listen();
    }
  }

  void _listen() {
    _subscription?.cancel();
    _foregroundPushSubscription?.cancel();
    _firstSnapshot = true;
    _subscription = FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: widget.userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((snapshot) {
          final unread =
              snapshot.docs.where((doc) {
                final data = doc.data();
                return data['read'] != true && data['isRead'] != true;
              }).length;
          unawaited(DeviceNotificationService.updateWebBadge(unread));
          if (_firstSnapshot) {
            _firstSnapshot = false;
            return;
          }
          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final data = change.doc.data();
            if (data == null) continue;
            final orderId = data['orderId'] as String?;
            unawaited(
              showSystemNotification(
                data['title'] as String? ?? 'Snako',
                data['message'] as String? ?? data['body'] as String? ?? '',
                notificationId: change.doc.id,
                // Same tag as the push worker uses, so one alert never shows
                // twice.
                tag:
                    data['type'] == 'new_order' && orderId != null
                        ? 'snako-order-$orderId'
                        : 'snako-${change.doc.id}',
              ),
            );
          }
        });
  }

  void _openTappedNotification() {
    final onTap = widget.onNotificationTap;
    if (onTap == null || !mounted) return;
    final tap = NotificationTapRouter.take();
    if (tap == null) return;
    NotificationTapRouter.highlight(tap);
    onTap(tap);
  }

  @override
  void dispose() {
    NotificationTapRouter.pending.removeListener(_openTappedNotification);
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
