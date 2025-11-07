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
                  text: 'Save Preferences',
                  onPressed: notificationProvider.isLoading ? null : _savePreferences,
                  isLoading: notificationProvider.isLoading,
                  isFullWidth: true,
                ),
                
                const SizedBox(height: 16),
                
                // Notification Info
                Card(
                  color: Colors.blue[50],
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.blue[700]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Notifications help you stay updated about your orders and special offers. You can change these settings anytime.',
                            style: TextStyle(
                              color: Colors.blue[700],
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
          notificationProvider.updateNotificationPreferences(orderUpdates: value);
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

}
