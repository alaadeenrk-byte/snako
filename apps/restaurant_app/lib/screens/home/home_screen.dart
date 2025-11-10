import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/menu_provider.dart';
import '../menu/menu_screen.dart';
import '../orders/simplified_order_management.dart';
import '../profile/profile_screen.dart';
import 'simplified_dashboard.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeTab(),
    const MenuScreen(),
    const SimplifiedOrderManagement(),
    const ProfileScreen(),
  ];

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
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Orders',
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<RestaurantProvider>().loadRestaurant(authProvider.user!.id);
        context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
        context.read<MenuProvider>().loadMenuItems(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Restaurant Dashboard'),
        actions: [
          Consumer<RestaurantProvider>(
            builder: (context, restaurantProvider, child) {
              if (restaurantProvider.restaurant != null) {
                return Switch(
                  value: restaurantProvider.restaurant!.isOpen,
                  onChanged: (value) {
                    restaurantProvider.updateRestaurantStatus(value);
                  },
                  activeColor: Colors.green,
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: Consumer4<AuthProvider, RestaurantProvider, OrderProvider, MenuProvider>(
        builder: (context, authProvider, restaurantProvider, orderProvider, menuProvider, child) {
          if (restaurantProvider.isLoading || orderProvider.isLoading) {
            return const LoadingWidget(message: 'Loading restaurant data...');
          }

          if (restaurantProvider.error != null) {
            return CustomErrorWidget(
              message: restaurantProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  restaurantProvider.loadRestaurant(authProvider.user!.id);
                }
              },
            );
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: 'Error loading orders: ${orderProvider.error!}',
              onRetry: () {
                if (authProvider.user != null) {
                  orderProvider.loadRestaurantOrders(authProvider.user!.id);
                }
              },
            );
          }

          final restaurant = restaurantProvider.restaurant;
          if (restaurant == null) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Restaurant not found',
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // Check if restaurant needs setup
          if (restaurant.name.isEmpty || restaurant.description.isEmpty || restaurant.address.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.of(context).pushReplacementNamed('/restaurant-setup');
            });
            return const LoadingWidget(message: 'Redirecting to setup...');
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Restaurant Status Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          restaurant.isOpen ? Icons.check_circle : Icons.cancel,
                          color: restaurant.isOpen ? Colors.green : Colors.red,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                restaurant.name,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                restaurant.isOpen ? 'Open for orders' : 'Closed',
                                style: TextStyle(
                                  color: restaurant.isOpen ? Colors.green : Colors.red,
                                  fontWeight: FontWeight.w500,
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

                // Simple Stats
                Text(
                  'Overview',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Total Orders',
                        value: '${orderProvider.orders.length}',
                        icon: Icons.shopping_bag,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: 'Menu Items',
                        value: '${menuProvider.menuItems.length}',
                        icon: Icons.restaurant_menu,
                        color: Colors.purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Recent Orders - Show ALL orders including rejected/unassigned ones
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
                // Show all orders from provider (including rejected/unassigned)
                Builder(
                  builder: (context) {
                    // Get all orders, prioritizing unassigned (rejected) orders
                    final allOrders = orderProvider.visibleOrders;
                    final unassignedOrders = allOrders.where((o) => o.driverId == null).toList();
                    final assignedOrders = allOrders.where((o) => o.driverId != null).toList();
                    // Show unassigned first, then assigned
                    final sortedOrders = [...unassignedOrders, ...assignedOrders].take(5).toList();
                    
                    if (sortedOrders.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: EmptyStateWidget(
                            title: 'No orders yet',
                            message: 'Orders will appear here when customers place them',
                            icon: Icons.receipt_long,
                          ),
                        ),
                      );
                    }
                    
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: sortedOrders.length,
                      itemBuilder: (context, index) {
                        final order = sortedOrders[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: _getStatusColor(order.status),
                              child: Icon(
                                _getStatusIcon(order.status),
                                color: Colors.white,
                              ),
                            ),
                            title: Text('Order #${order.id.substring(0, 8)}'),
                            subtitle: Text(
                              '${order.items.length} items • ${Formatters.formatHungarianForint(order.totalAmount)}',
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (order.driverId == null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.red[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'No Driver',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  Formatters.formatOrderStatus(order.status.name),
                                  style: TextStyle(
                                    color: _getStatusColor(order.status),
                                    fontWeight: FontWeight.w500,
                                  ),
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
                  },
                ),
              ],
            ),
          );
        },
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
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orange, size: 16),
                      SizedBox(width: 8),
                      Text(
                        'Note:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    '• Orders will be hidden from the dashboard view\n'
                    '• All orders remain in the database\n'
                    '• Analytics and business data are completely preserved\n'
                    '• You can view hidden orders in the Orders tab',
                    style: TextStyle(fontSize: 12, color: Colors.orange),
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
              backgroundColor: Colors.orange,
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



