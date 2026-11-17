import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import 'providers/auth_provider.dart';
import 'providers/driver_provider.dart';
import 'providers/order_provider.dart';
import 'providers/location_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/pending_approval_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/orders/available_orders_screen.dart';
import 'screens/orders/my_orders_screen.dart';
import 'screens/orders/order_detail_screen.dart';
import 'screens/navigation/navigation_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/earnings_screen.dart';
import 'screens/profile/vehicle_settings_screen.dart';
import 'screens/profile/work_hours_screen.dart';
import 'screens/profile/help_support_screen.dart';
import 'firebase_options.dart';
import 'screens/orders/outside_deliveries_screen.dart';
import 'shared_preferences_registration_stub.dart'
    if (dart.library.js_interop) 'shared_preferences_registration_web.dart'
    as preferences_registration;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    preferences_registration.registerSharedPreferencesWeb();
  }
  await AppLocaleSettings.initialize();

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await connectFirebaseEmulatorIfEnabled();
    // NOTE: BackgroundTrackingService initialization is deferred until after login
    // to prevent system crashes and resource issues on app startup
    // It will be initialized when the driver logs in and starts tracking
    debugPrint('Firebase initialized successfully');
  } catch (error) {
    debugPrint('Firebase initialization failed: $error');
    // Continue without Firebase for testing
  }

  runApp(const DriverApp());
}

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleSettings.locale,
      builder:
          (context, locale, _) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => DriverProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
              ChangeNotifierProvider(create: (_) => LocationProvider()),
            ],
            child: MaterialApp(
              locale: locale,
              supportedLocales: AppLocaleSettings.supportedLocales,
              localizationsDelegates: AppLocaleSettings.localizationsDelegates,
              title: 'Snako Driver',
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
                if (uri != null && uri.path == '/register') {
                  final referralCode = uri.queryParameters['ref'];
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder:
                        (_) => _guestOnly(
                          _driverTutorial(
                            RegisterScreen(referralCode: referralCode),
                          ),
                        ),
                  );
                }
                return null;
              },
              routes: responsiveRoutes(
                {
                  '/login':
                      (context) =>
                          _guestOnly(_driverTutorial(const LoginScreen())),
                  '/register':
                      (context) =>
                          _guestOnly(_driverTutorial(const RegisterScreen())),
                  '/forgot-password': (context) => const ForgotPasswordScreen(),
                  '/pending-approval':
                      (context) => _requireCompleteProfile(
                        const PendingApprovalScreen(),
                      ),
                  '/complete-profile':
                      (context) => _completeProfileScreen(context),
                  '/required-permissions':
                      (context) => _requiredPermissionsScreen(context),
                  '/home': (context) => _approvedOnly(const HomeScreen()),
                  '/available-orders':
                      (context) => _approvedOnly(const AvailableOrdersScreen()),
                  '/my-orders':
                      (context) => _approvedOnly(const MyOrdersScreen()),
                  '/order-detail':
                      (context) => _approvedOnly(const OrderDetailScreen()),
                  '/navigation':
                      (context) => _approvedOnly(
                        NavigationScreen(
                          orderId:
                              ModalRoute.of(context)?.settings.arguments
                                  as String,
                        ),
                      ),
                  '/profile': (context) => _approvedOnly(const ProfileScreen()),
                  '/edit-profile':
                      (context) => _approvedOnly(const EditProfileScreen()),
                  '/outside-deliveries':
                      (context) =>
                          _approvedOnly(const OutsideDeliveriesScreen()),
                  '/earnings':
                      (context) => _approvedOnly(const EarningsScreen()),
                  '/vehicle-settings':
                      (context) => _approvedOnly(const VehicleSettingsScreen()),
                  '/work-hours':
                      (context) => _approvedOnly(const WorkHoursScreen()),
                  '/help-support':
                      (context) => _approvedOnly(const HelpSupportScreen()),
                },
                widths: const {
                  '/login': PageWidth.form,
                  '/register': PageWidth.form,
                  '/forgot-password': PageWidth.form,
                  '/pending-approval': PageWidth.form,
                  '/edit-profile': PageWidth.form,
                  '/vehicle-settings': PageWidth.form,
                  '/work-hours': PageWidth.form,
                  '/complete-profile': PageWidth.form,
                  '/home': PageWidth.full,
                  '/navigation': PageWidth.full,
                },
              ),
            ),
          ),
    );
  }

  Widget _approvedOnly(Widget child) {
    return _requireCompleteProfile(
      Consumer<AuthProvider>(
        builder:
            (context, authProvider, _) =>
                authProvider.isApproved ? child : const PendingApprovalScreen(),
      ),
    );
  }

  // Sends a user who is already signed in (for example, a restored session)
  // from the login and register pages to where they belong.
  /// The first time login or sign-up opens on a device, offers the video
  /// that shows how to register as a driver.
  Widget _driverTutorial(Widget child) => VideoTutorialPrompt(
    title: 'Welcome to Snako Driver',
    message:
        'Watch this short video to see how to register as a Snako driver step by step.',
    url: SnakoVideos.driverRegistration,
    shownKey: 'snako.driverTutorialShown',
    child: child,
  );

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
                  : authProvider.isApproved
                  ? '/home'
                  : '/pending-approval',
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
      app: 'driver',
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
          Navigator.of(context).pushNamedAndRemoveUntil(
            authProvider.isApproved ? '/home' : '/pending-approval',
            (_) => false,
          );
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
      initialPhone: authProvider.user?.phone ?? '',
      initialVehicleType: authProvider.user?.vehicleType ?? '',
      initialLicenseNumber: authProvider.user?.licenseNumber ?? '',
      requireVehicleDetails: true,
      onSubmit: authProvider.completeProfile,
      onCompleted:
          () => Navigator.of(context).pushNamedAndRemoveUntil(
            authProvider.isApproved ? '/home' : '/pending-approval',
            (route) => false,
          ),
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
