import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/driver_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/location_provider.dart';
import '../orders/available_orders_screen.dart';
import '../orders/my_orders_screen.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeTab(),
    const AvailableOrdersScreen(),
    const MyOrdersScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        _initializeDriver();
      }
    });
  }
  
  Future<void> _initializeDriver() async {
    final authProvider = context.read<AuthProvider>();
    final driverProvider = context.read<DriverProvider>();
    final locationProvider = context.read<LocationProvider>();
    final orderProvider = context.read<OrderProvider>();
    
    // Load driver data and set as available
    await driverProvider.loadDriver(authProvider.user!.id);
    
    // Initialize location and update driver location
    await locationProvider.initializeLocation();
    if (locationProvider.currentPosition != null) {
      await driverProvider.updateLocation(
        locationProvider.currentPosition!.latitude,
        locationProvider.currentPosition!.longitude,
      );
    }
    
    // Start location tracking for real-time updates
    await driverProvider.startLocationTracking(authProvider.user!.id);
    
    // Load driver's orders
    print('HomeScreen: Loading orders for driver ${authProvider.user!.id}');
    orderProvider.loadMyOrders(authProvider.user!.id);
    
    // Also try loading after a delay to see if it's a timing issue
    Future.delayed(Duration(seconds: 2), () {
      print('HomeScreen: Retrying order load after delay');
      orderProvider.loadMyOrders(authProvider.user!.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
          
          // Refresh available orders when switching to Available tab (index 1)
          if (index == 1) {
            final orderProvider = context.read<OrderProvider>();
            print('[HomeScreen] Switched to Available Orders tab, refreshing...');
            orderProvider.loadAvailableOrders();
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment),
            label: 'Available',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_shipping),
            label: 'My Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Dashboard'),
        actions: [
          Consumer<DriverProvider>(
            builder: (context, driverProvider, child) {
              if (driverProvider.driver != null) {
                return Switch(
                  value: driverProvider.driver!.status == DriverStatus.available,
                  onChanged: (value) {
                    final newStatus = value ? DriverStatus.available : DriverStatus.offline;
                    driverProvider.updateDriverStatus(newStatus);
                  },
                  activeColor: Colors.green,
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: Consumer4<AuthProvider, DriverProvider, OrderProvider, LocationProvider>(
        builder: (context, authProvider, driverProvider, orderProvider, locationProvider, child) {
          if (driverProvider.isLoading) {
            return const LoadingWidget(message: 'Loading driver data...');
          }

          if (driverProvider.error != null) {
            return CustomErrorWidget(
              message: driverProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  driverProvider.loadDriver(authProvider.user!.id);
                }
              },
            );
          }

          final driver = driverProvider.driver;
          if (driver == null) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_shipping, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Driver profile not found',
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Driver Status Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          driver.status == DriverStatus.available ? Icons.check_circle : Icons.cancel,
                          color: driver.status == DriverStatus.available ? Colors.green : Colors.red,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driver.name,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _getStatusText(driver.status),
                                style: TextStyle(
                                  color: _getStatusColor(driver.status),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (locationProvider.currentAddress != null)
                                Text(
                                  locationProvider.currentAddress!,
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Quick Stats
                Text(
                  'Today\'s Stats',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Available Orders',
                        value: '${orderProvider.availableOrders.length}',
                        icon: Icons.assignment,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: 'Active Orders',
                        value: '${orderProvider.activeOrders.length}',
                        icon: Icons.local_shipping,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Today\'s Completed',
                        value: '${driverProvider.getTodayCompletedOrders(orderProvider.completedOrders)}',
                        icon: Icons.check_circle,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: 'Today\'s Earnings',
                        value: '${driverProvider.getTodayEarnings(orderProvider.completedOrders).toInt()} Ft',
                        icon: Icons.attach_money,
                        color: Colors.purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Recent Orders
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Orders',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (orderProvider.visibleOrders.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.delete_sweep),
                        tooltip: 'Hide All Orders',
                        onPressed: () {
                          _showHideAllConfirmation(context, orderProvider.visibleOrders.length);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (orderProvider.visibleOrders.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: EmptyStateWidget(
                        title: 'No orders yet',
                        message: 'Accepted orders will appear here',
                        icon: Icons.local_shipping,
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: orderProvider.visibleOrders.take(5).length,
                    itemBuilder: (context, index) {
                      final order = orderProvider.visibleOrders[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _getOrderStatusColor(order.status),
                            child: Icon(
                              _getOrderStatusIcon(order.status),
                              color: Colors.white,
                            ),
                          ),
                          title: Text('Order #${order.id.substring(0, 8)}'),
                          subtitle: Text(
                            '${order.items.length} items • ${Formatters.formatHungarianForint(order.totalAmount)}',
                          ),
                          trailing: Text(
                            Formatters.formatOrderStatus(order.status.name),
                            style: TextStyle(
                              color: _getOrderStatusColor(order.status),
                              fontWeight: FontWeight.w500,
                            ),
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
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _getStatusText(DriverStatus status) {
    switch (status) {
      case DriverStatus.offline:
        return 'Offline';
      case DriverStatus.available:
        return 'Available for orders';
      case DriverStatus.busy:
        return 'Busy';
      case DriverStatus.onDelivery:
        return 'On delivery';
    }
  }

  Color _getStatusColor(DriverStatus status) {
    switch (status) {
      case DriverStatus.offline:
        return Colors.red;
      case DriverStatus.available:
        return Colors.green;
      case DriverStatus.busy:
        return Colors.orange;
      case DriverStatus.onDelivery:
        return Colors.blue;
    }
  }

  Color _getOrderStatusColor(OrderStatus status) {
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

  IconData _getOrderStatusIcon(OrderStatus status) {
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
      case OrderStatus.pickedUp:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }

  double _calculateTotalEarnings(List<Order> completedOrders) {
    // Assuming a fixed delivery fee per order
    const double deliveryFee = 500.0; // 500 Ft per delivery
    return completedOrders.length * deliveryFee;
  }

  void _showHideAllConfirmation(BuildContext context, int orderCount) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hide All Orders'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to hide all $orderCount order(s) from the dashboard?'),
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
                        'Note:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    '• Orders will be hidden from the dashboard view\n'
                    '• All orders remain in the database\n'
                    '• Analytics and business data are completely preserved\n'
                    '• You can view hidden orders in the My Orders tab',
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
              _hideAllOrders(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hide All'),
          ),
        ],
      ),
    );
  }

  void _hideAllOrders(BuildContext context) async {
    final orderProvider = context.read<OrderProvider>();
    
    try {
      final success = await orderProvider.hideAllOrders();
      
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('All orders hidden from dashboard. Analytics are preserved.'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to hide orders: ${orderProvider.error ?? 'Unknown error'}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}



