import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/driver_provider.dart';
import 'work_hours_screen.dart' show WorkModeText;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<DriverProvider>().loadDriver(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Profile')),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _showLogoutDialog,
          ),
        ],
      ),
      body: Consumer2<AuthProvider, DriverProvider>(
        builder: (context, authProvider, driverProvider, child) {
          if (driverProvider.isLoading) {
            return LoadingWidget(
              message: AppStrings.translate(context, 'Loading profile...'),
            );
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

          final user = authProvider.user;
          final driver = driverProvider.driver;

          if (user == null) {
            return Center(
              child: Text(AppStrings.translate(context, 'User not found')),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Profile Header
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        NetworkAvatar(
                          url: driver?.profileImageUrl,
                          radius: 50,
                          backgroundColor: SnakoColors.harissa,
                          fallback: Text(
                            user.name.isNotEmpty
                                ? user.name[0].toUpperCase()
                                : 'D',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          user.name,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          user.email,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: SnakoColors.harissa,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            AppStrings.translate(context, 'Delivery Driver'),
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // My score and what stores and customers say (anonymous).
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.translate(context, 'My rating'),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        RatingBadge(
                          role: RatingRole.driver,
                          targetId: user.id,
                          showTags: true,
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            AppStrings.translate(context, 'Reviews'),
                          ),
                          children: [
                            ReviewsList(
                              role: RatingRole.driver,
                              targetId: user.id,
                              canReport: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                AffiliateProgramCard(userId: user.id, onShare: _showShareApps),
                const SizedBox(height: 16),

                // Driver Information
                if (driver != null) ...[
                  Text(
                    AppStrings.translate(context, 'Driver Information'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _buildInfoRow('Name', driver.name),
                          _buildInfoRow(
                            'Email',
                            driver.email ?? 'Not provided',
                          ),
                          _buildInfoRow(
                            'Phone',
                            driver.phone ?? 'Not provided',
                          ),
                          _buildInfoRow(
                            'Vehicle Type',
                            driver.vehicleType ?? 'Not provided',
                          ),
                          _buildInfoRow(
                            'License Number',
                            driver.licenseNumber ?? 'Not provided',
                          ),
                          _buildInfoRow(
                            'Status',
                            _getStatusText(driver.status),
                          ),
                          _buildInfoRow(
                            'Member Since',
                            Formatters.formatDate(driver.createdAt),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Account Information
                Text(
                  AppStrings.translate(context, 'Account Information'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _buildInfoRow('Name', user.name),
                        _buildInfoRow('Email', user.email),
                        _buildInfoRow('Phone', user.phone),
                        _buildInfoRow(
                          'Member Since',
                          Formatters.formatDate(user.createdAt),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Actions
                Text(
                  AppStrings.translate(context, 'Actions'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      const LanguageSettingsTile(),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.share_outlined),
                        title: Text(
                          AppStrings.translate(context, 'Share Snako'),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: _showShareApps,
                      ),
                      if (driver != null) ...[
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: Text(
                            AppStrings.translate(context, 'Share profile'),
                          ),
                          subtitle: Text(driver.name),
                          trailing: IconButton(
                            tooltip: AppStrings.translate(context, 'Copy link'),
                            icon: const Icon(Icons.copy_outlined),
                            onPressed: () => _copyDriverLink(driver.id),
                          ),
                          onTap: () => _shareDriver(driver.id, driver.name),
                        ),
                      ],
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.edit),
                        title: Text(
                          AppStrings.translate(context, 'Edit Profile'),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/edit-profile');
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.directions_car),
                        title: Text(
                          AppStrings.translate(context, 'Vehicle Settings'),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/vehicle-settings');
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.schedule),
                        title: Text(
                          AppStrings.translate(context, 'Work mode & hours'),
                        ),
                        subtitle:
                            driver == null
                                ? null
                                : Text(WorkModeText.describe(context, driver)),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/work-hours');
                        },
                      ),
                      // Outside deliveries moved to the dashboard.
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.analytics),
                        title: Text(AppStrings.translate(context, 'Earnings')),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/earnings');
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.help),
                        title: Text(
                          AppStrings.translate(context, 'Help & Support'),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/help-support');
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                const NotificationPermissionTile(),
                SystemNotificationsCard(userId: user.id),
                const SizedBox(height: 12),
                // Change or set the password.
                const AccountSecurityCard(),
                const SizedBox(height: 12),
                const AccountDeletionTile(),

                // Logout Button
                CustomButton(
                  text: AppStrings.translate(context, 'Sign Out'),
                  onPressed: _showLogoutDialog,
                  isFullWidth: true,
                  backgroundColor: SnakoColors.harissa,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '${AppStrings.translate(context, label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty
                  ? value
                  : AppStrings.translate(context, 'Not provided'),
              style: TextStyle(color: value.isEmpty ? Colors.grey[600] : null),
            ),
          ),
        ],
      ),
    );
  }

  String _getStatusText(DriverStatus status) {
    final text = switch (status) {
      DriverStatus.offline => 'Offline',
      DriverStatus.available => 'Available',
      DriverStatus.busy => 'Busy',
      DriverStatus.onDelivery => 'On Delivery',
    };
    return AppStrings.translate(context, text);
  }

  Future<void> _showShareApps() async {
    final target = await ShareAppsSheet.show(
      context,
      userId: FirebaseAuth.instance.currentUser?.uid,
    );
    if (target == null || !mounted) return;

    try {
      final userId = context.read<AuthProvider>().user?.id;
      final member =
          userId == null || target == ShareAppTarget.customer
              ? null
              : await AffiliateProgramService().getMember(userId);
      if (!mounted) return;
      final link = ShareLinks.app(target, referralCode: member?.referralCode);
      await ShareLinkService.share(
        context: context,
        link: link,
        message: AppStrings.translate(context, 'Join Snako'),
        subject: AppStrings.translate(context, 'Share Snako'),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not share link: {error}',
              values: {'error': error.toString()},
            ),
          ),
        ),
      );
    }
  }

  Future<void> _shareDriver(String driverId, String name) async {
    final link = ShareLinks.driver(driverId);
    final message = AppStrings.format(
      context,
      'View {name} on Snako',
      values: {'name': name},
    );
    final subject = AppStrings.translate(context, 'Share profile');
    try {
      await PublicShareProfileService().refreshMyProfile();
      if (!mounted) return;
      await ShareLinkService.share(
        context: context,
        link: link,
        message: message,
        subject: subject,
      );
    } catch (error) {
      _showShareError(error);
    }
  }

  Future<void> _copyDriverLink(String driverId) async {
    try {
      await PublicShareProfileService().refreshMyProfile();
      final copied = await ShareLinkService.copy(
        ShareLinks.driver(driverId),
        context: context,
      );
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.translate(context, 'Link copied'))),
      );
    } catch (error) {
      _showShareError(error);
    }
  }

  void _showShareError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.format(
            context,
            'Could not share link: {error}',
            values: {'error': error.toString()},
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Sign Out')),
            content: Text(
              AppStrings.translate(
                context,
                'Are you sure you want to sign out?',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  final authProvider = context.read<AuthProvider>();
                  authProvider.signOut();
                  Navigator.of(context).pushReplacementNamed('/login');
                },
                child: Text(
                  AppStrings.translate(context, 'Sign Out'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
    );
  }
}
