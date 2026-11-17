import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import '../providers/order_provider.dart';
import '../providers/auth_provider.dart';
import '../services/order_tracking_service.dart';

/// Floating action button that appears automatically when customer has an active order with driver
class ActiveOrderTracker extends StatefulWidget {
  const ActiveOrderTracker({super.key});

  @override
  State<ActiveOrderTracker> createState() => _ActiveOrderTrackerState();
}

class _ActiveOrderTrackerState extends State<ActiveOrderTracker> {
  final Map<String, StreamSubscription> _orderSubscriptions = {};

  @override
  void dispose() {
    // Clean up subscriptions
    for (final sub in _orderSubscriptions.values) {
      sub.cancel();
    }
    _orderSubscriptions.clear();
    super.dispose();
  }

  void _monitorOrders(BuildContext context, List<Order> orders) {
    // Monitor all active orders for driver assignment
    for (final order in orders) {
      if (order.status != OrderStatus.delivered &&
          order.status != OrderStatus.cancelled &&
          !_orderSubscriptions.containsKey(order.id)) {
        // Start monitoring this order (only for NEW driver assignments)
        // Don't open tracking automatically - let user click the button
        OrderTrackingService.startMonitoringOrder(order.id, (orderId) {
          // Driver was just assigned - show notification but don't auto-open
          // User can click the "Track Order" button if they want to see tracking
          print('Driver assigned to order $orderId - notification sent');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<OrderProvider, AuthProvider>(
      builder: (context, orderProvider, authProvider, child) {
        if (authProvider.user == null) return const SizedBox.shrink();

        // Find active orders (not delivered, not cancelled)
        final activeOrders =
            orderProvider.customerOrders.where((order) {
              return order.status != OrderStatus.delivered &&
                  order.status != OrderStatus.cancelled;
            }).toList();

        // Monitor orders for driver assignment
        _monitorOrders(context, activeOrders);

        // Only show button if driver is assigned
        final ordersWithDriver =
            activeOrders.where((order) {
              return order.driverId != null;
            }).toList();

        if (ordersWithDriver.isEmpty) return const SizedBox.shrink();

        // Get the most recent active order with driver
        final activeOrder = ordersWithDriver.first;

        return Positioned(
          bottom: 80, // Above bottom navigation bar
          right: 16,
          child: FloatingActionButton.extended(
            onPressed: () {
              Navigator.of(
                context,
              ).pushNamed('/live-tracking', arguments: activeOrder.id);
            },
            backgroundColor: SnakoColors.mintTea,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.navigation),
            label: Text(AppStrings.translate(context, 'Track Order')),
          ),
        );
      },
    );
  }
}

/// Banner widget that shows active order info on home screen
class ActiveOrderBanner extends StatelessWidget {
  const ActiveOrderBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<OrderProvider, AuthProvider>(
      builder: (context, orderProvider, authProvider, child) {
        if (authProvider.user == null) return const SizedBox.shrink();

        // Find active orders with driver assigned
        final activeOrders =
            orderProvider.customerOrders.where((order) {
              return order.driverId != null &&
                  order.status != OrderStatus.delivered &&
                  order.status != OrderStatus.cancelled;
            }).toList();

        if (activeOrders.isEmpty) return const SizedBox.shrink();

        final activeOrder = activeOrders.first;

        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [SnakoColors.mintTea, SnakoColors.mintTea],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: SnakoColors.mintTea.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: InkWell(
            onTap: () {
              Navigator.of(
                context,
              ).pushNamed('/live-tracking', arguments: activeOrder.id);
            },
            borderRadius: BorderRadius.circular(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surface.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.local_shipping,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.translate(
                          context,
                          'Your Order is Being Delivered',
                        ),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getStatusMessage(activeOrder.status),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                        ),
                      ),
                      if (activeOrder.driverId != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.person,
                              size: 14,
                              color: Colors.white.withOpacity(0.9),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppStrings.translate(context, 'Driver assigned'),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white,
                  size: 20,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _getStatusMessage(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Waiting for confirmation';
      case OrderStatus.confirmed:
        return 'Order confirmed - being prepared';
      case OrderStatus.preparing:
        return 'Restaurant is preparing your order';
      case OrderStatus.ready:
        return 'Order ready - driver on the way';
      case OrderStatus.pickedUp:
      case OrderStatus.pickedup:
        return 'Driver is delivering your order';
      default:
        return 'Order in progress';
    }
  }
}
