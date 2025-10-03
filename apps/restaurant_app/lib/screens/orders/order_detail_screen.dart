import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/order_provider.dart';
import 'assign_driver_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orderId = ModalRoute.of(context)?.settings.arguments as String?;
    if (orderId != null) {
      final orderProvider = context.read<OrderProvider>();
      _order = orderProvider.orders.firstWhere(
        (order) => order.id == orderId,
        orElse: () => throw Exception('Order not found'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Details')),
        body: const Center(
          child: Text('Order not found'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${_order!.id.substring(0, 8)}'),
        actions: [
          _buildStatusActions(),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _getStatusIcon(_order!.status),
                      color: _getStatusColor(_order!.status),
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Formatters.formatOrderStatus(_order!.status.name),
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _getStatusColor(_order!.status),
                            ),
                          ),
                          Text(
                            'Order placed ${Formatters.formatRelativeTime(_order!.createdAt)}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Customer Information - Enhanced
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.person,
                        color: Colors.blue.shade700,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Customer Information',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildCustomerInfoRow(
                    'Name',
                    _order!.customerName ?? 'Not provided',
                    Icons.person_outline,
                  ),
                  _buildCustomerInfoRow(
                    'Phone',
                    _order!.customerPhone ?? 'Not provided',
                    Icons.phone,
                  ),
                  _buildCustomerInfoRow(
                    'Email',
                    _order!.customerEmail ?? 'Not provided',
                    Icons.email,
                  ),
                  const SizedBox(height: 12),
                  _buildCustomerInfoRow(
                    'Delivery Address',
                    _order!.deliveryAddress,
                    Icons.location_on,
                    isAddress: true,
                  ),
                  if (_order!.specialInstructions?.isNotEmpty == true) ...[
                    const SizedBox(height: 12),
                    _buildCustomerInfoRow(
                      'Special Instructions',
                      _order!.specialInstructions!,
                      Icons.note,
                      isAddress: true,
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Quick Actions
                  if (_order!.customerPhone != null)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _callCustomer(_order!.customerPhone!),
                            icon: const Icon(Icons.phone, size: 18),
                            label: const Text('Call Customer'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _assignDriver(),
                            icon: const Icon(Icons.person_add, size: 18),
                            label: const Text('Assign Driver'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.blue,
                              side: const BorderSide(color: Colors.blue),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Order Items
            Text(
              'Order Items',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: _order!.items.map((item) => _buildOrderItem(item)).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Order Summary
            Text(
              'Order Summary',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSummaryRow('Subtotal', _order!.subtotal),
                    _buildSummaryRow('Delivery Fee', _order!.deliveryFee),
                    _buildSummaryRow('Tax', _order!.tax),
                    const Divider(),
                    _buildSummaryRow(
                      'Total',
                      _order!.totalAmount,
                      isTotal: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Special Instructions
            if (_order!.specialInstructions?.isNotEmpty == true) ...[
              Text(
                'Special Instructions',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_order!.specialInstructions ?? ''),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildCustomerInfoRow(String label, String value, IconData icon, {bool isAddress = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: Colors.blue.shade600,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isAddress ? 14 : 16,
                    fontWeight: isAddress ? FontWeight.w500 : FontWeight.w600,
                    color: isAddress ? Colors.blue.shade800 : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                if (item.specialInstructions?.isNotEmpty == true)
                  Text(
                    item.specialInstructions ?? '',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          Text('${item.quantity}x'),
          const SizedBox(width: 16),
          Text(
            Formatters.formatHungarianForint(item.price * item.quantity),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, double amount, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          Text(
            Formatters.formatHungarianForint(amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: isTotal ? 16 : 14,
              color: isTotal ? Colors.green : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusActions() {
    switch (_order!.status) {
      case OrderStatus.pending:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.check, color: Colors.green),
              onPressed: () => _acceptOrder(),
              tooltip: 'Accept Order',
            ),
            IconButton(
              icon: const Icon(Icons.cancel, color: Colors.red),
              onPressed: () => _cancelOrder(),
              tooltip: 'Cancel Order',
            ),
          ],
        );
      case OrderStatus.confirmed:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_order!.driverId == null)
              IconButton(
                icon: const Icon(Icons.person_add, color: Colors.orange),
                onPressed: () => _assignDriver(),
                tooltip: 'Assign Driver',
              ),
            IconButton(
              icon: const Icon(Icons.restaurant, color: Colors.blue),
              onPressed: () => _startPreparing(),
              tooltip: 'Start Preparing',
            ),
          ],
        );
      case OrderStatus.preparing:
        return IconButton(
          icon: const Icon(Icons.check_circle, color: Colors.green),
          onPressed: () => _markReady(),
          tooltip: 'Mark Ready',
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _acceptOrder() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.acceptOrder(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere((order) => order.id == _order!.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order accepted'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _startPreparing() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.startPreparing(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere((order) => order.id == _order!.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order preparation started'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _markReady() {
    final orderProvider = context.read<OrderProvider>();
    orderProvider.markReady(_order!.id);
    setState(() {
      _order = orderProvider.orders.firstWhere((order) => order.id == _order!.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order marked as ready'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _cancelOrder() {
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
              orderProvider.cancelOrder(_order!.id);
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

  void _assignDriver() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AssignDriverScreen(
          orderId: _order!.id,
        ),
      ),
    );
  }

  void _callCustomer(String phoneNumber) async {
    try {
      // Remove any non-digit characters except + for international numbers
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
      final Uri phoneUri = Uri(scheme: 'tel', path: cleanNumber);
      
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cannot make phone call to $phoneNumber'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error calling customer: $e'),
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



