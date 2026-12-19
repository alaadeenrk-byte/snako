import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/notification_provider.dart';
import '../../services/notification_service.dart';
import '../../providers/auth_provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    final fragment = Uri.tryParse(Uri.base.fragment);
    final notificationId =
        Uri.base.queryParameters['notificationId'] ??
        fragment?.queryParameters['notificationId'];
    if (notificationId != null) {
      DeviceNotificationService.markOpened(notificationId);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<NotificationProvider>().loadNotificationPreferences(
          authProvider.user!.id,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Notifications')),
        centerTitle: true,
      ),
      body: Consumer<NotificationProvider>(
        builder: (context, notificationProvider, child) {
          if (notificationProvider.isLoading) {
            return LoadingWidget(
              message: AppStrings.translate(
                context,
                'Loading notification preferences...',
              ),
            );
          }

          if (notificationProvider.error != null) {
            return CustomErrorWidget(
              message: notificationProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  notificationProvider.loadNotificationPreferences(
                    authProvider.user!.id,
                  );
                }
              },
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _systemMessages(),
                const NotificationPermissionTile(),
                const SizedBox(height: 24),
                // Essential Notifications
                _buildSectionTitle('Order Notifications'),
                _buildSwitchTile(
                  'Order Status Updates',
                  'Get notified when your order is confirmed, prepared, or delivered',
                  notificationProvider.orderUpdates,
                  (value) => _updatePreference('orderUpdates', value),
                ),
                _buildSwitchTile(
                  'Delivery Tracking',
                  'Real-time updates about your delivery driver',
                  notificationProvider.deliveryUpdates,
                  (value) => _updatePreference('deliveryUpdates', value),
                ),

                const SizedBox(height: 32),

                // Save Button
                CustomButton(
                  text: AppStrings.translate(context, 'Save Preferences'),
                  onPressed:
                      notificationProvider.isLoading ? null : _savePreferences,
                  isLoading: notificationProvider.isLoading,
                  isFullWidth: true,
                ),

                const SizedBox(height: 16),

                // Notification Info
                Card(
                  color: SnakoColors.harissa.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: SnakoColors.harissa),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            AppStrings.translate(
                              context,
                              'Notifications help you stay updated about your orders and special offers. You can change these settings anytime.',
                            ),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _systemMessages() {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('All notifications'),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream:
              FirebaseFirestore.instance
                  .collection('notifications')
                  .where('userId', isEqualTo: userId)
                  .orderBy('createdAt', descending: true)
                  .limit(30)
                  .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Text('Could not load messages.');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final messages = NotificationTapRouter.highlightedFirst(
              snapshot.data!.docs,
              NotificationTapRouter.highlightedNotificationId.value,
              (doc) => doc.id,
            );
            if (messages.isEmpty)
              return const Card(
                child: ListTile(title: Text('No messages yet')),
              );
            return Column(
              children:
                  messages.map((doc) {
                    final data = doc.data();
                    return TapHighlight(
                      id: doc.id,
                      highlighted:
                          NotificationTapRouter.highlightedNotificationId,
                      child: Card(
                        child: ListTile(
                          leading: const Icon(Icons.campaign_outlined),
                          title: Text(data['title'] as String? ?? 'Snako'),
                          subtitle: notificationBody(data),
                          trailing:
                              data['read'] == true || data['isRead'] == true
                                  ? const Icon(
                                    Icons.mark_email_read_outlined,
                                    color: Colors.green,
                                  )
                                  : const Icon(
                                    Icons.mark_email_unread_outlined,
                                    color: Colors.orange,
                                  ),
                          onTap:
                              data['read'] == true || data['isRead'] == true
                                  ? null
                                  : () => doc.reference.update({
                                    'read': true,
                                    'isRead': true,
                                    'readAt': FieldValue.serverTimestamp(),
                                  }),
                        ),
                      ),
                    );
                  }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildSwitchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: SwitchListTile(
        title: Text(AppStrings.translate(context, title)),
        subtitle: Text(AppStrings.translate(context, subtitle)),
        value: value,
        onChanged: onChanged,
        secondary: Icon(
          _getNotificationIcon(title),
          color: value ? SnakoColors.harissa : Colors.grey,
        ),
      ),
    );
  }

  IconData _getNotificationIcon(String title) {
    switch (title) {
      case 'Order Status Updates':
        return Icons.receipt_long;
      case 'Delivery Tracking':
        return Icons.local_shipping;
      default:
        return Icons.notifications;
    }
  }

  void _updatePreference(String preference, bool value) {
    final notificationProvider = context.read<NotificationProvider>();
    final authProvider = context.read<AuthProvider>();

    if (authProvider.user != null) {
      switch (preference) {
        case 'orderUpdates':
          notificationProvider.updateNotificationPreferences(
            orderUpdates: value,
          );
          break;
        case 'deliveryUpdates':
          notificationProvider.updateNotificationPreferences(
            deliveryUpdates: value,
          );
          break;
      }
    }
  }

  void _savePreferences() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Notification preferences saved!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }
}
