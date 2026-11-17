import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// A notification's text, plus its link button when it has one
/// (actionUrl + actionLabel, e.g. "download the Android app").
Widget notificationBody(Map<String, dynamic> data) {
  final text = Text(
    data['message'] as String? ?? data['body'] as String? ?? '',
  );
  final url = data['actionUrl'];
  final label = data['actionLabel'];
  if (url is! String || !url.startsWith('https://') || label is! String) {
    return text;
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      text,
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed:
            () => launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            ),
        icon: const Icon(Icons.download),
        label: Text(label),
      ),
    ],
  );
}

class SystemNotificationsCard extends StatelessWidget {
  final String userId;
  const SystemNotificationsCard({super.key, required this.userId});

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    // No limit here: the badge must reflect all unread notifications.
    stream:
        FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: userId)
            .snapshots(),
    builder: (context, snapshot) {
      final documents = [...?snapshot.data?.docs];
      documents.sort((a, b) {
        final aDate = a.data()['createdAt'];
        final bDate = b.data()['createdAt'];
        final aMillis = aDate is Timestamp ? aDate.millisecondsSinceEpoch : 0;
        final bMillis = bDate is Timestamp ? bDate.millisecondsSinceEpoch : 0;
        return bMillis.compareTo(aMillis);
      });
      final unread =
          documents.where((doc) {
            final data = doc.data();
            return data['read'] != true && data['isRead'] != true;
          }).length;
      return Card(
        child: ExpansionTile(
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined),
              if (unread > 0)
                Positioned(
                  right: -9,
                  top: -8,
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Colors.red,
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(color: Colors.white, fontSize: 8),
                    ),
                  ),
                ),
            ],
          ),
          title: Text(
            unread > 0 ? 'Notifications · $unread unread' : 'Notifications',
          ),
          children: [
            if (snapshot.hasError)
              const ListTile(title: Text('Could not load notifications.'))
            else if (!snapshot.hasData)
              const LinearProgressIndicator()
            else if (documents.isEmpty)
              const ListTile(title: Text('No notifications yet'))
            else
              ...documents.take(50).map((doc) {
                final data = doc.data();
                final isRead = data['read'] == true || data['isRead'] == true;
                return ListTile(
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
                );
              }),
          ],
        ),
      );
    },
  );
}
