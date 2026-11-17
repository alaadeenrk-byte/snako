import 'dart:async';

import 'package:flutter/foundation.dart';

/// What a tapped phone notification is about.
class NotificationTap {
  final String? notificationId;
  final String? orderId;
  final String type;

  /// The screen a reminder asks to open (menu, addresses, edit-profile…).
  final String? target;

  /// The store an offer notification is about.
  final String? restaurantId;

  const NotificationTap({
    this.notificationId,
    this.orderId,
    this.type = '',
    this.target,
    this.restaurantId,
  });

  bool get isOrder => orderId != null && orderId!.isNotEmpty;
}

/// Carries a tapped notification from the push handlers to the app screens.
///
/// The push handlers call [handle]; each app's home screen listens to
/// [pending] and opens the right page. Lists watch [highlightedOrderId] and
/// [highlightedNotificationId] to show the tapped item first, highlighted.
class NotificationTapRouter {
  NotificationTapRouter._();

  static final pending = ValueNotifier<NotificationTap?>(null);
  static final highlightedOrderId = ValueNotifier<String?>(null);
  static final highlightedNotificationId = ValueNotifier<String?>(null);
  static Timer? _clearTimer;

  /// [data] is the push data (notificationId, orderId, type).
  static void handle(Map<String, dynamic> data) {
    String? text(Object? value) =>
        value is String && value.isNotEmpty ? value : null;
    final tap = NotificationTap(
      notificationId: text(data['notificationId']),
      orderId: text(data['orderId']),
      type: text(data['type']) ?? '',
      target: text(data['target']),
      restaurantId: text(data['restaurantId']),
    );
    if (tap.notificationId == null && !tap.isOrder) return;
    pending.value = tap;
  }

  /// Takes the waiting tap, if any, so it is handled only once.
  static NotificationTap? take() {
    final tap = pending.value;
    pending.value = null;
    return tap;
  }

  /// Highlights the order or notification for a short while.
  static void highlight(NotificationTap tap) {
    _clearTimer?.cancel();
    highlightedOrderId.value = tap.isOrder ? tap.orderId : null;
    highlightedNotificationId.value = tap.notificationId;
    _clearTimer = Timer(const Duration(seconds: 15), () {
      highlightedOrderId.value = null;
      highlightedNotificationId.value = null;
    });
  }

  /// Puts the highlighted item first so it is seen without scrolling.
  static List<T> highlightedFirst<T>(
    List<T> items,
    String? highlightedId,
    String Function(T) idOf,
  ) {
    if (highlightedId == null) return items;
    final index = items.indexWhere((item) => idOf(item) == highlightedId);
    if (index <= 0) return items;
    return [items[index], ...items.take(index), ...items.skip(index + 1)];
  }
}
