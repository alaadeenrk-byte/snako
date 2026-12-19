import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart'
    show NotificationTapRouter;
import 'package:shared_models/shared_models.dart' as shared_models;
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
// import 'order_detail_screen.dart';

class AvailableOrdersScreen extends StatefulWidget {
  const AvailableOrdersScreen({super.key});

  @override
  State<AvailableOrdersScreen> createState() => _AvailableOrdersScreenState();
}

class _AvailableOrdersScreenState extends State<AvailableOrdersScreen> {
  @override
  void initState() {
    super.initState();
    // Load available orders when screen is initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAvailableOrders();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Note: We don't reload here to avoid double-loading
    // The initState and refresh button handle loading
  }

  void _loadAvailableOrders() {
    final orderProvider = context.read<OrderProvider>();
    print('[AvailableOrdersScreen] Loading available orders...');
    orderProvider.loadAvailableOrders();
  }

  @override
  Widget build(BuildContext context) {
    print('[AvailableOrdersScreen] ========================================');
    print('[AvailableOrdersScreen] build() called');
    print('[AvailableOrdersScreen] ========================================');

    // ALWAYS return a Scaffold - this ensures something is always shown
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Available Orders')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              print('[AvailableOrdersScreen] Manual refresh triggered');
              _loadAvailableOrders();
            },
            tooltip: AppStrings.translate(context, 'Refresh orders'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          // IMMEDIATE fallback - show this if anything goes wrong
          print('[AvailableOrdersScreen] Builder starting...');

          return Consumer<OrderProvider>(
            builder: (context, orderProvider, child) {
              final myId = context.read<AuthProvider>().user?.id;
              // The order opened from a phone notification comes first.
              final orders = NotificationTapRouter.highlightedFirst(
                myId == null
                    ? <shared_models.Order>[]
                    // Orders the store sent to everyone nearby come first:
                    // the first driver to accept takes them.
                    : ([...orderProvider.availableOrdersFor(myId)]..sort(
                      (a, b) =>
                          (b.driverBroadcastAt != null ? 1 : 0) -
                          (a.driverBroadcastAt != null ? 1 : 0),
                    )),
                NotificationTapRouter.highlightedOrderId.value,
                (order) => order.id,
              );
              print('[AvailableOrdersScreen] Consumer builder called');
              print(
                '[AvailableOrdersScreen] isLoading: ${orderProvider.isLoading}',
              );
              print(
                '[AvailableOrdersScreen] availableOrders: ${orderProvider.availableOrders.length}',
              );

              // Show loading state
              if (orderProvider.isLoading &&
                  orderProvider.availableOrders.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text(
                        AppStrings.translate(
                          context,
                          'Loading available orders...',
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Show error state
              if (orderProvider.error != null &&
                  orderProvider.availableOrders.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error,
                        size: 48,
                        color: SnakoColors.harissa,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppStrings.format(
                          context,
                          'Error: {error}',
                          values: {'error': orderProvider.error!},
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => orderProvider.loadAvailableOrders(),
                        child: Text(AppStrings.translate(context, 'Retry')),
                      ),
                    ],
                  ),
                );
              }

              if (orders.isEmpty) {
                return EmptyStateWidget(
                  title: AppStrings.translate(context, 'No available orders'),
                  message: AppStrings.translate(
                    context,
                    'New orders will appear here as stores send them.',
                  ),
                  icon: Icons.assignment,
                );
              }

              // Show orders list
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
                          final offeredToMe =
                              myId != null && order.pendingDriverId == myId;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          AppStrings.format(
                                            context,
                                            'Order #{id}',
                                            values: {
                                              'id': order.id.substring(0, 8),
                                            },
                                          ),
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleLarge?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: SnakoColors.harissa,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          AppStrings.translate(
                                            context,
                                            offeredToMe
                                                ? 'Offered to you'
                                                : order.driverBroadcastAt !=
                                                    null
                                                ? 'Open to nearby drivers'
                                                : 'Available',
                                          ),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.restaurant,
                                        size: 16,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        AppStrings.format(
                                          context,
                                          'From: {name}',
                                          values: {
                                            'name':
                                                order.restaurantName ??
                                                'Unknown',
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person,
                                        size: 16,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        AppStrings.format(
                                          context,
                                          'To: {name}',
                                          values: {
                                            'name':
                                                order.customerName ?? 'Unknown',
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on,
                                        size: 16,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          order.deliveryAddress,
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.format(
                                                context,
                                                '{count} items',
                                                values: {
                                                  'count':
                                                      '${order.items.length}',
                                                },
                                              ),
                                            ),
                                            Text(
                                              AppStrings.format(
                                                context,
                                                'Total: {amount}',
                                                values: {
                                                  'amount':
                                                      Formatters.formatPrice(
                                                        order.totalAmount,
                                                      ),
                                                },
                                              ),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    Theme.of(
                                                      context,
                                                    ).colorScheme.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            AppStrings.format(
                                              context,
                                              'Delivery Fee: {amount}',
                                              values: {
                                                'amount':
                                                    Formatters.formatPrice(
                                                      order.driverEarning ??
                                                          order.deliveryFee,
                                                    ) +
                                                    (order.isGroupDelivery
                                                        ? ' · ${order.deliveryGroupStores.length} 🏪'
                                                        : ''),
                                              },
                                            ),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.of(context).pushNamed(
                                              '/order-detail',
                                              arguments: order.id,
                                            );
                                          },
                                          icon: const Icon(Icons.info),
                                          label: Text(
                                            AppStrings.translate(
                                              context,
                                              'Details',
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (offeredToMe) ...[
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () => _decline(order),
                                            child: Text(
                                              AppStrings.translate(
                                                context,
                                                'Decline',
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () => _accept(order),
                                          child: Text(
                                            AppStrings.translate(
                                              context,
                                              'Accept',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _accept(shared_models.Order order) async {
    final driverId = context.read<AuthProvider>().user?.id;
    if (driverId == null) return;
    final orderProvider = context.read<OrderProvider>();
    await orderProvider.acceptOrder(order.id, driverId);
    if (!mounted) return;
    final error = orderProvider.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error == null
              ? AppStrings.translate(
                context,
                'Order accepted. You will find it in My Orders.',
              )
              : error.replaceFirst('Exception: ', ''),
        ),
        backgroundColor:
            error == null ? SnakoColors.mintTea : SnakoColors.harissa,
      ),
    );
  }

  Future<void> _decline(shared_models.Order order) async {
    final orderProvider = context.read<OrderProvider>();
    await orderProvider.declineOffer(order.id);
    if (!mounted) return;
    final error = orderProvider.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error == null
              ? AppStrings.translate(
                context,
                'Declined. The store will offer it to another driver.',
              )
              : error.replaceFirst('Exception: ', ''),
        ),
        backgroundColor:
            error == null ? SnakoColors.mintTea : SnakoColors.harissa,
      ),
    );
  }

  Widget _buildDebugRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$label:', style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(
            value,
            style: TextStyle(
              color:
                  value == 'None' || value == '0'
                      ? Colors.grey
                      : Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _testDirectQuery(BuildContext context) async {
    try {
      print('[AvailableOrdersScreen] Testing direct Firestore query...');
      final firestore = FirebaseFirestore.instance;

      // Test 1: Get all orders
      final allOrders = await firestore.collection('orders').limit(5).get();
      print('[Test] Total orders in database: ${allOrders.docs.length}');

      // Test 2: Get unassigned orders
      final unassigned =
          await firestore
              .collection('orders')
              .where('driverId', isNull: true)
              .limit(5)
              .get();
      print('[Test] Unassigned orders: ${unassigned.docs.length}');

      // Test 3: Check status values
      for (var doc in unassigned.docs.take(3)) {
        final data = doc.data();
        print('[Test] Order ${doc.id.substring(0, 8)}:');
        print('  - Status: ${data['status']} (${data['status'].runtimeType})');
        print('  - DriverId: ${data['driverId']}');
        print('  - CustomerId: ${data['customerId']}');
      }

      // Show results in a dialog
      if (context.mounted) {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                title: Text(
                  AppStrings.translate(context, 'Query Test Results'),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.format(
                          context,
                          'Total orders: {count}',
                          values: {'count': allOrders.docs.length.toString()},
                        ),
                      ),
                      Text(
                        AppStrings.format(
                          context,
                          'Unassigned orders: {count}',
                          values: {'count': unassigned.docs.length.toString()},
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.translate(
                          context,
                          'Check console for details',
                        ),
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppStrings.translate(context, 'OK')),
                  ),
                ],
              ),
        );
      }
    } catch (e) {
      print('[Test] Error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Test error: {error}',
                values: {'error': e.toString()},
              ),
            ),
          ),
        );
      }
    }
  }
}
