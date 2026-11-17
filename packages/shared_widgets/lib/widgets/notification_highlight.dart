import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

import 'system_notifications_card.dart';

/// Draws a coloured frame around [child] while [highlighted] holds [id]:
/// the item the user opened from a phone notification.
class TapHighlight extends StatelessWidget {
  final String id;
  final ValueListenable<String?> highlighted;
  final Widget child;

  const TapHighlight({
    super.key,
    required this.id,
    required this.highlighted,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: highlighted,
    child: child,
    builder: (context, value, child) {
      final active = value == id;
      final color = Theme.of(context).colorScheme.primary;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        margin: active ? const EdgeInsets.only(bottom: 8) : EdgeInsets.zero,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? color : Colors.transparent,
            width: 3,
          ),
          color: active ? color.withValues(alpha: 0.08) : null,
        ),
        child: child,
      );
    },
  );
}

/// All of a user's notifications on one page, with the one they tapped on
/// their phone shown first and highlighted. Used by the driver and partner
/// apps, which have no notifications page of their own.
class NotificationsInboxScreen extends StatelessWidget {
  final String userId;

  const NotificationsInboxScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Notifications')),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream:
            FirebaseFirestore.instance
                .collection('notifications')
                .where('userId', isEqualTo: userId)
                .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                AppStrings.translate(context, 'Could not load notifications.'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ValueListenableBuilder<String?>(
            valueListenable: NotificationTapRouter.highlightedNotificationId,
            builder: (context, highlightedId, _) {
              final documents = [...snapshot.data!.docs]..sort((a, b) {
                final aDate = a.data()['createdAt'];
                final bDate = b.data()['createdAt'];
                final aMillis =
                    aDate is Timestamp ? aDate.millisecondsSinceEpoch : 0;
                final bMillis =
                    bDate is Timestamp ? bDate.millisecondsSinceEpoch : 0;
                return bMillis.compareTo(aMillis);
              });
              final shown = NotificationTapRouter.highlightedFirst(
                documents,
                highlightedId,
                (doc) => doc.id,
              );
              if (shown.isEmpty) {
                return Center(
                  child: Text(
                    AppStrings.translate(context, 'No notifications yet'),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: shown.length > 100 ? 100 : shown.length,
                itemBuilder: (context, index) {
                  final doc = shown[index];
                  final data = doc.data();
                  final isRead = data['read'] == true || data['isRead'] == true;
                  return TapHighlight(
                    id: doc.id,
                    highlighted: NotificationTapRouter.highlightedNotificationId,
                    child: Card(
                      child: ListTile(
                        leading: Icon(
                          isRead
                              ? Icons.mark_email_read_outlined
                              : Icons.mark_email_unread_outlined,
                          color: isRead ? Colors.grey : Colors.orange,
                        ),
                        title: Text(data['title'] as String? ?? 'Snako'),
                        subtitle: notificationBody(data),
                        onTap:
                            isRead
                                ? null
                                : () => doc.reference.update({
                                  'read': true,
                                  'isRead': true,
                                  'readAt': FieldValue.serverTimestamp(),
                                }),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
