import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import 'order_detail_screen.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> with SingleTickerProviderStateMixin {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                print('🔄 Refreshing driver orders...');
                context.read<OrderProvider>().loadMyOrders(authProvider.user!.id);
              }
            },
            tooltip: 'Refresh Orders',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Active', icon: Icon(Icons.local_shipping)),
            Tab(text: 'Completed', icon: Icon(Icons.check_circle)),
            Tab(text: 'All', icon: Icon(Icons.list)),
          ],
        ),
      ),
      body: Consumer2<AuthProvider, OrderProvider>(
        builder: (context, authProvider, orderProvider, child) {
          if (orderProvider.isLoading) {
            return const LoadingWidget(message: 'Loading your orders...');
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
            print('Order ${order.id.substring(0, 8)}: status=${order.status.name}, driverId=${order.driverId}');
          }
          print('=======================');

          return RefreshIndicator(
            onRefresh: () async {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                print('Pull-to-refresh: Loading driver orders...');
                context.read<OrderProvider>().loadMyOrders(authProvider.user!.id);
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
    if (orders.isEmpty) {
      return const EmptyStateWidget(
        title: 'No orders',
        message: 'Your accepted orders will appear here',
        icon: Icons.local_shipping,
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
                if (order.status == OrderStatus.ready || order.status == OrderStatus.pickedup || order.status == OrderStatus.pickedUp)
                  IconButton(
                    icon: const Icon(Icons.navigation),
                    onPressed: () {
                      Navigator.of(context).pushNamed(
                        '/navigation',
                        arguments: order.id,
                      );
                    },
                    tooltip: 'Navigate',
                  ),
                _buildOrderActions(order),
                // Delete button - show for all orders except active ones (pending, confirmed, preparing, ready, pickedup)
                // Also check if order is already deleted
                if (!_isOrderActive(order) && !_isOrderAlreadyDeleted(order))
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _showDeleteConfirmation(order),
                    tooltip: 'Delete Order',
                  )
                else if (_isOrderActive(order))
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.grey),
                    onPressed: null,
                    tooltip: 'Cannot delete active order',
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

  Widget _buildOrderActions(Order order) {
    switch (order.status) {
      case OrderStatus.confirmed:
        return ElevatedButton(
          onPressed: () => _pickupOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
          ),
          child: const Text('Pickup'),
        );
      case OrderStatus.preparing:
        return const Text('Preparing...', style: TextStyle(color: Colors.purple));
      case OrderStatus.ready:
        return ElevatedButton(
          onPressed: () => _pickupOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Pickup'),
        );
      case OrderStatus.pickedup:
        return ElevatedButton(
          onPressed: () => _deliverOrder(order.id),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
          child: const Text('Deliver'),
        );
      case OrderStatus.delivered:
        return const Icon(
          Icons.check_circle,
          color: Colors.green,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _pickupOrder(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.pickupOrder(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order picked up successfully!'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _deliverOrder(String orderId) {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.deliverOrder(orderId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order delivered successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }


  void _showDeleteConfirmation(Order order) {
    // Don't show dialog if order is active or already deleted
    if (_isOrderActive(order)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete active order. Please complete or cancel it first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    if (_isOrderAlreadyDeleted(order)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This order has already been deleted.'),
          backgroundColor: Colors.grey,
        ),
      );
      return;
    }
    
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
            const SizedBox(height: 4),
            Text(
              'Status: ${Formatters.formatOrderStatus(order.status.name)}',
              style: TextStyle(
                color: _getStatusColor(order.status),
                fontWeight: FontWeight.w500,
              ),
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
                    '• Analytics and earnings data will be preserved\n'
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
            const SnackBar(
              content: Text('Cannot delete active order. Please complete or cancel it first.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      
      if (_isOrderAlreadyDeleted(order)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This order has already been deleted.'),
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
            content: Text('Order #${orderId.substring(0, 8)} deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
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

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.deepOrange;
      case OrderStatus.preparing:
        return Colors.purple;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.pickedup:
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



