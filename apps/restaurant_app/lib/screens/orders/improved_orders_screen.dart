import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class ImprovedOrdersScreen extends StatefulWidget {
  const ImprovedOrdersScreen({super.key});

  @override
  State<ImprovedOrdersScreen> createState() => _ImprovedOrdersScreenState();
}

class _ImprovedOrdersScreenState extends State<ImprovedOrdersScreen> {
  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _loadOrders() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Management'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadOrders,
          ),
        ],
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (orderProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading orders',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orderProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    text: 'Retry',
                    onPressed: _loadOrders,
                  ),
                ],
              ),
            );
          }

          if (orderProvider.orders.isEmpty) {
            return const Center(
              child: EmptyStateWidget(
                title: 'No Orders Yet',
                message: 'Customer orders will appear here when they place orders',
                icon: Icons.shopping_bag_outlined,
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _loadOrders();
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: orderProvider.orders.length,
              itemBuilder: (context, index) {
                final order = orderProvider.orders[index];
                return _buildOrderCard(order);
              },
            ),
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
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                _buildStatusChip(order.status),
              ],
            ),
            const SizedBox(height: 12),
            
            // Customer Info
            Row(
              children: [
                const Icon(Icons.person, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  order.customerName ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.phone, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(order.customerPhone ?? 'N/A'),
              ],
            ),
            const SizedBox(height: 8),
            
            // Order Items
            Text(
              '${order.items.length} item(s) - ${Formatters.formatHungarianForint(order.total)}',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            
            // Delivery Address
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.deliveryAddress,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    text: 'View Details',
                    onPressed: () {
                      _showOrderDetails(order);
                    },
                    backgroundColor: Colors.blue,
                  ),
                ),
                const SizedBox(width: 8),
                if (order.status == OrderStatus.pending)
                  Expanded(
                    child: CustomButton(
                      text: 'Assign Driver',
                      onPressed: () {
                        _assignDriverToOrder(order);
                      },
                      backgroundColor: Colors.green,
                    ),
                  ),
                if (order.status == OrderStatus.confirmed)
                  Expanded(
                    child: CustomButton(
                      text: 'Driver Assigned',
                      onPressed: null,
                      backgroundColor: Colors.orange,
                    ),
                  ),
                if (order.status == OrderStatus.ready)
                  Expanded(
                    child: CustomButton(
                      text: 'Mark Picked Up',
                      onPressed: () {
                        _markOrderPickedUp(order);
                      },
                      backgroundColor: Colors.orange,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(OrderStatus status) {
    Color color;
    String label;
    
    switch (status) {
      case OrderStatus.pending:
        color = Colors.orange;
        label = 'Pending';
        break;
      case OrderStatus.confirmed:
        color = Colors.blue;
        label = 'Confirmed';
        break;
      case OrderStatus.confirmed:
        color = Colors.deepOrange;
        label = 'Assigned';
        break;
      case OrderStatus.preparing:
        color = Colors.purple;
        label = 'Preparing';
        break;
      case OrderStatus.ready:
        color = Colors.amber;
        label = 'Ready';
        break;
      case OrderStatus.pickedUp:
        color = Colors.indigo;
        label = 'Picked Up';
        break;
      case OrderStatus.delivered:
        color = Colors.green;
        label = 'Delivered';
        break;
      case OrderStatus.cancelled:
        color = Colors.red;
        label = 'Cancelled';
        break;
      default:
        color = Colors.grey;
        label = status.toString().split('.').last;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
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
              _buildDetailRow('Customer', order.customerName ?? 'Unknown'),
              _buildDetailRow('Phone', order.customerPhone ?? 'N/A'),
              _buildDetailRow('Email', order.customerEmail ?? 'N/A'),
              _buildDetailRow('Address', order.deliveryAddress),
              _buildDetailRow('Status', order.status.toString().split('.').last),
              _buildDetailRow('Total', Formatters.formatHungarianForint(order.total)),
              const SizedBox(height: 16),
              const Text(
                'Order Items:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...order.items.map((item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• ${item.name} x${item.quantity} - ${Formatters.formatHungarianForint(item.price)}'),
              )),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (order.status == OrderStatus.pending)
            CustomButton(
              text: 'Assign Driver',
              onPressed: () {
                Navigator.of(context).pop();
                _assignDriverToOrder(order);
              },
              backgroundColor: Colors.green,
            ),
          if (order.status == OrderStatus.confirmed)
            CustomButton(
              text: 'Driver Assigned',
              onPressed: null,
              backgroundColor: Colors.orange,
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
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
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  void _assignDriverToOrder(Order order) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Finding available drivers...'),
          ],
        ),
      ),
    );

    try {
      // Find available drivers
      final orderProvider = context.read<OrderProvider>();
      final drivers = await orderProvider.getAvailableDrivers();
      
      Navigator.of(context).pop(); // Close loading dialog
      
      if (drivers.isEmpty) {
        _showNoDriversDialog();
        return;
      }
      
      // Show driver selection dialog
      _showDriverSelectionDialog(order, drivers);
      
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error finding drivers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showNoDriversDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('No Available Drivers'),
        content: const Text('There are currently no available drivers. Please try again later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showDriverSelectionDialog(Order order, List<Driver> drivers) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.local_shipping, color: Colors.blue, size: 28),
                    const SizedBox(width: 12),
                    const Text(
                      'Available Drivers',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Driver list with proper constraints
              Flexible(
                child: drivers.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
          children: [
                            Icon(Icons.person_off, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'No drivers available',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'All drivers are currently busy or offline',
                              style: TextStyle(color: Colors.grey),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
            itemCount: drivers.length,
            itemBuilder: (context, index) {
              final driver = drivers[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.grey.withOpacity(0.1),
                                  spreadRadius: 1,
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                                radius: 24,
                    backgroundColor: Colors.green.withOpacity(0.1),
                    child: driver.profileImageUrl != null
                        ? ClipOval(
                            child: Image.network(
                              driver.profileImageUrl!,
                                          width: 48,
                                          height: 48,
                              fit: BoxFit.cover,
                            ),
                          )
                                    : const Icon(Icons.person, color: Colors.green, size: 24),
                  ),
                  title: Text(
                    driver.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                                  Text(
                                    driver.phone,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                                        size: 16,
                                        color: Colors.green[600],
                          ),
                                      const SizedBox(width: 6),
                          Text(
                            'Available for delivery',
                            style: TextStyle(
                              color: Colors.green[600],
                                          fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                                  color: Colors.green,
                                  borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'ASSIGN',
                      style: TextStyle(
                                    color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    _confirmDriverAssignment(order, driver);
                  },
                ),
              );
            },
          ),
        ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDriverAssignment(Order order, Driver driver) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Driver'),
        content: Text('Assign ${driver.name} to Order #${order.id.substring(0, 8)}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CustomButton(
            text: 'Assign',
            onPressed: () {
              Navigator.of(context).pop();
              _executeDriverAssignment(order, driver);
            },
            backgroundColor: Colors.green,
          ),
        ],
      ),
    );
  }

  void _executeDriverAssignment(Order order, Driver driver) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      await orderProvider.assignDriverToOrder(order.id, driver.id);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Driver ${driver.name} assigned to order'),
          backgroundColor: Colors.green,
        ),
      );
      
      // Refresh orders
      _loadOrders();
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error assigning driver: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _markOrderPickedUp(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark Order Picked Up'),
        content: Text('Mark Order #${order.id.substring(0, 8)} as picked up?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CustomButton(
            text: 'Mark Picked Up',
            onPressed: () {
              Navigator.of(context).pop();
              _executeMarkPickedUp(order);
            },
            backgroundColor: Colors.orange,
          ),
        ],
      ),
    );
  }

  void _executeMarkPickedUp(Order order) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      await orderProvider.updateOrderStatus(order.id, OrderStatus.pickedUp);
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order marked as picked up'),
          backgroundColor: Colors.green,
        ),
      );
      
      // Refresh orders
      _loadOrders();
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating order: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
