import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class SimpleOrdersScreen extends StatefulWidget {
  const SimpleOrdersScreen({super.key});

  @override
  State<SimpleOrdersScreen> createState() => _SimpleOrdersScreenState();
}

class _SimpleOrdersScreenState extends State<SimpleOrdersScreen> {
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
        title: Text(_tr('Customer Orders')),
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
      margin: const EdgeInsets.only(bottom: 12),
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
                _buildStatusChip(order.status.toString().split('.').last),
              ],
            ),
            const SizedBox(height: 8),

            // Customer Info
            Row(
              children: [
                const Icon(Icons.person, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  _tr(order.customerName ?? 'Unknown'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.phone, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(_tr(order.customerPhone ?? 'N/A')),
              ],
            ),
            const SizedBox(height: 8),

            // Order Items
            Text(
              AppStrings.format(
                context,
                '{count} item(s)',
                values: {'count': order.items.length.toString()},
              ),
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),

            // Total Amount
            Text(
              AppStrings.format(
                context,
                'Total: {amount}',
                values: {'amount': Formatters.formatPrice(order.total)},
              ),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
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
            const SizedBox(height: 12),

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
                if (order.status == 'pending')
                  Expanded(
                    child: CustomButton(
                      text: _tr('Find Driver'),
                      onPressed: () {
                        _findAndAssignDriver(order);
                      },
                      backgroundColor: SnakoColors.mintTea,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    String label;

    switch (status.toLowerCase()) {
      case 'pending':
        color = SnakoColors.harissa;
        label = _tr('Pending');
        break;
      case 'confirmed':
        color = SnakoColors.harissa;
        label = _tr('Confirmed');
        break;
      case 'preparing':
        color = SnakoColors.harissa;
        label = _tr('Preparing');
        break;
      case 'ready':
        color = SnakoColors.semoule;
        label = _tr('Ready');
        break;
      case 'pickedup':
        color = Theme.of(context).colorScheme.onSurface;
        label = _tr('Picked Up');
        break;
      case 'delivered':
        color = SnakoColors.mintTea;
        label = _tr('Delivered');
        break;
      case 'cancelled':
        color = SnakoColors.harissa;
        label = _tr('Cancelled');
        break;
      default:
        color = Colors.grey;
        label = status;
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
                    context,
                    'Customer',
                    _tr(order.customerName ?? 'Unknown'),
                  ),
                  _buildDetailRow(
                    context,
                    'Phone',
                    _tr(order.customerPhone ?? 'N/A'),
                  ),
                  _buildDetailRow(
                    context,
                    'Email',
                    _tr(order.customerEmail ?? 'N/A'),
                  ),
                  _buildDetailRow(context, 'Address', order.deliveryAddress),
                  _buildDetailRow(
                    context,
                    'Status',
                    _tr(order.status.toString().split('.').last),
                  ),
                  _buildDetailRow(
                    context,
                    'Total',
                    Formatters.formatPrice(order.total),
                  ),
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
              if (order.status == 'pending')
                CustomButton(
                  text: _tr('Find Driver'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    _findAndAssignDriver(order);
                  },
                  backgroundColor: SnakoColors.mintTea,
                ),
            ],
          ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '${AppStrings.translate(context, label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _findAndAssignDriver(Order order) async {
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
                Text(_tr('Finding available driver...')),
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
                                          _assignDriverToOrder(order, driver);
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

  void _assignDriverToOrder(Order order, Driver driver) async {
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
}
