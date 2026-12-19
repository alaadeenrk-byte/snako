import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../home/home_screen.dart' show StoreHoursCard;
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import 'analytics_screen.dart';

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
        context.read<RestaurantProvider>().loadRestaurant(
          authProvider.user!.id,
        );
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
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.of(context).pushNamed('/edit-profile');
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _showLogoutDialog,
          ),
        ],
      ),
      body: Consumer2<AuthProvider, RestaurantProvider>(
        builder: (context, authProvider, restaurantProvider, child) {
          if (restaurantProvider.isLoading) {
            return LoadingWidget(
              message: AppStrings.translate(context, 'Loading profile...'),
            );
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

          final user = authProvider.user;
          final restaurant = restaurantProvider.restaurant;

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
                          url: restaurant?.imageUrl,
                          radius: 50,
                          backgroundColor: SnakoColors.harissa,
                          fallback: Text(
                            restaurant?.name.isNotEmpty == true
                                ? restaurant!.name[0].toUpperCase()
                                : user.name.isNotEmpty
                                ? user.name[0].toUpperCase()
                                : 'R',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          restaurant?.name.isNotEmpty == true
                              ? restaurant!.name
                              : user.name,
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
                            AppStrings.translate(context, 'Restaurant Owner'),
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

                // Restaurant Information
                if (restaurant != null) ...[
                  Text(
                    AppStrings.translate(context, 'Restaurant Information'),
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
                          _buildInfoRow('Restaurant Name', restaurant.name),
                          _buildInfoRow('Description', restaurant.description),
                          _buildInfoRow('Address', restaurant.address),
                          _buildInfoRow('Phone', restaurant.phone),
                          _buildInfoRow('Email', restaurant.email),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(AppStrings.translate(context, 'Status')),
                              Switch(
                                value: restaurant.isOpen,
                                onChanged:
                                    (value) =>
                                        StoreHoursCard.setOpen(context, value),
                                activeColor: SnakoColors.mintTea,
                                inactiveThumbColor: SnakoColors.harissa,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // What customers and drivers say: answer once, or report
                  // an abusive review to the Snako team.
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.translate(context, 'Customer reviews'),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          RatingBadge(
                            role: RatingRole.store,
                            targetId: restaurant.id,
                            showTags: true,
                          ),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(
                              AppStrings.translate(context, 'Reviews'),
                            ),
                            children: [
                              ReviewsList(
                                role: RatingRole.store,
                                targetId: restaurant.id,
                                canReply: true,
                                canReport: true,
                              ),
                            ],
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
                      if (restaurant != null) ...[
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.restaurant_outlined),
                          title: Text(
                            AppStrings.translate(context, 'Share restaurant'),
                          ),
                          subtitle: Text(restaurant.name),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: AppStrings.translate(
                                  context,
                                  'Copy link',
                                ),
                                icon: const Icon(Icons.copy_outlined),
                                onPressed:
                                    () => _copyRestaurantLink(restaurant),
                              ),
                              const Icon(Icons.arrow_forward_ios),
                            ],
                          ),
                          onTap: () => _shareRestaurant(restaurant),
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
                        leading: const Icon(Icons.schedule),
                        title: Text(
                          AppStrings.translate(context, 'Opening hours'),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap:
                            () => Navigator.of(
                              context,
                            ).pushNamed('/opening-hours'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.analytics),
                        title: Text(AppStrings.translate(context, 'Analytics')),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed('/analytics');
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
                          Navigator.of(context).pushNamed('/help');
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

  Future<void> _showShareApps() async {
    final target = await ShareAppsSheet.show(
      context,
      userId: FirebaseAuth.instance.currentUser?.uid,
    );
    if (target == null || !mounted) return;

    final link = ShareLinks.app(target);
    await _shareLink(link, AppStrings.translate(context, 'Join Snako'));
  }

  Future<void> _shareRestaurant(Restaurant restaurant) async {
    final link = ShareLinks.restaurant(restaurant.id);
    await _shareLink(
      link,
      AppStrings.format(
        context,
        'Discover {name} on Snako',
        values: {'name': restaurant.name},
      ),
      publishProfile: true,
    );
  }

  Future<void> _copyRestaurantLink(Restaurant restaurant) async {
    try {
      await PublicShareProfileService().refreshMyProfile();
      final copied = await ShareLinkService.copy(
        ShareLinks.restaurant(restaurant.id),
        context: context,
      );
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.translate(context, 'Link copied'))),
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

  Future<void> _shareLink(
    Uri link,
    String message, {
    bool publishProfile = false,
  }) async {
    try {
      if (publishProfile) {
        await PublicShareProfileService().refreshMyProfile();
      }
      await ShareLinkService.share(
        context: context,
        link: link,
        message: message,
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

  Future<void> _toggleRestaurantStatus(
    Restaurant restaurant,
    bool isOpen,
  ) async {
    try {
      final restaurantProvider = context.read<RestaurantProvider>();

      // Update the restaurant status
      final updatedRestaurant = Restaurant(
        id: restaurant.id,
        name: restaurant.name,
        description: restaurant.description,
        address: restaurant.address,
        phone: restaurant.phone,
        email: restaurant.email,
        imageUrl: restaurant.imageUrl,
        isOpen: isOpen,
        rating: restaurant.rating,
        reviewCount: restaurant.reviewCount,
        deliveryFee: restaurant.deliveryFee,
        estimatedDeliveryTime: restaurant.estimatedDeliveryTime,
        categories: restaurant.categories,
        menuItems: restaurant.menuItems,
        location: restaurant.location,
        ownerId: restaurant.ownerId,
        createdAt: restaurant.createdAt,
        updatedAt: DateTime.now(),
      );

      await restaurantProvider.updateRestaurant(updatedRestaurant);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOpen
                ? AppStrings.translate(
                  context,
                  'Restaurant is now open for orders!',
                )
                : AppStrings.translate(
                  context,
                  'Restaurant is now closed. Orders are disabled.',
                ),
          ),
          backgroundColor: isOpen ? SnakoColors.mintTea : SnakoColors.harissa,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Failed to update restaurant status: {error}',
              values: {'error': e.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }
}
