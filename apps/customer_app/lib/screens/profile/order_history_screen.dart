import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadCustomerOrders(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order History'),
        centerTitle: true,
      ),
      body: Consumer<OrderProvider>(
        builder: (context, orderProvider, child) {
          if (orderProvider.isLoading) {
            return const LoadingWidget(message: 'Loading order history...');
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: orderProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  orderProvider.loadCustomerOrders(authProvider.user!.id);
                }
              },
            );
          }

          // Filter out deleted orders (orders with [DELETED BY CUSTOMER] in special instructions)
          final orders = orderProvider.customerOrders.where((order) {
            return !(order.specialInstructions?.contains('[DELETED BY CUSTOMER]') ?? false);
          }).toList();

          if (orders.isEmpty) {
            return const EmptyStateWidget(
              title: 'No orders yet',
              message: 'Your order history will appear here',
              icon: Icons.receipt_long,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              return _buildOrderCard(order);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Order #${order.id.substring(0, 8)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(order.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    Formatters.formatOrderStatus(order.status.name),
                    style: TextStyle(
                      color: _getStatusColor(order.status),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Order Details
            // Brief item summary (fetch name if missing)
            Text(
              '${order.items.length} items',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            ...order.items.take(3).map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: _ItemName(quantity: item.quantity, fallbackName: item.name, menuItemId: item.menuItemId),
                  ),
                  Text(
                    Formatters.formatHungarianForint(item.totalPrice),
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                ],
              ),
            )),
            if (order.items.length > 3)
              Text(
                '+ ${order.items.length - 3} more',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            const SizedBox(height: 4),
            Text(
              'Total: ${Formatters.formatHungarianForint(order.totalAmount)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
            const SizedBox(height: 8),

            // Order Date
            Text(
              'Ordered on ${Formatters.formatDateTime(order.createdAt)}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _showOrderDetails(order);
                    },
                    icon: const Icon(Icons.visibility, size: 16),
                    label: const Text('View Details'),
                  ),
                ),
                const SizedBox(width: 8),
                if (order.driverId != null) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          '/live-tracking',
                          arguments: order.id,
                        );
                      },
                      icon: const Icon(Icons.navigation, size: 16),
                      label: const Text('Track Live'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (order.status == OrderStatus.delivered) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _reorderItems(order);
                      },
                      icon: const Icon(Icons.replay, size: 16),
                      label: const Text('Reorder'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // Delete button for completed orders
                if (order.status == OrderStatus.delivered || order.status == OrderStatus.cancelled)
                  IconButton(
                    onPressed: () {
                      _showDeleteConfirmation(order);
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    tooltip: 'Delete Order',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderDetails(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Order #${order.id.substring(0, 8)}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Status: ${Formatters.formatOrderStatus(order.status.name)}'),
              const SizedBox(height: 8),
              const Text('Items:'),
              const SizedBox(height: 4),
              ...order.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: _ItemName(quantity: item.quantity, fallbackName: item.name, menuItemId: item.menuItemId),
                    ),
                    Text(Formatters.formatHungarianForint(item.totalPrice)),
                  ],
                ),
              )),
              const SizedBox(height: 8),
              Text('Subtotal: ${Formatters.formatHungarianForint(order.subtotal)}'),
              Text('Delivery Fee: ${Formatters.formatHungarianForint(order.deliveryFee)}'),
              Text('Tax: ${Formatters.formatHungarianForint(order.tax)}'),
              Text('Total: ${Formatters.formatHungarianForint(order.totalAmount)}'),
              const SizedBox(height: 8),
              Text('Ordered: ${Formatters.formatDateTime(order.createdAt)}'),
              if (order.specialInstructions?.isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text('Special Instructions: ${order.specialInstructions}'),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _reorderItems(Order order) {
    final orderProvider = context.read<OrderProvider>();
    
    // Clear current cart
    orderProvider.clearCart();
    
    // Add items from the order back to cart
    for (final item in order.items) {
      orderProvider.addToCart(item);
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Items added to cart!'),
        backgroundColor: Colors.green,
      ),
    );
    
    Navigator.of(context).pop();
    Navigator.of(context).pushNamed('/cart');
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
            const Text('Are you sure you want to delete this order?'),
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
              _deleteOrder(order);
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

  void _deleteOrder(Order order) async {
    final orderProvider = context.read<OrderProvider>();
    
    try {
      await orderProvider.deleteOrder(order.id);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order #${order.id.substring(0, 8)} deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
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
        return Colors.blue;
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
}

class _ItemName extends StatefulWidget {
  final int quantity;
  final String fallbackName;
  final String menuItemId;

  const _ItemName({
    required this.quantity,
    required this.fallbackName,
    required this.menuItemId,
  });

  @override
  State<_ItemName> createState() => _ItemNameState();
}

class _ItemNameState extends State<_ItemName> {
  String? _name;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ensureName();
  }

  Future<void> _ensureName() async {
    if (widget.fallbackName.trim().isNotEmpty) {
      setState(() => _name = widget.fallbackName);
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final snap = await FirebaseFirestore.instance.collection('menuItems').doc(widget.menuItemId).get();
      if (snap.exists) {
        final data = snap.data() as Map<String, dynamic>;
        setState(() => _name = (data['name'] as String?)?.trim().isNotEmpty == true ? data['name'] as String : widget.fallbackName);
      } else {
        setState(() => _name = widget.fallbackName);
      }
    } catch (_) {
      setState(() => _name = widget.fallbackName);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final display = _name ?? widget.fallbackName;
    return Text(
      '$display x${widget.quantity}',
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Colors.grey[700]),
    );
  }
}
