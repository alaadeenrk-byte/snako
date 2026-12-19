import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart'
    show DeviceNotificationService, NotificationTap, NotificationTapRouter;
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/addresses_provider.dart';
import '../restaurant/restaurant_list_screen.dart';
import '../order/cart_screen.dart';
import '../order/my_orders_tab.dart';
import '../profile/profile_screen.dart';
import 'home_tab.dart';
import '../../services/guest_checkout.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Tab to open next time the home screen starts (3 = My orders).
  static int startTab = 0;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = HomeScreen.startTab;
  bool _initialized = false;

  final List<Widget> _screens = [
    const HomeTab(),
    const RestaurantListScreen(),
    const CartScreen(),
    const MyOrdersTab(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    HomeScreen.startTab = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeData();
      // A guest: let Snako send sign-up reminders to this device.
      if (context.read<AuthProvider>().user == null) {
        DeviceNotificationService.registerGuestDevice('customer');
      }
      // Back from signing in at checkout: show the cart again.
      if (GuestCheckout.returnToCart &&
          context.read<AuthProvider>().user != null) {
        GuestCheckout.returnToCart = false;
        setState(() => _currentIndex = 2);
      }
    });
  }

  Future<void> _initializeData() async {
    if (_initialized) return;

    final authProvider = context.read<AuthProvider>();
    final orderProvider = context.read<OrderProvider>();
    final addressesProvider = context.read<AddressesProvider>();

    if (authProvider.user != null) {
      // Load cart from local storage
      await orderProvider.loadCart();

      // Load addresses
      if (addressesProvider.addresses.isEmpty) {
        await addressesProvider.loadAddresses(authProvider.user!.id);
      }
    }

    _initialized = true;
  }

  /// A tapped phone notification: an order opens its follow-up page,
  /// anything else opens the notifications page with it highlighted.
  void _openNotification(NotificationTap tap) {
    // A reminder to finish the account opens the screen to fix it.
    // A store offer opens that store's page.
    if (tap.type == 'offer' && tap.restaurantId != null) {
      Navigator.of(
        context,
      ).pushNamed('/restaurant-detail', arguments: tap.restaurantId);
      return;
    }
    if (tap.type == 'profile_reminder') {
      switch (tap.target) {
        case 'addresses':
          Navigator.of(context).pushNamed('/addresses');
        case 'restaurants':
          setState(() => _currentIndex = 1);
        case 'edit-profile':
          Navigator.of(context).pushNamed('/edit-profile');
        default:
          setState(() => _currentIndex = 0);
      }
      return;
    }
    if (tap.isOrder) {
      // Orders are followed in the My orders tab, live map included.
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() => _currentIndex = 3);
    } else {
      Navigator.of(context).pushNamed('/notifications');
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
          icon: const Icon(Icons.home),
          label: AppStrings.translate(context, 'Home'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.restaurant),
          label: AppStrings.translate(context, 'Restaurants'),
        ),
        ResponsiveNavDestination(
          icon: Consumer<OrderProvider>(
            builder: (context, orderProvider, child) {
              if (orderProvider.cartItemCount > 0) {
                return Stack(
                  children: [
                    const Icon(Icons.shopping_cart),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: SnakoColors.harissa,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '${orderProvider.cartItemCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                );
              }
              return const Icon(Icons.shopping_cart);
            },
          ),
          label: AppStrings.translate(context, 'Cart'),
        ),
        ResponsiveNavDestination(
          icon: const Icon(Icons.receipt_long),
          label: AppStrings.translate(context, 'My orders'),
        ),
        ResponsiveNavDestination(
          icon: Icon(Icons.person),
          label: AppStrings.translate(context, 'Profile'),
        ),
      ],
      body: Column(
        children: [
          // Guests can browse; this reminds them to sign in.
          if (context.watch<AuthProvider>().user == null)
            const GuestSignInBanner(),
          Expanded(
            child: Stack(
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
          ),
        ],
      ),
    );
  }
}
