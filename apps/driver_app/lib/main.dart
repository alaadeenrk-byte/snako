import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
// import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'firebase_options.dart';
import 'services/background_tracking_service.dart';

import 'providers/auth_provider.dart';
import 'providers/driver_provider.dart';
import 'providers/order_provider.dart';
import 'providers/location_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/orders/available_orders_screen.dart';
import 'screens/orders/my_orders_screen.dart';
import 'screens/orders/order_detail_screen.dart';
import 'screens/navigation/navigation_screen.dart';
import 'screens/navigation/navigation_screen_test.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/earnings_screen.dart';
import 'screens/profile/vehicle_settings_screen.dart';
import 'screens/profile/help_support_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // NOTE: BackgroundTrackingService initialization is deferred until after login
    // to prevent system crashes and resource issues on app startup
    // It will be initialized when the driver logs in and starts tracking
    print('Firebase initialized successfully');
  } catch (e) {
    print('Firebase initialization failed: $e');
    // Continue without Firebase for testing
  }

  runApp(const DriverApp());
}

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DriverProvider()),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
      ],
      child: MaterialApp(
        title: 'Driver App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.blue,
          primaryColor: Colors.blue,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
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
          '/home': (context) => const HomeScreen(),
          '/available-orders': (context) => const AvailableOrdersScreen(),
          '/my-orders': (context) => const MyOrdersScreen(),
          '/order-detail': (context) => const OrderDetailScreen(),
          '/navigation': (context) => NavigationScreen(
            orderId: ModalRoute.of(context)?.settings.arguments as String,
          ),
          '/profile': (context) => const ProfileScreen(),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/earnings': (context) => const EarningsScreen(),
          '/vehicle-settings': (context) => const VehicleSettingsScreen(),
          '/help-support': (context) => const HelpSupportScreen(),
        },
      ),
    );
  }
}