import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import 'order_detail_screen.dart';
import '../../widgets/order_actions.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadRestaurantOrders(
          authProvider.user!.id,
        );
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Orders')),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              text: AppStrings.translate(context, 'Pending'),
              icon: const Icon(Icons.pending),
            ),
            Tab(
              text: AppStrings.translate(context, 'Preparing'),
              icon: const Icon(Icons.restaurant),
            ),
            Tab(
              text: AppStrings.translate(context, 'Ready'),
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
              message: AppStrings.translate(context, 'Loading orders...'),
            );
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: orderProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  orderProvider.loadRestaurantOrders(authProvider.user!.id);
                }
              },
            );
          }

          return TabBarView(
            controller: _tabController,
            children: [
              _buildOrdersList(orderProvider.pendingOrders),
              _buildOrdersList(orderProvider.preparingOrders),
              _buildOrdersList(orderProvider.readyOrders),
              _buildOrdersList(orderProvider.orders),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOrdersList(List<Order> orders) {
    if (orders.isEmpty) {
      return EmptyStateWidget(
        title: AppStrings.translate(context, 'No orders'),
        message: AppStrings.translate(
          context,
          'Orders will appear here when customers place them',
        ),
        icon: Icons.receipt_long,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: _getStatusColor(order.status),
              child: Icon(_getStatusIcon(order.status), color: Colors.white),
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
                // Customer Information
                if (order.customerName != null)
                  Text(
                    AppStrings.format(
                      context,
                      'Customer: {name}',
                      values: {'name': order.customerName!},
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                if (order.customerPhone != null)
                  Text(
                    AppStrings.format(
                      context,
                      'Phone: {phone}',
                      values: {'phone': order.customerPhone!},
                    ),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                const SizedBox(height: 4),
                // Order Details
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
                      'amount': Formatters.formatPrice(order.totalAmount),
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
                _buildOrderActions(order),
                // Delete button for delivered/cancelled orders
                if (order.status == OrderStatus.delivered ||
                    order.status == OrderStatus.cancelled)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: SnakoColors.harissa,
                    ),
                    onPressed: () => _showDeleteConfirmation(order),
                    tooltip: AppStrings.translate(context, 'Delete Order'),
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
    );
  }

  void _showDeleteConfirmation(Order order) {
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
                          '• Analytics and business data will be preserved\n'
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

  void _deleteOrder(String orderId) async {
    final orderProvider = context.read<OrderProvider>();

    try {
      final success = await orderProvider.deleteOrder(orderId);

      if (context.mounted) {
        if (success) {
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
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(context, 'Failed to delete order'),
              ),
              backgroundColor: SnakoColors.harissa,
            ),
          );
        }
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

  Widget _buildOrderActions(Order order) {
    switch (order.status) {
      case OrderStatus.pending:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.check, color: SnakoColors.mintTea),
              onPressed: () => _acceptOrder(order.id),
              tooltip: AppStrings.translate(context, 'Accept Order'),
            ),
            IconButton(
              icon: const Icon(Icons.cancel, color: SnakoColors.harissa),
              onPressed:
                  () => cancelOrderWithReason(
                    context,
                    orderId: order.id,
                    cancel:
                        () =>
                            context.read<OrderProvider>().cancelOrder(order.id),
                  ),
              tooltip: AppStrings.translate(context, 'Cancel Order'),
            ),
          ],
        );
      case OrderStatus.confirmed:
        return IconButton(
          icon: const Icon(Icons.restaurant, color: SnakoColors.harissa),
          onPressed: () => _startPreparing(order.id),
          tooltip: AppStrings.translate(context, 'Start Preparing'),
        );
      case OrderStatus.preparing:
        return IconButton(
          icon: const Icon(Icons.check_circle, color: SnakoColors.mintTea),
          onPressed: () => _markReady(order.id),
          tooltip: AppStrings.translate(context, 'Mark Ready'),
        );
      case OrderStatus.ready:
        return const Icon(Icons.check_circle, color: SnakoColors.mintTea);
      default:
        return const SizedBox.shrink();
    }
  }

  void _acceptOrder(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.acceptOrder(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.translate(context, 'Order accepted')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _startPreparing(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.startPreparing(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Order preparation started'),
        ),
        backgroundColor: SnakoColors.harissa,
      ),
    );
  }

  void _markReady(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.markReady(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.translate(context, 'Order marked as ready')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  void _cancelOrder(String orderId) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Cancel Order')),
            content: Text(
              AppStrings.translate(
                context,
                'Are you sure you want to cancel this order?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'No')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  final orderProvider = context.read<OrderProvider>();
                  orderProvider.cancelOrder(orderId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.translate(context, 'Order cancelled'),
                      ),
                      backgroundColor: SnakoColors.harissa,
                    ),
                  );
                },
                child: Text(
                  AppStrings.translate(context, 'Yes'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
    );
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
        return SnakoColors.mintTea;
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
        return Icons.check_circle_outline;
      case OrderStatus.preparing:
        return Icons.restaurant;
      case OrderStatus.ready:
        return Icons.check_circle;
      case OrderStatus.pickedup:
        return Icons.local_shipping;
      case OrderStatus.pickedUp:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }
}
