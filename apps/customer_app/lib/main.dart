import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';

import 'providers/auth_provider.dart';
import 'providers/restaurant_provider.dart';
import 'providers/order_provider.dart';
import 'providers/location_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/addresses_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/restaurant/restaurant_list_screen.dart';
import 'screens/restaurant/restaurant_detail_screen.dart';
import 'screens/food/food_detail_screen.dart';
import 'screens/order/cart_screen.dart';
import 'screens/order/order_tracking_screen.dart';
import 'screens/order/live_tracking_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/order_history_screen.dart';
import 'screens/order/order_success_screen.dart';
import 'screens/profile/favorites_screen.dart';
import 'screens/profile/addresses_screen.dart';
import 'screens/profile/payment_methods_screen.dart';
import 'screens/profile/notifications_screen.dart';
import 'screens/profile/help_support_screen.dart';
import 'screens/profile/about_screen.dart';
import 'screens/payment/enhanced_payment_screen.dart';
import 'screens/payment/add_payment_method_screen.dart';
import 'screens/share/shared_landing_screen.dart';
import 'services/notification_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Customers see prices with the Algerian dinar symbol instead of "DZD".
  Formatters.currencySymbol = Formatters.dinarSymbol;
  await AppLocaleSettings.initialize();

  // Initialize Firebase with error handling and timeout to prevent hanging
  try {
    // Add timeout to prevent infinite hanging
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        debugPrint('Firebase initialization timed out after 10 seconds');
        throw TimeoutException('Firebase initialization timeout');
      },
    );
    await connectFirebaseEmulatorIfEnabled();

    // Initialize notification service with timeout
    await LocalNotificationService.initialize().timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        debugPrint('Notification service initialization timed out');
      },
    );
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
    // Continue without Firebase for testing - don't crash the app
  }

  runApp(const FoodDeliveryApp());
}

class FoodDeliveryApp extends StatelessWidget {
  const FoodDeliveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleSettings.locale,
      builder:
          (context, locale, _) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => RestaurantProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
              ChangeNotifierProvider(create: (_) => LocationProvider()),
              ChangeNotifierProvider(create: (_) => NotificationProvider()),
              ChangeNotifierProvider(create: (_) => FavoritesProvider()),
              ChangeNotifierProvider(create: (_) => AddressesProvider()),
            ],
            child: MaterialApp(
              locale: locale,
              supportedLocales: AppLocaleSettings.supportedLocales,
              localizationsDelegates: AppLocaleSettings.localizationsDelegates,
              title: AppConstants.appName,
              debugShowCheckedModeBanner: false,
              theme: SnakoTheme.light(),
              darkTheme: SnakoTheme.dark(),
              themeMode: ThemeMode.system,
              home: LanguageSelectionScreen(
                homeBuilder: (_) => const SplashScreen(),
              ),
              // Always start at the splash screen, which sends the user to the
              // right page (and to a link the app was opened with). Restoring
              // #/home directly would leave a back arrow to the splash screen.
              onGenerateInitialRoutes:
                  (_) => [
                    MaterialPageRoute<void>(
                      builder:
                          (_) => LanguageSelectionScreen(
                            homeBuilder: (_) => const SplashScreen(),
                          ),
                    ),
                  ],
              builder:
                  (context, child) =>
                      IosVideoPrompt(child: ResponsiveAppFrame(child: child)),
              onGenerateRoute: (settings) {
                final uri = Uri.tryParse(settings.name ?? '');
                if (uri?.path == '/register') {
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => _guestOnly(const RegisterScreen()),
                  );
                }
                if (uri?.path != '/share' && uri?.path != '/share-view') {
                  return null;
                }

                final destination = ShareLinks.contentDestination(uri!);
                if (destination == null) {
                  return MaterialPageRoute<void>(
                    builder:
                        (_) =>
                            const ResponsivePage(child: RestaurantListScreen()),
                  );
                }

                return MaterialPageRoute<void>(
                  settings: settings,
                  builder:
                      (_) => ResponsivePage(
                        child: SharedLandingScreen(destination: destination),
                      ),
                );
              },
              routes: responsiveRoutes(
                {
                  '/login': (context) => _guestOnly(const LoginScreen()),
                  '/register': (context) => _guestOnly(const RegisterScreen()),
                  '/forgot-password': (context) => const ForgotPasswordScreen(),
                  '/reset-password': (context) {
                    final args =
                        ModalRoute.of(context)?.settings.arguments
                            as Map<String, dynamic>?;
                    return ResetPasswordScreen(
                      email: args?['email'] ?? '',
                      code: args?['code'] ?? '',
                    );
                  },
                  '/complete-profile':
                      (context) => _completeProfileScreen(context),
                  '/required-permissions':
                      (context) => _requiredPermissionsScreen(context),
                  '/home':
                      (context) => _requireCompleteProfile(const HomeScreen()),
                  '/restaurants': (context) => const RestaurantListScreen(),
                  '/restaurant-detail':
                      (context) => const RestaurantDetailScreen(),
                  '/food-detail': (context) {
                    final args =
                        ModalRoute.of(context)?.settings.arguments
                            as Map<String, dynamic>?;
                    return FoodDetailScreen(
                      menuItemId: args?['menuItemId'] ?? '',
                      restaurantId: args?['restaurantId'] ?? '',
                    );
                  },
                  '/cart': (context) => const CartScreen(),
                  '/order-tracking': (context) {
                    final args =
                        ModalRoute.of(context)?.settings.arguments
                            as Map<String, dynamic>?;
                    return OrderTrackingScreen(orderId: args?['orderId'] ?? '');
                  },
                  '/live-tracking': (context) {
                    final orderId =
                        ModalRoute.of(context)?.settings.arguments as String?;
                    return LiveTrackingScreen(orderId: orderId ?? '');
                  },
                  '/profile': (context) => const ProfileScreen(),
                  '/edit-profile': (context) => const EditProfileScreen(),
                  '/order-history': (context) => const OrderHistoryScreen(),
                  '/order-success': (context) {
                    final args =
                        ModalRoute.of(context)?.settings.arguments
                            as Map<String, dynamic>?;
                    return OrderSuccessScreen(
                      orderIds: args?['orderIds'] ?? [],
                      totalAmount: args?['totalAmount'] ?? 0.0,
                    );
                  },
                  '/favorites': (context) => const FavoritesScreen(),
                  '/addresses': (context) => const AddressesScreen(),
                  '/notifications': (context) => const NotificationsScreen(),
                  '/help-support': (context) => const HelpSupportScreen(),
                  '/about': (context) => const AboutScreen(),
                  '/payment': (context) {
                    final args =
                        ModalRoute.of(context)?.settings.arguments
                            as Map<String, dynamic>?;
                    // Get default address if not provided
                    final authProvider = Provider.of<AuthProvider>(
                      context,
                      listen: false,
                    );
                    // Note: This route should ideally not be used directly
                    // Payment screen should be navigated to with all required parameters
                    // For now, provide defaults but this should be fixed in the calling code
                    return EnhancedPaymentScreen(
                      totalAmount: args?['totalAmount'] ?? 0.0,
                      orderId: args?['orderId'] ?? '',
                      deliveryAddress: args?['deliveryAddress'] ?? '',
                      deliveryLocation:
                          args?['deliveryLocation'] ?? firestore.GeoPoint(0, 0),
                      customerName:
                          args?['customerName'] ??
                          authProvider.user?.name ??
                          '',
                      customerPhone:
                          args?['customerPhone'] ??
                          authProvider.user?.phone ??
                          '',
                      customerEmail:
                          args?['customerEmail'] ??
                          authProvider.user?.email ??
                          '',
                      onPaymentSuccess: args?['onPaymentSuccess'] ?? (_) {},
                      onPaymentFailure: args?['onPaymentFailure'] ?? () {},
                    );
                  },
                  '/payment-methods': (context) => const PaymentMethodsScreen(),
                  '/add-payment-method':
                      (context) => const AddPaymentMethodScreen(),
                },
                widths: const {
                  '/login': PageWidth.form,
                  '/register': PageWidth.form,
                  '/forgot-password': PageWidth.form,
                  '/reset-password': PageWidth.form,
                  '/edit-profile': PageWidth.form,
                  '/order-success': PageWidth.form,
                  '/add-payment-method': PageWidth.form,
                  '/payment': PageWidth.form,
                  '/payment-methods': PageWidth.form,
                  '/addresses': PageWidth.form,
                  '/about': PageWidth.form,
                  '/complete-profile': PageWidth.form,
                  '/home': PageWidth.full,
                  '/live-tracking': PageWidth.full,
                  '/order-tracking': PageWidth.full,
                },
              ),
            ),
          ),
    );
  }

  // Sends a user who is already signed in (for example, a restored session)
  // from the login and register pages to where they belong.
  Widget _guestOnly(Widget child) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        if (authProvider.user != null && !authProvider.isLoading) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
              return;
            }
            Navigator.of(context).pushNamedAndRemoveUntil(
              authProvider.needsProfileCompletion
                  ? '/complete-profile'
                  : authProvider.needsPermissionSetup
                  ? '/required-permissions'
                  : '/home',
              (route) => false,
            );
          });
        }
        return child;
      },
    );
  }

  Widget _requireCompleteProfile(Widget child) {
    return AppUpdateGate(
      app: 'customer',
      child: Consumer<AuthProvider>(
        builder:
            (context, authProvider, _) =>
                authProvider.needsProfileCompletion
                    ? _completeProfileScreen(context)
                    : authProvider.needsPermissionSetup
                    ? _requiredPermissionsScreen(context)
                    : authProvider.user == null
                    ? child
                    : DevicePermissionGuard(
                      userId: authProvider.user!.id,
                      child: child,
                    ),
      ),
    );
  }

  Widget _requiredPermissionsScreen(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.user?.id;
    if (userId == null) return const LoginScreen();
    return RequiredPermissionsSetupScreen(
      userId: userId,
      onCompleted: () async {
        await authProvider.refreshUser();
        if (context.mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
        }
      },
      onSignOut: () async {
        await authProvider.signOut();
        if (context.mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
        }
      },
    );
  }

  Widget _completeProfileScreen(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    return CompleteProfileScreen(
      initialName: authProvider.user?.name ?? '',
      onSubmit: authProvider.completeProfile,
      onCompleted:
          () => Navigator.of(
            context,
          ).pushNamedAndRemoveUntil('/home', (route) => false),
      onSignOut: () async {
        await authProvider.signOut();
        if (context.mounted) {
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil('/login', (route) => false);
        }
      },
    );
  }
}
