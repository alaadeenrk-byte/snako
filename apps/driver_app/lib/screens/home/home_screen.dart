import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart'
    show NotificationTap, NotificationTapRouter;
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/driver_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/location_provider.dart';
import '../orders/available_orders_screen.dart';
import '../orders/my_orders_screen.dart';
import '../profile/profile_screen.dart';
import '../profile/work_hours_screen.dart' show WorkModeText;
import '../../widgets/outside_delivery_card.dart';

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
    // The dashboard counts available orders (and offers to this driver), so
    // listen from the start, not only once the Available tab is opened.
    orderProvider.loadAvailableOrders();

    // Also try loading after a delay to see if it's a timing issue
    Future.delayed(Duration(seconds: 2), () {
      print('HomeScreen: Retrying order load after delay');
      orderProvider.loadMyOrders(authProvider.user!.id);
    });
  }

  /// A tapped phone notification: an order opens My Orders (or Available
  /// orders when it is not his yet) with the order highlighted; anything
  /// else opens the notifications page.
  Future<void> _openNotification(NotificationTap tap) async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    Navigator.of(
      context,
    ).popUntil((route) => route.isFirst || route.settings.name == '/home');
    // A reminder to finish the account opens the screen to fix it.
    if (tap.type == 'profile_reminder') {
      if (tap.target == 'edit-profile') {
        Navigator.of(context).pushNamed('/edit-profile');
      } else {
        setState(() => _currentIndex = 0);
      }
      return;
    }
    if (!tap.isOrder) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationsInboxScreen(userId: user.id),
        ),
      );
      return;
    }
    var mine = true;
    try {
      final order =
          await FirebaseFirestore.instance
              .collection('orders')
              .doc(tap.orderId)
              .get();
      mine = order.data()?['driverId'] == user.id;
    } catch (_) {}
    if (!mounted) return;
    setState(() => _currentIndex = mine ? 2 : 1);
    final orderProvider = context.read<OrderProvider>();
    if (mine) {
      orderProvider.loadMyOrders(user.id);
    } else {
      orderProvider.loadAvailableOrders();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveNavScaffold(
      selectedIndex: _currentIndex,
      onDestinationSelected: (index) {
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
      destinations: [
        ResponsiveNavDestination(
          icon: Icon(Icons.dashboard),
          label: AppStrings.translate(context, 'Dashboard'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.assignment),
          label: AppStrings.translate(context, 'Available'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.local_shipping),
          label: AppStrings.translate(context, 'My Orders'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.person),
          label: AppStrings.translate(context, 'Profile'),
        ),
      ],
      body: Stack(
        children: [
          _screens[_currentIndex],
          if (context.watch<AuthProvider>().user case final user?)
            Positioned(
              width: 0,
              height: 0,
              child: SystemNotificationListener(
                userId: user.id,
                onNotificationTap: _openNotification,
              ),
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
  String _tr(String text) => AppStrings.translate(context, text);

  Future<void> _setOnline(DriverProvider provider, bool online) async {
    try {
      await provider.setOnline(online);
      if (!mounted) return;
      final driver = provider.driver;
      if (driver != null && driver.isScheduled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(WorkModeText.describe(context, driver))),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not save: {error}',
              values: {'error': '$error'},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Driver Dashboard')),
        actions: [
          Consumer<DriverProvider>(
            builder: (context, driverProvider, child) {
              if (driverProvider.driver != null) {
                return Switch(
                  value: driverProvider.wantsToWork,
                  onChanged: (value) => _setOnline(driverProvider, value),
                  activeColor: SnakoColors.mintTea,
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: Consumer4<
        AuthProvider,
        DriverProvider,
        OrderProvider,
        LocationProvider
      >(
        builder: (
          context,
          authProvider,
          driverProvider,
          orderProvider,
          locationProvider,
          child,
        ) {
          if (driverProvider.isLoading) {
            return LoadingWidget(message: _tr('Loading driver data...'));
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
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_shipping, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    _tr('Driver profile not found'),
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
                if (driverProvider.locationError != null)
                  Card(
                    color: SnakoColors.harissa.withValues(alpha: 0.12),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: const Icon(
                        Icons.location_off,
                        color: SnakoColors.harissa,
                      ),
                      title: Text(
                        AppStrings.translate(
                          context,
                          driverProvider.locationError!,
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () {
                          if (authProvider.user != null) {
                            driverProvider.startLocationTracking(
                              authProvider.user!.id,
                            );
                          }
                        },
                        child: Text(_tr('Retry')),
                      ),
                    ),
                  ),
                // Driver Status Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          driver.status == DriverStatus.available
                              ? Icons.check_circle
                              : Icons.cancel,
                          color:
                              driver.status == DriverStatus.available
                                  ? SnakoColors.mintTea
                                  : SnakoColors.harissa,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driver.name,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                _getStatusText(driver.status),
                                style: TextStyle(
                                  color: _getStatusColor(driver.status),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                WorkModeText.describe(context, driver),
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontSize: 12,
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

                // Outside deliveries (QR codes), easy to reach.
                if (authProvider.user != null) ...[
                  OutsideDeliveryCard(driverId: authProvider.user!.id),
                  const SizedBox(height: 16),
                ],

                // Quick Stats
                Text(
                  _tr('Today\'s Stats'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: _tr('Available Orders'),
                        value:
                            '${authProvider.user == null ? 0 : orderProvider.availableOrdersFor(authProvider.user!.id).length}',
                        icon: Icons.assignment,
                        color: SnakoColors.harissa,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: _tr('Active Orders'),
                        value: '${orderProvider.activeOrders.length}',
                        icon: Icons.local_shipping,
                        color: SnakoColors.harissa,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: _tr('Today\'s Completed'),
                        value:
                            '${driverProvider.getTodayCompletedOrders(orderProvider.completedOrders)}',
                        icon: Icons.check_circle,
                        color: SnakoColors.mintTea,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: _tr('Today\'s Earnings'),
                        value: Formatters.formatPrice(
                          driverProvider.getTodayEarnings(
                            orderProvider.completedOrders,
                          ),
                        ),
                        icon: SnakoIcons.dinar,
                        color: SnakoColors.harissa,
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
                      _tr('Recent Orders'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (orderProvider.visibleOrders.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.delete_sweep),
                        tooltip: _tr('Hide All Orders'),
                        onPressed: () {
                          _showHideAllConfirmation(
                            context,
                            orderProvider.visibleOrders.length,
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (orderProvider.visibleOrders.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: EmptyStateWidget(
                        title: _tr('No orders yet'),
                        message: _tr('Accepted orders will appear here'),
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
                          title: Text(
                            AppStrings.format(
                              context,
                              'Order #{id}',
                              values: {'id': order.id.substring(0, 8)},
                            ),
                          ),
                          subtitle: Text(
                            AppStrings.format(
                              context,
                              '{count} items • {amount}',
                              values: {
                                'count': order.items.length.toString(),
                                'amount': Formatters.formatPrice(
                                  order.totalAmount,
                                ),
                              },
                            ),
                          ),
                          trailing: Text(
                            _tr(
                              Formatters.formatOrderStatus(order.status.name),
                            ),
                            style: TextStyle(
                              color: _getOrderStatusColor(order.status),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            Navigator.of(
                              context,
                            ).pushNamed('/order-detail', arguments: order.id);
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
        return _tr('Offline');
      case DriverStatus.available:
        return _tr('Available for orders');
      case DriverStatus.busy:
        return _tr('Busy');
      case DriverStatus.onDelivery:
        return _tr('On delivery');
    }
  }

  Color _getStatusColor(DriverStatus status) {
    switch (status) {
      case DriverStatus.offline:
        return SnakoColors.harissa;
      case DriverStatus.available:
        return SnakoColors.mintTea;
      case DriverStatus.busy:
        return SnakoColors.harissa;
      case DriverStatus.onDelivery:
        return SnakoColors.harissa;
    }
  }

  Color _getOrderStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return SnakoColors.harissa;
      case OrderStatus.confirmed:
        return SnakoColors.harissa;
      case OrderStatus.preparing:
        return SnakoColors.harissa;
      case OrderStatus.ready:
        return SnakoColors.mintTea;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return SnakoColors.mintTea;
      case OrderStatus.delivered:
        return SnakoColors.mintTea;
      case OrderStatus.cancelled:
        return SnakoColors.harissa;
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
    // The driver earns the whole delivery fee set by Snako (road distance).
    return completedOrders.fold(
      0.0,
      (total, o) => total + (o.driverEarning ?? o.deliveryFee),
    );
  }

  void _showHideAllConfirmation(BuildContext context, int orderCount) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Hide All Orders')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.format(
                    context,
                    'Are you sure you want to hide all {count} order(s) from the dashboard?',
                    values: {'count': orderCount.toString()},
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: SnakoColors.harissa.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: SnakoColors.harissa,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            _tr('Note:'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        _tr(
                          '• Orders will be hidden from the dashboard view\n'
                          '• All orders remain in the database\n'
                          '• Analytics and business data are completely preserved\n'
                          '• You can view hidden orders in the My Orders tab',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _hideAllOrders(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                  foregroundColor: Colors.white,
                ),
                child: Text(_tr('Hide All')),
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
            SnackBar(
              content: Text(
                _tr(
                  'All orders hidden from dashboard. Analytics are preserved.',
                ),
              ),
              backgroundColor: SnakoColors.mintTea,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.format(
                  context,
                  'Failed to hide orders: {error}',
                  values: {
                    'error': _tr(orderProvider.error ?? 'Unknown error'),
                  },
                ),
              ),
              backgroundColor: SnakoColors.harissa,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error: {error}',
                values: {'error': e.toString()},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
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
