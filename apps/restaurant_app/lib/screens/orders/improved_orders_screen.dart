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
  String _tr(String text) => AppStrings.translate(context, text);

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
        title: Text(_tr('Order Management')),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadOrders),
        ],
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (orderProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: SnakoColors.harissa,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _tr('Error loading orders'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orderProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(text: _tr('Retry'), onPressed: _loadOrders),
                ],
              ),
            );
          }

          if (orderProvider.orders.isEmpty) {
            return Center(
              child: EmptyStateWidget(
                title: _tr('No Orders Yet'),
                message: _tr(
                  'Customer orders will appear here when they place orders',
                ),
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
                  AppStrings.format(
                    context,
                    'Order #{id}',
                    values: {'id': order.id.substring(0, 8)},
                  ),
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
                  order.customerName ?? _tr('Unknown Customer'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.phone, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(order.customerPhone ?? _tr('N/A')),
              ],
            ),
            const SizedBox(height: 8),

            // Order Items
            Text(
              AppStrings.format(
                context,
                '{count} item(s) - {amount}',
                values: {
                  'count': order.items.length.toString(),
                  'amount': Formatters.formatPrice(order.total),
                },
              ),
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
                    text: _tr('View Details'),
                    onPressed: () {
                      _showOrderDetails(order);
                    },
                    backgroundColor: SnakoColors.harissa,
                  ),
                ),
                const SizedBox(width: 8),
                if (order.status == OrderStatus.pending)
                  Expanded(
                    child: CustomButton(
                      text: _tr('Assign Driver'),
                      onPressed: () {
                        _assignDriverToOrder(order);
                      },
                      backgroundColor: SnakoColors.mintTea,
                    ),
                  ),
                if (order.status == OrderStatus.confirmed)
                  Expanded(
                    child: CustomButton(
                      text: _tr('Driver Assigned'),
                      onPressed: null,
                      backgroundColor: SnakoColors.harissa,
                    ),
                  ),
                if (order.status == OrderStatus.ready)
                  Expanded(
                    child: CustomButton(
                      text: _tr('Mark Picked Up'),
                      onPressed: () {
                        _markOrderPickedUp(order);
                      },
                      backgroundColor: SnakoColors.harissa,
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
        color = SnakoColors.harissa;
        label = 'Pending';
        break;
      case OrderStatus.confirmed:
        color = SnakoColors.harissa;
        label = 'Confirmed';
        break;
      case OrderStatus.preparing:
        color = SnakoColors.harissa;
        label = 'Preparing';
        break;
      case OrderStatus.ready:
        color = SnakoColors.semoule;
        label = 'Ready';
        break;
      case OrderStatus.pickedUp:
      case OrderStatus.pickedup:
        color = Theme.of(context).colorScheme.onSurface;
        label = 'Picked Up';
        break;
      case OrderStatus.delivered:
        color = SnakoColors.mintTea;
        label = 'Delivered';
        break;
      case OrderStatus.cancelled:
        color = SnakoColors.harissa;
        label = 'Cancelled';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        _tr(label),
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
      builder:
          (context) => AlertDialog(
            title: Text(
              AppStrings.format(
                context,
                'Order #{id}',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow(
                    'Customer',
                    order.customerName ?? _tr('Unknown Customer'),
                  ),
                  _buildDetailRow('Phone', order.customerPhone ?? _tr('N/A')),
                  _buildDetailRow('Email', order.customerEmail ?? _tr('N/A')),
                  _buildDetailRow('Address', order.deliveryAddress),
                  _buildDetailRow(
                    'Status',
                    _tr(Formatters.formatOrderStatus(order.status.name)),
                  ),
                  _buildDetailRow('Total', Formatters.formatPrice(order.total)),
                  const SizedBox(height: 16),
                  Text(
                    _tr('Order Items:'),
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        AppStrings.format(
                          context,
                          '• {name} x{quantity} - {price}',
                          values: {
                            'name': item.name,
                            'quantity': item.quantity.toString(),
                            'price': Formatters.formatPrice(item.price),
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Close')),
              ),
              if (order.status == OrderStatus.pending)
                CustomButton(
                  text: _tr('Assign Driver'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    _assignDriverToOrder(order);
                  },
                  backgroundColor: SnakoColors.mintTea,
                ),
              if (order.status == OrderStatus.confirmed)
                CustomButton(
                  text: _tr('Driver Assigned'),
                  onPressed: null,
                  backgroundColor: SnakoColors.harissa,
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
              '${_tr(label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _assignDriverToOrder(Order order) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text(_tr('Finding available drivers...')),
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
          content: Text(
            AppStrings.format(
              context,
              'Error finding drivers: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _showNoDriversDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('No Available Drivers')),
            content: Text(
              _tr(
                'There are currently no available drivers. Please try again later.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('OK')),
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
      builder:
          (context) => DraggableScrollableSheet(
            initialChildSize: 0.8,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder:
                (context, scrollController) => Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_shipping,
                              color: SnakoColors.harissa,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _tr('Available Drivers'),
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
                        child:
                            drivers.isEmpty
                                ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.person_off,
                                        size: 64,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 16),
                                      Text(
                                        _tr('No drivers available'),
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        _tr(
                                          'All drivers are currently busy or offline',
                                        ),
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
                                        color:
                                            Theme.of(
                                              context,
                                            ).colorScheme.surface,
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
                                        contentPadding: const EdgeInsets.all(
                                          16,
                                        ),
                                        leading: CircleAvatar(
                                          radius: 24,
                                          backgroundColor: SnakoColors.mintTea
                                              .withOpacity(0.1),
                                          child:
                                              driver.profileImageUrl != null
                                                  ? ClipOval(
                                                    child: Image.network(
                                                      driver.profileImageUrl!,
                                                      width: 48,
                                                      height: 48,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  )
                                                  : const Icon(
                                                    Icons.person,
                                                    color: SnakoColors.mintTea,
                                                    size: 24,
                                                  ),
                                        ),
                                        title: Text(
                                          driver.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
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
                                                  color: SnakoColors.mintTea,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  _tr('Available for delivery'),
                                                  style: TextStyle(
                                                    color:
                                                        Theme.of(
                                                          context,
                                                        ).colorScheme.onSurface,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        trailing: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: SnakoColors.mintTea,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            _tr('ASSIGN'),
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          _confirmDriverAssignment(
                                            order,
                                            driver,
                                          );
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
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Assign Driver')),
            content: Text(
              AppStrings.format(
                context,
                'Assign {name} to Order #{id}?',
                values: {'name': driver.name, 'id': order.id.substring(0, 8)},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              CustomButton(
                text: _tr('Assign'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _executeDriverAssignment(order, driver);
                },
                backgroundColor: SnakoColors.mintTea,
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
          content: Text(
            AppStrings.format(
              context,
              'Driver {name} assigned to order',
              values: {'name': driver.name},
            ),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );

      // Refresh orders
      _loadOrders();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error assigning driver: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _markOrderPickedUp(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Mark Order Picked Up')),
            content: Text(
              AppStrings.format(
                context,
                'Mark Order #{id} as picked up?',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              CustomButton(
                text: _tr('Mark Picked Up'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _executeMarkPickedUp(order);
                },
                backgroundColor: SnakoColors.harissa,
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
        SnackBar(
          content: Text(_tr('Order marked as picked up')),
          backgroundColor: SnakoColors.mintTea,
        ),
      );

      // Refresh orders
      _loadOrders();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error updating order: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }
}
