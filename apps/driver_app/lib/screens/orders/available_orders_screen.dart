import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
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
        title: const Text('Available Orders'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              print('[AvailableOrdersScreen] Manual refresh triggered');
              _loadAvailableOrders();
            },
            tooltip: 'Refresh orders',
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          // IMMEDIATE fallback - show this if anything goes wrong
          print('[AvailableOrdersScreen] Builder starting...');
          
          return Consumer<OrderProvider>(
            builder: (context, orderProvider, child) {
              print('[AvailableOrdersScreen] Consumer builder called');
              print('[AvailableOrdersScreen] isLoading: ${orderProvider.isLoading}');
              print('[AvailableOrdersScreen] availableOrders: ${orderProvider.availableOrders.length}');
              
              // Show loading state
              if (orderProvider.isLoading && orderProvider.availableOrders.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Loading available orders...'),
                    ],
                  ),
                );
              }
              
              // Show error state
              if (orderProvider.error != null && orderProvider.availableOrders.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error, size: 48, color: Colors.red),
                      const SizedBox(height: 16),
                      Text('Error: ${orderProvider.error}'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => orderProvider.loadAvailableOrders(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              
              // Show empty state with debug info
              if (orderProvider.availableOrders.isEmpty) {
                return SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        // Debug card - ALWAYS visible when empty
                        Card(
                          color: Colors.blue[50],
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.bug_report, color: Colors.blue),
                                    SizedBox(width: 8),
                                    Text(
                                      'Debug Information',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(),
                                const SizedBox(height: 8),
                                _buildDebugRow('Loading', orderProvider.isLoading.toString()),
                                _buildDebugRow('Error', orderProvider.error ?? 'None'),
                                _buildDebugRow('Orders', orderProvider.availableOrders.length.toString()),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          print('[AvailableOrdersScreen] Force reload');
                                          orderProvider.loadAvailableOrders();
                                        },
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Reload'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _testDirectQuery(context),
                                        icon: const Icon(Icons.search),
                                        label: const Text('Test Query'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        const EmptyStateWidget(
                          title: 'No available orders',
                          message: 'Check back later for new delivery opportunities',
                          icon: Icons.assignment,
                        ),
                      ],
                    ),
                  ),
                );
              }
              
              // Show orders list
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: orderProvider.availableOrders.length,
                itemBuilder: (context, index) {
                  final order = orderProvider.availableOrders[index];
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
                                  'Order #${order.id.substring(0, 8)}',
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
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
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Available',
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
                              const Icon(Icons.restaurant, size: 16, color: Colors.grey),
                              const SizedBox(width: 8),
                              Text('From: ${order.restaurantName ?? "Unknown"}'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.person, size: 16, color: Colors.grey),
                              const SizedBox(width: 8),
                              Text('To: ${order.customerName ?? "Unknown"}'),
                            ],
                          ),
                          const SizedBox(height: 4),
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
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${order.items.length} items'),
                                    Text(
                                      'Total: ${Formatters.formatHungarianForint(order.totalAmount)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Delivery Fee: ${Formatters.formatHungarianForint(500.0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                    ),
                                  ),
                                  Text(
                                    'Distance: ${_calculateDistance(order)} km',
                                    style: TextStyle(color: Colors.grey[600]),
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
                                  label: const Text('Details'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _rejectOrder(order.id),
                                  icon: const Icon(Icons.close),
                                  label: const Text('Reject'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _acceptOrder(order.id),
                                  icon: const Icon(Icons.check),
                                  label: const Text('Accept'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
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
              );
            },
          );
        },
      ),
    );
  }

  void _acceptOrder(String orderId) {
    final authProvider = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    
    if (authProvider.user != null) {
      orderProvider.acceptOrder(orderId, authProvider.user!.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order accepted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _rejectOrder(String orderId) {
    final authProvider = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    
    // Pass driverId if available (for assigned orders), null for available orders
    final driverId = authProvider.user?.id;
    orderProvider.rejectOrder(orderId, driverId: driverId);
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Order rejected. It will be available for other drivers.'),
        backgroundColor: Colors.orange,
      ),
    );
  }

  String _calculateDistance(shared_models.Order order) {
    // This would normally calculate the actual distance
    // For demo purposes, return a random distance
    return (2.5 + (order.id.hashCode % 10) * 0.5).toStringAsFixed(1);
  }

  Widget _buildDebugRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          Text(
            value,
            style: TextStyle(
              color: value == 'None' || value == '0' ? Colors.grey : Colors.blue[700],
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
      final unassigned = await firestore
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
          builder: (context) => AlertDialog(
            title: const Text('Query Test Results'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total orders: ${allOrders.docs.length}'),
                  Text('Unassigned orders: ${unassigned.docs.length}'),
                  const SizedBox(height: 8),
                  const Text('Check console for details', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      print('[Test] Error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Test error: $e')),
        );
      }
    }
  }
}




