import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import 'providers/auth_provider.dart';
import 'providers/restaurant_provider.dart';
import 'providers/menu_provider.dart';
import 'providers/order_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/pending_approval_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/menu/menu_screen.dart';
import 'screens/menu/add_menu_item_screen.dart';
import 'screens/orders/simplified_order_management.dart';
import 'screens/orders/order_detail_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/profile/analytics_screen.dart';
import 'screens/profile/help_support_screen.dart';
import 'screens/setup/restaurant_setup_screen.dart';
import 'firebase_options.dart';
import 'screens/profile/opening_hours_screen.dart';
import 'widgets/partner_tutorial_prompt.dart';
import 'pos/pos_screen.dart';
import 'owner/owner_screen.dart';
import 'widgets/admin_setup.dart';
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
    // Knows when an admin is setting up this store from the admin panel.
    AdminSession.watch();
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
    // Continue without Firebase for testing
  }

  runApp(const RestaurantApp());
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleSettings.locale,
      builder:
          (context, locale, _) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider()),
              ChangeNotifierProvider(create: (_) => RestaurantProvider()),
              ChangeNotifierProvider(create: (_) => MenuProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
            ],
            child: MaterialApp(
              navigatorKey: adminNavigatorKey,
              locale: locale,
              supportedLocales: AppLocaleSettings.supportedLocales,
              localizationsDelegates: AppLocaleSettings.localizationsDelegates,
              title: 'Snako Partner',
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
                  (context, child) => AdminSessionBanner(
                    child: IosVideoPrompt(
                      child: ResponsiveAppFrame(child: child),
                    ),
                  ),
              onGenerateRoute: (settings) {
                final uri = Uri.tryParse(settings.name ?? '');
                // The admin panel's "Set up store" link (one-time sign-in).
                if (uri != null && uri.path == '/admin-session') {
                  return MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/admin-session'),
                    builder:
                        (_) => AdminSessionScreen(
                          token: uri.queryParameters['token'] ?? '',
                        ),
                  );
                }
                if (uri != null && uri.path == '/register') {
                  final referralCode = uri.queryParameters['ref'];
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder:
                        (_) => _guestOnly(
                          PartnerTutorialPrompt(
                            child: RegisterScreen(referralCode: referralCode),
                          ),
                        ),
                  );
                }
                return null;
              },
              routes: responsiveRoutes(
                {
                  '/login':
                      (context) => _guestOnly(
                        const PartnerTutorialPrompt(child: LoginScreen()),
                      ),
                  '/register':
                      (context) => _guestOnly(
                        const PartnerTutorialPrompt(child: RegisterScreen()),
                      ),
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
                  '/menu': (context) => _approvedOnly(const MenuScreen()),
                  '/add-menu-item':
                      (context) => _approvedOnly(const AddMenuItemScreen()),
                  '/orders':
                      (context) =>
                          _approvedOnly(const SimplifiedOrderManagement()),
                  '/order-detail':
                      (context) => _approvedOnly(const OrderDetailScreen()),
                  '/profile': (context) => _approvedOnly(const ProfileScreen()),
                  '/opening-hours':
                      (context) => _approvedOnly(const OpeningHoursScreen()),
                  '/edit-profile':
                      (context) => _approvedOnly(const EditProfileScreen()),
                  '/analytics':
                      (context) => _approvedOnly(const AnalyticsScreen()),
                  '/help':
                      (context) => _approvedOnly(const HelpSupportScreen()),
                  '/restaurant-setup':
                      (context) => _approvedOnly(const RestaurantSetupScreen()),
                  '/pos': (context) => _approvedOnly(const PosScreen()),
                  '/owner': (context) => _approvedOnly(const OwnerScreen()),
                },
                widths: const {
                  '/login': PageWidth.form,
                  '/register': PageWidth.form,
                  '/forgot-password': PageWidth.form,
                  '/pending-approval': PageWidth.form,
                  '/edit-profile': PageWidth.form,
                  '/add-menu-item': PageWidth.form,
                  '/restaurant-setup': PageWidth.form,
                  '/complete-profile': PageWidth.form,
                  '/home': PageWidth.full,
                  '/pos': PageWidth.full,
                  '/owner': PageWidth.full,
                },
              ),
            ),
          ),
    );
  }

  Widget _approvedOnly(Widget child) {
    return _requireCompleteProfile(
      // An admin setting up the store works on it even while the account is
      // pending or blocked; the partner still sees the approval screen.
      ValueListenableBuilder<String?>(
        valueListenable: AdminSession.admin,
        builder:
            (context, admin, _) => Consumer<AuthProvider>(
              builder:
                  (context, authProvider, _) =>
                      authProvider.isApproved || admin != null
                          ? child
                          : const PendingApprovalScreen(),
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
                  : authProvider.needsPermissionSetup && !AdminSession.active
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
      app: 'partner',
      // Rebuilt when an admin session starts: an admin needs no permissions.
      child: ValueListenableBuilder<String?>(
        valueListenable: AdminSession.admin,
        builder:
            (context, admin, _) => Consumer<AuthProvider>(
              builder:
                  (context, authProvider, _) =>
                      authProvider.needsProfileCompletion
                          ? _completeProfileScreen(context)
                          : authProvider.needsPermissionSetup && admin == null
                          ? _requiredPermissionsScreen(context)
                          : authProvider.user == null
                          ? child
                          : DevicePermissionGuard(
                            userId: authProvider.user!.id,
                            child: child,
                          ),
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
      nameLabel: 'Restaurant Name',
      nameIcon: Icons.restaurant,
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
