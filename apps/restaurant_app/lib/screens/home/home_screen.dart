import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart'
    show NotificationTap, NotificationTapRouter;
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/menu_provider.dart';
import '../menu/menu_screen.dart';
import '../orders/simplified_order_management.dart';
import '../profile/profile_screen.dart';
import '../../widgets/admin_setup.dart';
import '../../widgets/order_alarm_panel.dart';
import '../../widgets/order_actions.dart';
import '../offers/offers_screen.dart';
import '../../pos/pos_entry_button.dart';
import '../../owner/owner_screen.dart';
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

  /// A tapped phone notification: an order opens the Orders list with the
  /// order highlighted; anything else opens the notifications page.
  void _openNotification(NotificationTap tap) {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    Navigator.of(
      context,
    ).popUntil((route) => route.isFirst || route.settings.name == '/home');
    // A reminder to finish the store opens the screen to fix it.
    if (tap.type == 'profile_reminder') {
      switch (tap.target) {
        case 'menu':
          setState(() => _currentIndex = 1);
        case 'edit-profile':
          Navigator.of(context).pushNamed('/edit-profile');
        case 'opening-hours':
          Navigator.of(context).pushNamed('/opening-hours');
        default:
          setState(() => _currentIndex = 0);
      }
      return;
    }
    if (tap.isOrder) {
      setState(() => _currentIndex = 2);
      context.read<OrderProvider>().loadRestaurantOrders(user.id);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationsInboxScreen(userId: user.id),
        ),
      );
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
      },
      destinations: [
        ResponsiveNavDestination(
          icon: Icon(Icons.dashboard),
          label: AppStrings.translate(context, 'Dashboard'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.restaurant_menu),
          label: AppStrings.translate(context, 'Menu'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.receipt_long),
          label: AppStrings.translate(context, 'Orders'),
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
          if (context.watch<AuthProvider>().user case final user?)
            OrderAlarmPanel(restaurantId: user.id),
          if (context.watch<AuthProvider>().user case final user?)
            Positioned(
              width: 0,
              height: 0,
              child: MissedOrderReasonPrompt(restaurantId: user.id),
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<RestaurantProvider>().loadRestaurant(
          authProvider.user!.id,
        );
        context.read<OrderProvider>().loadRestaurantOrders(
          authProvider.user!.id,
        );
        context.read<MenuProvider>().loadMenuItems(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Restaurant Dashboard')),
        actions: [
          const OwnerEntryButton(),
          const PosEntryButton(),
          Consumer<RestaurantProvider>(
            builder: (context, restaurantProvider, child) {
              if (restaurantProvider.restaurant != null) {
                return Switch(
                  value: restaurantProvider.restaurant!.isOpen,
                  onChanged:
                      restaurantProvider.restaurant!.temporaryClosureUntil
                                  ?.isAfter(DateTime.now()) ==
                              true
                          ? null
                          : (value) => StoreHoursCard.setOpen(context, value),
                  // A server-enforced response suspension cannot be lifted early.
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
        RestaurantProvider,
        OrderProvider,
        MenuProvider
      >(
        builder: (
          context,
          authProvider,
          restaurantProvider,
          orderProvider,
          menuProvider,
          child,
        ) {
          if (restaurantProvider.isLoading || orderProvider.isLoading) {
            return LoadingWidget(message: _tr('Loading restaurant data...'));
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
              message: AppStrings.format(
                context,
                'Error loading orders: {error}',
                values: {'error': orderProvider.error!},
              ),
              onRetry: () {
                if (authProvider.user != null) {
                  orderProvider.loadRestaurantOrders(authProvider.user!.id);
                }
              },
            );
          }

          final restaurant = restaurantProvider.restaurant;
          if (restaurant == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    _tr('Restaurant not found'),
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // Check if restaurant needs setup
          if (restaurant.name.isEmpty ||
              restaurant.description.isEmpty ||
              restaurant.address.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.of(context).pushReplacementNamed('/restaurant-setup');
            });
            return LoadingWidget(message: _tr('Redirecting to setup...'));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // After the Snako team set up this store: review and confirm.
                AdminSetupReviewCard(
                  onReviewMenu: () => Navigator.of(context).pushNamed('/menu'),
                ),
                // Without a real map position, drivers, distances and
                // tracking all point to the wrong place.
                if (!MapsConfig.isInAlgeria(
                  restaurant.location.latitude,
                  restaurant.location.longitude,
                ))
                  Card(
                    color: SnakoColors.harissa.withValues(alpha: 0.12),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: const Icon(
                        Icons.wrong_location,
                        color: SnakoColors.harissa,
                      ),
                      title: Text(_tr('Set your shop on the map')),
                      subtitle: Text(
                        _tr(
                          'Drivers and customers cannot find your shop yet. Tap here and choose your address on Google Maps.',
                        ),
                      ),
                      onTap:
                          () =>
                              Navigator.of(context).pushNamed('/edit-profile'),
                    ),
                  ),
                StoreHoursCard(restaurant: restaurant),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer),
                    title: Text(_tr('Offers & store note')),
                    subtitle: Text(
                      _tr(
                        'Discounts for a time or open-ended, and a note to customers',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap:
                        () => OffersScreen.open(
                          context,
                          restaurantId: restaurant.id,
                          restaurantName: restaurant.name,
                        ),
                  ),
                ),
                if (restaurant.temporaryClosureUntil?.isAfter(DateTime.now()) ==
                    true)
                  Card(
                    color: SnakoColors.harissa.withValues(alpha: 0.12),
                    margin: const EdgeInsets.only(top: 12),
                    child: ListTile(
                      leading: const Icon(
                        Icons.lock_clock,
                        color: SnakoColors.harissa,
                      ),
                      title: Text(_tr('Store temporarily closed')),
                      subtitle: Text(
                        '${restaurant.temporaryClosureReason ?? 'Snako temporarily closed this store after missed order responses.'}\n'
                        '${_tr('Reopens after')}: ${restaurant.temporaryClosureUntil!.toLocal().toString().substring(0, 16)}',
                      ),
                    ),
                  ),
                const SizedBox(height: 16),

                // Simple Stats
                Text(
                  _tr('Overview'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: _tr('Total Orders'),
                        value: '${orderProvider.orders.length}',
                        icon: Icons.shopping_bag,
                        color: SnakoColors.harissa,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StatCard(
                        title: _tr('Menu Items'),
                        value: '${menuProvider.menuItems.length}',
                        icon: Icons.restaurant_menu,
                        color: SnakoColors.harissa,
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
                // Show all orders from provider (including rejected/unassigned)
                Builder(
                  builder: (context) {
                    // Get all orders, prioritizing unassigned (rejected) orders
                    final allOrders = orderProvider.visibleOrders;
                    final unassignedOrders =
                        allOrders.where((o) => o.driverId == null).toList();
                    final assignedOrders =
                        allOrders.where((o) => o.driverId != null).toList();
                    // Show unassigned first, then assigned
                    final sortedOrders =
                        [
                          ...unassignedOrders,
                          ...assignedOrders,
                        ].take(5).toList();

                    if (sortedOrders.isEmpty) {
                      return Card(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: EmptyStateWidget(
                            title: _tr('No orders yet'),
                            message: _tr(
                              'Orders will appear here when customers place them',
                            ),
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
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (order.driverId == null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SnakoColors.harissa.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _tr('No Driver'),
                                      style: TextStyle(
                                        color:
                                            Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  _tr(
                                    Formatters.formatOrderStatus(
                                      order.status.name,
                                    ),
                                  ),
                                  style: TextStyle(
                                    color: _getStatusColor(order.status),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              Navigator.of(
                                context,
                              ).pushNamed('/order-detail', arguments: order.id);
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
        return SnakoColors.harissa;
      case OrderStatus.confirmed:
        return SnakoColors.harissa;
      case OrderStatus.preparing:
        return SnakoColors.harissa;
      case OrderStatus.ready:
        return SnakoColors.mintTea;
      case OrderStatus.pickedup:
        return SnakoColors.mintTea;
      case OrderStatus.pickedUp:
        return SnakoColors.mintTea;
      case OrderStatus.delivered:
        return SnakoColors.mintTea;
      case OrderStatus.cancelled:
        return SnakoColors.harissa;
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
                          '• You can view hidden orders in the Orders tab',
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

/// Today's status, the weekly schedule and the emergency close button.
class StoreHoursCard extends StatelessWidget {
  final Restaurant restaurant;

  const StoreHoursCard({super.key, required this.restaurant});

  /// Closing asks for confirmation; it overrides the schedule until reopened.
  static Future<void> setOpen(BuildContext context, bool open) async {
    final provider = context.read<RestaurantProvider>();
    String tr(String text) => AppStrings.translate(context, text);
    if (!open) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: Text(tr('Close the store now?')),
              content: Text(
                tr(
                  'Customers will not be able to order until you reopen. Your opening hours are paused meanwhile.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(tr('Cancel')),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SnakoColors.harissa,
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(tr('Close now')),
                ),
              ],
            ),
      );
      if (confirmed != true) return;
    }
    try {
      await provider.setEmergencyClosed(!open);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Could not change the store status. Try again.')),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final theme = Theme.of(context);
    final hours = restaurant.openingHours;
    final scheduled = restaurant.scheduleEnabled && hours != null;
    final now = WeeklyHours.algeriaNow();
    final today = hours?.day(WeeklyHours.keyOf(now));

    String detail;
    if (restaurant.emergencyClosed) {
      detail = tr('Closed by you until you reopen');
    } else if (!scheduled) {
      detail = tr('Opening hours not set: you open and close by hand');
    } else if (restaurant.isOpen) {
      detail = AppStrings.format(
        context,
        'Open now, closes at {time}',
        values: {'time': today?.closed == false ? today!.close : '--:--'},
      );
    } else {
      final next = hours.nextOpening(now);
      String two(int v) => v.toString().padLeft(2, '0');
      detail =
          next == null
              ? tr('Closed all week')
              : AppStrings.format(
                context,
                'Closed now, opens {day} at {time}',
                values: {
                  'day':
                      next.day == now.day
                          ? tr('today')
                          : tr(WeeklyHours.dayNames[WeeklyHours.keyOf(next)]!),
                  'time': '${two(next.hour)}:${two(next.minute)}',
                },
              );
    }

    final color = restaurant.isOpen ? SnakoColors.mintTea : SnakoColors.harissa;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  restaurant.isOpen ? Icons.check_circle : Icons.cancel,
                  color: color,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        restaurant.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        restaurant.isOpen
                            ? tr('Open for orders')
                            : tr('Closed'),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(detail, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text(tr('Opening hours')),
                    onPressed:
                        () => Navigator.of(context).pushNamed('/opening-hours'),
                  ),
                ),
                const SizedBox(width: 8),
                if (restaurant.temporaryClosureUntil?.isAfter(DateTime.now()) !=
                    true)
                  Expanded(
                    child:
                        restaurant.emergencyClosed
                            ? FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: SnakoColors.mintTea,
                              ),
                              icon: const Icon(Icons.lock_open),
                              label: Text(tr('Reopen')),
                              onPressed: () => setOpen(context, true),
                            )
                            : FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: SnakoColors.harissa,
                              ),
                              icon: const Icon(Icons.block),
                              label: Text(tr('Emergency close')),
                              onPressed: () => setOpen(context, false),
                            ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
