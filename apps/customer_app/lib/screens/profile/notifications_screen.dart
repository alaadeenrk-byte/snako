import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import '../../providers/notification_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<NotificationProvider>().loadNotificationPreferences(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        centerTitle: true,
      ),
      body: Consumer<NotificationProvider>(
        builder: (context, notificationProvider, child) {
          if (notificationProvider.isLoading) {
            return const LoadingWidget(message: 'Loading notification preferences...');
          }

          if (notificationProvider.error != null) {
            return CustomErrorWidget(
              message: notificationProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  notificationProvider.loadNotificationPreferences(authProvider.user!.id);
                }
              },
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Notification Types
                _buildSectionTitle('Notification Types'),
                _buildSwitchTile(
                  'Push Notifications',
                  'Receive push notifications on your device',
                  notificationProvider.pushNotifications,
                  (value) => _updatePreference('pushNotifications', value),
                ),
                _buildSwitchTile(
                  'Email Notifications',
                  'Receive notifications via email',
                  notificationProvider.emailNotifications,
                  (value) => _updatePreference('emailNotifications', value),
                ),
                _buildSwitchTile(
                  'SMS Notifications',
                  'Receive notifications via SMS',
                  notificationProvider.smsNotifications,
                  (value) => _updatePreference('smsNotifications', value),
                ),
                
                const SizedBox(height: 24),
                
                // Notification Categories
                _buildSectionTitle('What to Notify Me About'),
                _buildSwitchTile(
                  'Order Updates',
                  'Updates about your orders',
                  notificationProvider.orderUpdates,
                  (value) => _updatePreference('orderUpdates', value),
                ),
                _buildSwitchTile(
                  'Promotions & Offers',
                  'Special deals and promotions',
                  notificationProvider.promotions,
                  (value) => _updatePreference('promotions', value),
                ),
                _buildSwitchTile(
                  'Restaurant Updates',
                  'New restaurants and menu updates',
                  notificationProvider.restaurantUpdates,
                  (value) => _updatePreference('restaurantUpdates', value),
                ),
                _buildSwitchTile(
                  'Delivery Updates',
                  'Real-time delivery tracking',
                  notificationProvider.deliveryUpdates,
                  (value) => _updatePreference('deliveryUpdates', value),
                ),
                
                const SizedBox(height: 32),
                
                // Save Button
                CustomButton(
                  text: 'Save Preferences',
                  onPressed: notificationProvider.isLoading ? null : _savePreferences,
                  isLoading: notificationProvider.isLoading,
                  isFullWidth: true,
                ),
                
                const SizedBox(height: 16),
                
                // Test Notifications
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _testNotification();
                        },
                        icon: const Icon(Icons.notifications),
                        label: const Text('Test Notification'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _testPromotionNotification();
                        },
                        icon: const Icon(Icons.local_offer),
                        label: const Text('Test Promotion'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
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
        title: Text(title),
        subtitle: Text(subtitle),
        value: value,
        onChanged: onChanged,
        secondary: Icon(
          _getNotificationIcon(title),
          color: value ? Colors.blue : Colors.grey,
        ),
      ),
    );
  }

  IconData _getNotificationIcon(String title) {
    switch (title) {
      case 'Push Notifications':
        return Icons.phone_android;
      case 'Email Notifications':
        return Icons.email;
      case 'SMS Notifications':
        return Icons.sms;
      case 'Order Updates':
        return Icons.receipt_long;
      case 'Promotions & Offers':
        return Icons.local_offer;
      case 'Restaurant Updates':
        return Icons.restaurant;
      case 'Delivery Updates':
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
        case 'pushNotifications':
          notificationProvider.updateNotificationPreferences(pushNotifications: value);
          break;
        case 'emailNotifications':
          notificationProvider.updateNotificationPreferences(emailNotifications: value);
          break;
        case 'smsNotifications':
          notificationProvider.updateNotificationPreferences(smsNotifications: value);
          break;
        case 'orderUpdates':
          notificationProvider.updateNotificationPreferences(orderUpdates: value);
          break;
        case 'promotions':
          notificationProvider.updateNotificationPreferences(promotions: value);
          break;
        case 'restaurantUpdates':
          notificationProvider.updateNotificationPreferences(restaurantUpdates: value);
          break;
        case 'deliveryUpdates':
          notificationProvider.updateNotificationPreferences(deliveryUpdates: value);
          break;
      }
    }
  }

  void _savePreferences() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notification preferences saved!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _testNotification() async {
    try {
      final notificationProvider = context.read<NotificationProvider>();
      await notificationProvider.sendTestNotification();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test notification sent! Check your device notifications.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send notification: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _testPromotionNotification() async {
    try {
      final notificationProvider = context.read<NotificationProvider>();
      await notificationProvider.sendPromotionNotification(
        title: 'Special Offer! 🎉',
        message: 'Get 20% off your next order! Use code SAVE20 at checkout.',
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Promotion notification sent! Check your device notifications.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send promotion notification: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
