import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import 'package:shared_services/shared_services.dart';
import 'handover_scan_screen.dart';
import 'order_detail_screen.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadMyOrders(authProvider.user!.id);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String? _shownHighlight;

  /// Switches to the tab that holds the order opened from a notification.
  void _showHighlightedTab(OrderProvider orderProvider) {
    final id = NotificationTapRouter.highlightedOrderId.value;
    if (id == null || id == _shownHighlight) return;
    final int tab;
    if (orderProvider.activeOrders.any((order) => order.id == id)) {
      tab = 0;
    } else if (orderProvider.completedOrders.any((order) => order.id == id)) {
      tab = 1;
    } else if (orderProvider.myOrders.any((order) => order.id == id)) {
      tab = 2;
    } else {
      return;
    }
    _shownHighlight = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tabController.animateTo(tab);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'My Orders')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                print(' Refreshing driver orders...');
                context.read<OrderProvider>().loadMyOrders(
                  authProvider.user!.id,
                );
              }
            },
            tooltip: AppStrings.translate(context, 'Refresh Orders'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              text: AppStrings.translate(context, 'Active'),
              icon: const Icon(Icons.local_shipping),
            ),
            Tab(
              text: AppStrings.translate(context, 'Completed'),
              icon: const Icon(Icons.check_circle),
            ),
            Tab(
              text: AppStrings.translate(context, 'All'),
              icon: const Icon(Icons.list),
            ),
          ],
        ),
      ),
      body: Consumer2<AuthProvider, OrderProvider>(
        builder: (context, authProvider, orderProvider, child) {
          if (orderProvider.isLoading) {
            return LoadingWidget(
              message: AppStrings.translate(context, 'Loading your orders...'),
            );
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: orderProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  orderProvider.loadMyOrders(authProvider.user!.id);
                }
              },
            );
          }

          // Debug information
          print('=== DRIVER APP DEBUG ===');
          print('Driver ID: ${authProvider.user?.id}');
          print('Driver User Type: ${authProvider.user?.userType}');
          print('Driver Email: ${authProvider.user?.email}');
          print('Driver Name: ${authProvider.user?.name}');
          print('Is Authenticated: ${authProvider.isAuthenticated}');
          print('Total orders: ${orderProvider.myOrders.length}');
          print('Active orders: ${orderProvider.activeOrders.length}');
          print('Completed orders: ${orderProvider.completedOrders.length}');
          print('Is Loading: ${orderProvider.isLoading}');
          print('Error: ${orderProvider.error}');
          for (final order in orderProvider.myOrders) {
            print(
              'Order ${order.id.substring(0, 8)}: status=${order.status.name}, driverId=${order.driverId}',
            );
          }
          print('=======================');

          _showHighlightedTab(orderProvider);
          return RefreshIndicator(
            onRefresh: () async {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                print('Pull-to-refresh: Loading driver orders...');
                context.read<OrderProvider>().loadMyOrders(
                  authProvider.user!.id,
                );
              }
            },
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildOrdersList(orderProvider.activeOrders),
                _buildOrdersList(orderProvider.completedOrders),
                _buildOrdersList(orderProvider.myOrders),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildOrdersList(List<Order> orders) {
    // The order opened from a phone notification comes first.
    orders = NotificationTapRouter.highlightedFirst(
      orders,
      NotificationTapRouter.highlightedOrderId.value,
      (order) => order.id,
    );
    if (orders.isEmpty) {
      return EmptyStateWidget(
        title: AppStrings.translate(context, 'No orders'),
        message: AppStrings.translate(
          context,
          'Your accepted orders will appear here',
        ),
        icon: Icons.local_shipping,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder:
          (context, index) => TapHighlight(
            id: orders[index].id,
            highlighted: NotificationTapRouter.highlightedOrderId,
            child: Builder(
              builder: (context) {
                final order = orders[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _getStatusColor(order.status),
                      child: Icon(
                        _getStatusIcon(order.status),
                        color: Colors.white,
                      ),
                    ),
                    title: Text(
                      AppStrings.format(
                        context,
                        'Order #{id}',
                        values: {'id': order.id.substring(0, 8)},
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.format(
                            context,
                            '{count} items',
                            values: {'count': '${order.items.length}'},
                          ),
                        ),
                        Text(
                          AppStrings.format(
                            context,
                            'Total: {amount}',
                            values: {
                              'amount': Formatters.formatPrice(
                                order.totalAmount,
                              ),
                            },
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          AppStrings.format(
                            context,
                            'Status: {status}',
                            values: {
                              'status': AppStrings.translate(
                                context,
                                Formatters.formatOrderStatus(order.status.name),
                              ),
                            },
                          ),
                          style: TextStyle(
                            color: _getStatusColor(order.status),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The map from the moment the driver has the order: they head
                        // to the store while it is being prepared.
                        if (order.status == OrderStatus.confirmed ||
                            order.status == OrderStatus.preparing ||
                            order.status == OrderStatus.ready ||
                            order.status == OrderStatus.pickedup ||
                            order.status == OrderStatus.pickedUp)
                          IconButton(
                            icon: const Icon(Icons.navigation),
                            onPressed: () {
                              Navigator.of(
                                context,
                              ).pushNamed('/navigation', arguments: order.id);
                            },
                            tooltip: AppStrings.translate(context, 'Navigate'),
                          ),
                        _buildOrderActions(order),
                        // Delete button - show for all orders except active ones (pending, confirmed, preparing, ready, pickedup)
                        // Also check if order is already deleted
                        if (!_isOrderActive(order) &&
                            !_isOrderAlreadyDeleted(order))
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: SnakoColors.harissa,
                            ),
                            onPressed: () => _showDeleteConfirmation(order),
                            tooltip: AppStrings.translate(
                              context,
                              'Delete Order',
                            ),
                          )
                        else if (_isOrderActive(order))
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.grey,
                            ),
                            onPressed: null,
                            tooltip: AppStrings.translate(
                              context,
                              'Cannot delete active order',
                            ),
                          ),
                      ],
                    ),
                    onTap: () {
                      Navigator.of(
                        context,
                      ).pushNamed('/order-detail', arguments: order.id);
                    },
                  ),
                );
              },
            ),
          ),
    );
  }

  Widget _buildOrderActions(Order order) {
    switch (order.status) {
      case OrderStatus.confirmed:
        return ElevatedButton(
          onPressed: () => _pickupOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: SnakoColors.harissa,
            foregroundColor: Colors.white,
          ),
          child: Text(AppStrings.translate(context, 'Pickup')),
        );
      case OrderStatus.preparing:
        return Text(
          AppStrings.translate(context, 'Preparing...'),
          style: TextStyle(color: Theme.of(context).colorScheme.primary),
        );
      case OrderStatus.ready:
        return ElevatedButton(
          onPressed: () => _pickupOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: SnakoColors.harissa,
            foregroundColor: Colors.white,
          ),
          child: Text(AppStrings.translate(context, 'Pickup')),
        );
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return ElevatedButton(
          onPressed: () => _deliverOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: SnakoColors.mintTea,
            foregroundColor: Colors.white,
          ),
          child: Text(AppStrings.translate(context, 'Deliver')),
        );
      case OrderStatus.delivered:
        return const Icon(Icons.check_circle, color: SnakoColors.mintTea);
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _pickupOrder(String orderId) async {
    final orderProvider = context.read<OrderProvider>();
    final confirmed = await HandoverScanScreen.open(
      context,
      orderId: orderId,
      stage: HandoverStage.pickup,
    );
    if (!confirmed || !mounted) return;
    await orderProvider.pickupOrder(orderId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order picked up successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  Future<void> _deliverOrder(String orderId) async {
    final orderProvider = context.read<OrderProvider>();
    final confirmed = await HandoverScanScreen.open(
      context,
      orderId: orderId,
      stage: HandoverStage.delivery,
    );
    if (!confirmed || !mounted) return;
    await orderProvider.deliverOrder(orderId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order delivered successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _showDeleteConfirmation(Order order) {
    // Don't show dialog if order is active or already deleted
    if (_isOrderActive(order)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(
              context,
              'Cannot delete active order. Please complete or cancel it first.',
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      return;
    }

    if (_isOrderAlreadyDeleted(order)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(
              context,
              'This order has already been deleted.',
            ),
          ),
          backgroundColor: Colors.grey,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Delete Order')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(
                    context,
                    'Are you sure you want to delete this order from your history?',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.format(
                    context,
                    'Order #{id}',
                    values: {'id': order.id.substring(0, 8)},
                  ),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  AppStrings.format(
                    context,
                    'Status: {status}',
                    values: {
                      'status': AppStrings.translate(
                        context,
                        Formatters.formatOrderStatus(order.status.name),
                      ),
                    },
                  ),
                  style: TextStyle(
                    color: _getStatusColor(order.status),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: SnakoColors.harissa.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: SnakoColors.harissa,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            AppStrings.translate(context, 'Important:'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        AppStrings.translate(
                          context,
                          '• This order will be removed from your order history\n'
                          '• Analytics and earnings data will be preserved\n'
                          '• This action cannot be undone',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _deleteOrder(order.id);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                  foregroundColor: Colors.white,
                ),
                child: Text(AppStrings.translate(context, 'Delete')),
              ),
            ],
          ),
    );
  }

  bool _isOrderActive(Order order) {
    // Active orders are those that are still in progress
    return order.status == OrderStatus.pending ||
        order.status == OrderStatus.confirmed ||
        order.status == OrderStatus.preparing ||
        order.status == OrderStatus.ready ||
        order.status == OrderStatus.pickedup ||
        order.status == OrderStatus.pickedUp;
  }

  bool _isOrderAlreadyDeleted(Order order) {
    // Check if order has already been deleted by driver
    return order.specialInstructions?.contains('[DELETED BY DRIVER]') ?? false;
  }

  void _deleteOrder(String orderId) async {
    final orderProvider = context.read<OrderProvider>();

    try {
      // Check if order is active before deleting
      final order = orderProvider.myOrders.firstWhere(
        (o) => o.id == orderId,
        orElse: () => throw Exception('Order not found'),
      );

      if (_isOrderActive(order)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(
                  context,
                  'Cannot delete active order. Please complete or cancel it first.',
                ),
              ),
              backgroundColor: SnakoColors.harissa,
            ),
          );
        }
        return;
      }

      if (_isOrderAlreadyDeleted(order)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(
                  context,
                  'This order has already been deleted.',
                ),
              ),
              backgroundColor: Colors.grey,
            ),
          );
        }
        return;
      }

      await orderProvider.deleteOrder(orderId);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Order #{id} deleted successfully',
                values: {'id': orderId.substring(0, 8)},
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to delete order: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return SnakoColors.harissa;
      case OrderStatus.confirmed:
        return SnakoColors.harissa;
      case OrderStatus.preparing:
        return SnakoColors.harissa;
      case OrderStatus.ready:
        return SnakoColors.mintTea;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return SnakoColors.mintTea;
      case OrderStatus.delivered:
        return SnakoColors.mintTea;
      case OrderStatus.cancelled:
        return SnakoColors.harissa;
    }
  }

  IconData _getStatusIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.pending;
      case OrderStatus.confirmed:
        return Icons.person_add;
      case OrderStatus.preparing:
        return Icons.restaurant;
      case OrderStatus.ready:
        return Icons.check_circle;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }
}
