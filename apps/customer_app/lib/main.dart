import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import 'firebase_options.dart';

import 'providers/auth_provider.dart';
import 'providers/restaurant_provider.dart';
import 'providers/order_provider.dart';
import 'providers/location_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/addresses_provider.dart';
import 'providers/payment_methods_provider.dart';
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
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase with error handling and timeout to prevent hanging
  try {
    // Add timeout to prevent infinite hanging
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        print('Firebase initialization timed out after 10 seconds');
        throw TimeoutException('Firebase initialization timeout');
      },
    );
    
    // Initialize notification service with timeout
    await LocalNotificationService.initialize().timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        print('Notification service initialization timed out');
      },
    );
    
    // Initialize Payment Service with timeout
    await BasicPaymentService.initialize().timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        print('Payment service initialization timed out');
      },
    );
  } catch (e) {
    print('Firebase initialization failed: $e');
    // Continue without Firebase for testing - don't crash the app
  }
  
  runApp(const FoodDeliveryApp());
}

class FoodDeliveryApp extends StatelessWidget {
  const FoodDeliveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => RestaurantProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => AddressesProvider()),
        ChangeNotifierProvider(create: (_) => PaymentMethodsProvider()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.orange,
          primaryColor: Colors.orange,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.orange,
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(
            centerTitle: true,
            elevation: 0,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppConstants.defaultBorderRadius),
              ),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppConstants.defaultBorderRadius),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        home: const SplashScreen(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/forgot-password': (context) => const ForgotPasswordScreen(),
          '/reset-password': (context) {
            final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
            return ResetPasswordScreen(
              email: args?['email'] ?? '',
              code: args?['code'] ?? '',
            );
          },
          '/home': (context) => const HomeScreen(),
          '/restaurants': (context) => const RestaurantListScreen(),
          '/restaurant-detail': (context) => const RestaurantDetailScreen(),
          '/food-detail': (context) {
            final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
            return FoodDetailScreen(
              menuItemId: args?['menuItemId'] ?? '',
              restaurantId: args?['restaurantId'] ?? '',
            );
          },
          '/cart': (context) => const CartScreen(),
          '/order-tracking': (context) {
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          return OrderTrackingScreen(
            orderId: args?['orderId'] ?? '',
          );
        },
          '/live-tracking': (context) {
          final orderId = ModalRoute.of(context)?.settings.arguments as String?;
          return LiveTrackingScreen(
            orderId: orderId ?? '',
          );
        },
          '/profile': (context) => const ProfileScreen(),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/order-history': (context) => const OrderHistoryScreen(),
          '/order-success': (context) {
            final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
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
            final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
            // Get default address if not provided
            final authProvider = Provider.of<AuthProvider>(context, listen: false);
            final addressesProvider = Provider.of<AddressesProvider>(context, listen: false);
            
            // Note: This route should ideally not be used directly
            // Payment screen should be navigated to with all required parameters
            // For now, provide defaults but this should be fixed in the calling code
            return EnhancedPaymentScreen(
              totalAmount: args?['totalAmount'] ?? 0.0,
              orderId: args?['orderId'] ?? '',
              deliveryAddress: args?['deliveryAddress'] ?? '',
              deliveryLocation: args?['deliveryLocation'] ?? firestore.GeoPoint(0, 0),
              customerName: args?['customerName'] ?? authProvider.user?.name ?? '',
              customerPhone: args?['customerPhone'] ?? authProvider.user?.phone ?? '',
              customerEmail: args?['customerEmail'] ?? authProvider.user?.email ?? '',
              onPaymentSuccess: args?['onPaymentSuccess'] ?? () {},
              onPaymentFailure: args?['onPaymentFailure'] ?? () {},
            );
          },
          '/payment-methods': (context) => const PaymentMethodsScreen(),
          '/add-payment-method': (context) => const AddPaymentMethodScreen(),
        },
      ),
    );
  }
}