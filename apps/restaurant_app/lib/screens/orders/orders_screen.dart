import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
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
        title: const Text('Orders'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Pending', icon: Icon(Icons.pending)),
            Tab(text: 'Preparing', icon: Icon(Icons.restaurant)),
            Tab(text: 'Ready', icon: Icon(Icons.check_circle)),
            Tab(text: 'All', icon: Icon(Icons.list)),
          ],
        ),
      ),
      body: Consumer2<AuthProvider, OrderProvider>(
        builder: (context, authProvider, orderProvider, child) {
          if (orderProvider.isLoading) {
            return const LoadingWidget(message: 'Loading orders...');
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
      return const EmptyStateWidget(
        title: 'No orders',
        message: 'Orders will appear here when customers place them',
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
              child: Icon(
                _getStatusIcon(order.status),
                color: Colors.white,
              ),
            ),
            title: Text('Order #${order.id.substring(0, 8)}'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Customer Information
                if (order.customerName != null)
                  Text(
                    'Customer: ${order.customerName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                if (order.customerPhone != null)
                  Text(
                    'Phone: ${order.customerPhone}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                const SizedBox(height: 4),
                // Order Details
                Text('${order.items.length} items'),
                Text(
                  'Total: ${Formatters.formatHungarianForint(order.totalAmount)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Status: ${Formatters.formatOrderStatus(order.status.name)}',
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
                if (order.status == OrderStatus.delivered || order.status == OrderStatus.cancelled)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _showDeleteConfirmation(order),
                    tooltip: 'Delete Order',
                  ),
              ],
            ),
            onTap: () {
              Navigator.of(context).pushNamed(
                '/order-detail',
                arguments: order.id,
              );
            },
          ),
        );
      },
    );
  }

  void _showDeleteConfirmation(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to delete this order from your history?'),
            const SizedBox(height: 8),
            Text(
              'Order #${order.id.substring(0, 8)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue, size: 16),
                      SizedBox(width: 8),
                      Text(
                        'Important:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    '• This order will be removed from your order history\n'
                    '• Analytics and business data will be preserved\n'
                    '• This action cannot be undone',
                    style: TextStyle(fontSize: 12, color: Colors.blue),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteOrder(order.id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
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
              content: Text('Order #${orderId.substring(0, 8)} deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to delete order'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete order: $e'),
            backgroundColor: Colors.red,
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
              icon: const Icon(Icons.check, color: Colors.green),
              onPressed: () => _acceptOrder(order.id),
              tooltip: 'Accept Order',
            ),
            IconButton(
              icon: const Icon(Icons.cancel, color: Colors.red),
              onPressed: () => _cancelOrder(order.id),
              tooltip: 'Cancel Order',
            ),
          ],
        );
      case OrderStatus.confirmed:
        return IconButton(
          icon: const Icon(Icons.restaurant, color: Colors.blue),
          onPressed: () => _startPreparing(order.id),
          tooltip: 'Start Preparing',
        );
      case OrderStatus.preparing:
        return IconButton(
          icon: const Icon(Icons.check_circle, color: Colors.green),
          onPressed: () => _markReady(order.id),
          tooltip: 'Mark Ready',
        );
      case OrderStatus.ready:
        return const Icon(
          Icons.check_circle,
          color: Colors.green,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _acceptOrder(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.acceptOrder(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order accepted'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _startPreparing(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.startPreparing(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order preparation started'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _markReady(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.markReady(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order marked as ready'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _cancelOrder(String orderId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Order'),
        content: const Text('Are you sure you want to cancel this order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              final orderProvider = context.read<OrderProvider>();
              orderProvider.cancelOrder(orderId);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Order cancelled'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.purple;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.pickedup:
        return Colors.teal;
      case OrderStatus.pickedUp:
        return Colors.teal;
      case OrderStatus.delivered:
        return Colors.green;
      case OrderStatus.cancelled:
        return Colors.red;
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



