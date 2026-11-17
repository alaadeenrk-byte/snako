import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import '../../providers/auth_provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Profile')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              _showLogoutDialog(context);
            },
          ),
        ],
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          if (authProvider.user == null) {
            // A guest: offer to sign in or create an account.
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person_outline, size: 64),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.translate(
                        context,
                        'Sign in to order and follow your deliveries.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed:
                          () => Navigator.of(context).pushNamed('/login'),
                      child: Text(AppStrings.translate(context, 'Sign in')),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed:
                          () => Navigator.of(context).pushNamed('/register'),
                      child: Text(
                        AppStrings.translate(context, 'Create account'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final user = authProvider.user!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Profile Picture
                NetworkAvatar(
                  url: user.profileImageUrl,
                  radius: 60,
                  fallback: const Icon(Icons.person, size: 60),
                ),
                const SizedBox(height: 16),

                // User Info
                Text(
                  user.name,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  user.email,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
                ),
                const SizedBox(height: 8),
                Text(
                  user.phone,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
                ),
                const SizedBox(height: 32),

                AffiliateProgramCard(
                  userId: user.id,
                  onShare: () => _showShareApps(context),
                ),
                const SizedBox(height: 16),

                // Menu Items
                const Card(child: LanguageSettingsTile()),
                _buildMenuTile(
                  context,
                  icon: Icons.person,
                  title: 'Edit Profile',
                  onTap: () {
                    Navigator.of(context).pushNamed('/edit-profile');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.shopping_bag,
                  title: 'Order History',
                  onTap: () {
                    Navigator.of(context).pushNamed('/order-history');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.favorite,
                  title: 'Favorites',
                  onTap: () {
                    Navigator.of(context).pushNamed('/favorites');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.share_outlined,
                  title: 'Share Snako',
                  onTap: () => _showShareApps(context),
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.location_on,
                  title: 'Addresses',
                  onTap: () {
                    Navigator.of(context).pushNamed('/addresses');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.payment,
                  title: 'Payment Methods',
                  onTap: () {
                    Navigator.of(context).pushNamed('/payment-methods');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.notifications,
                  title: 'Notifications',
                  onTap: () {
                    Navigator.of(context).pushNamed('/notifications');
                  },
                  leading: StreamBuilder(
                    stream:
                        FirebaseFirestore.instance
                            .collection('notifications')
                            .where('userId', isEqualTo: user.id)
                            .snapshots(),
                    builder: (context, snapshot) {
                      final count =
                          snapshot.data?.docs
                              .where(
                                (doc) =>
                                    doc.data()['read'] != true &&
                                    doc.data()['isRead'] != true,
                              )
                              .length ??
                          0;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.notifications_outlined),
                          if (count > 0)
                            Positioned(
                              right: -9,
                              top: -8,
                              child: CircleAvatar(
                                radius: 9,
                                backgroundColor: Colors.red,
                                child: Text(
                                  count > 9 ? '9+' : '$count',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.help,
                  title: 'Help & Support',
                  onTap: () {
                    Navigator.of(context).pushNamed('/help-support');
                  },
                ),
                _buildMenuTile(
                  context,
                  icon: Icons.info,
                  title: 'About',
                  onTap: () {
                    Navigator.of(context).pushNamed('/about');
                  },
                ),
                const SizedBox(height: 12),
                // Change or set the password.
                const AccountSecurityCard(),
                const SizedBox(height: 12),
                const AccountDeletionTile(),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showShareApps(BuildContext context) async {
    final target = await ShareAppsSheet.show(
      context,
      userId: FirebaseAuth.instance.currentUser?.uid,
    );
    if (target == null || !context.mounted) return;

    try {
      final userId = context.read<AuthProvider>().user?.id;
      final member =
          userId == null || target == ShareAppTarget.customer
              ? null
              : await AffiliateProgramService().getMember(userId);
      if (!context.mounted) return;
      final link = ShareLinks.app(target, referralCode: member?.referralCode);
      await ShareLinkService.share(
        context: context,
        link: link,
        message: AppStrings.translate(context, 'Join Snako'),
        subject: AppStrings.translate(context, 'Share Snako'),
      );
    } catch (error) {
      if (!context.mounted) return;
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

  Widget _buildMenuTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Widget? leading,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: leading ?? Icon(icon),
        title: Text(AppStrings.translate(context, title)),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Logout')),
            content: Text(
              AppStrings.translate(context, 'Are you sure you want to logout?'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              CustomButton(
                text: AppStrings.translate(context, 'Logout'),
                onPressed: () async {
                  Navigator.of(context).pop();
                  await context.read<AuthProvider>().signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushReplacementNamed('/login');
                  }
                },
              ),
            ],
          ),
    );
  }
}
