import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/restaurant_provider.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Help & Support')),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // FAQ Section
            _buildSectionTitle(context, 'Frequently Asked Questions'),
            _buildFAQItem(
              context,
              'How do I place an order?',
              'Browse restaurants, select items, add to cart, and checkout with your payment method.',
            ),
            _buildFAQItem(
              context,
              'How long does delivery take?',
              'Delivery times vary by restaurant, typically 30-60 minutes.',
            ),
            _buildFAQItem(
              context,
              'Can I track my order?',
              'Yes! You can track your order in real-time from the order details screen.',
            ),
            _buildFAQItem(
              context,
              'What payment methods do you accept?',
              'Cash on delivery. Dahabiya and CIB card payments are coming soon.',
            ),
            _buildFAQItem(
              context,
              'Can I cancel my order?',
              'You can cancel your order before it\'s confirmed by the restaurant.',
            ),

            const SizedBox(height: 24),

            // Contact Support
            _buildSectionTitle(context, 'Contact Support'),
            _buildContactCard(
              context,
              icon: Icons.email,
              title: 'Email Us',
              subtitle: 'hello@enginex.ink',
              onTap: () => _sendEmail(context, 'hello@enginex.ink'),
            ),

            const SizedBox(height: 24),

            // Report Issues
            _buildSectionTitle(context, 'Report Issues'),
            _buildActionCard(
              context,
              icon: Icons.bug_report,
              title: 'Report a Bug',
              subtitle: 'Found something that\'s not working?',
              onTap: () => _reportBug(context),
            ),
            _buildActionCard(
              context,
              icon: Icons.feedback,
              title: 'Send Feedback',
              subtitle: 'Help us improve our app',
              onTap: () => _sendFeedback(context),
            ),
            _buildActionCard(
              context,
              icon: Icons.restaurant,
              title: 'Restaurant Issues',
              subtitle: 'Problems with a specific restaurant?',
              onTap: () => _reportRestaurantIssue(context),
            ),

            const SizedBox(height: 24),

            // App Info
            _buildSectionTitle(context, 'App Information'),
            _buildInfoCard(
              context,
              AppStrings.translate(context, 'Version'),
              '1.0.0',
            ),
            _buildInfoCard(
              context,
              AppStrings.translate(context, 'Last Updated'),
              AppStrings.translate(context, 'January 2025'),
            ),
            _buildInfoCard(
              context,
              AppStrings.translate(context, 'Terms of Service'),
              AppStrings.translate(context, 'View our terms and conditions'),
              onTap: () => _showTerms(context),
            ),
            _buildInfoCard(
              context,
              AppStrings.translate(context, 'Privacy Policy'),
              AppStrings.translate(context, 'How we handle your data'),
              onTap: () => _showPrivacyPolicy(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        AppStrings.translate(context, title),
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildFAQItem(BuildContext context, String question, String answer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(AppStrings.translate(context, question)),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              AppStrings.translate(context, answer),
              style: TextStyle(color: Colors.grey[600]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: SnakoColors.harissa),
        title: Text(AppStrings.translate(context, title)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: SnakoColors.mintTea),
        title: Text(AppStrings.translate(context, title)),
        subtitle: Text(AppStrings.translate(context, subtitle)),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    String title,
    String subtitle, {
    VoidCallback? onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(AppStrings.translate(context, title)),
        subtitle: Text(AppStrings.translate(context, subtitle)),
        trailing: onTap != null ? const Icon(Icons.arrow_forward_ios) : null,
        onTap: onTap,
      ),
    );
  }

  void _sendEmail(BuildContext context, String email) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=Support Request',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(context, 'Could not open email client'),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  // Sent to the Snako team's Reports page (admin panel).
  void _reportBug(BuildContext context) {
    ReportProblemSheet.open(context, app: 'customer');
  }

  void _sendFeedback(BuildContext context) {
    ReportProblemSheet.open(context, app: 'customer', type: 'feedback');
  }

  void _reportRestaurantIssue(BuildContext context) {
    _showRestaurantSelectionDialog(context);
  }

  void _showRestaurantSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Select Restaurant')),
            content: Consumer<RestaurantProvider>(
              builder: (context, restaurantProvider, child) {
                if (restaurantProvider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (restaurantProvider.restaurants.isEmpty) {
                  return Text(
                    AppStrings.translate(context, 'No restaurants available'),
                  );
                }

                return SizedBox(
                  height: 300,
                  width: double.maxFinite,
                  child: ListView.builder(
                    itemCount: restaurantProvider.restaurants.length,
                    itemBuilder: (context, index) {
                      final restaurant = restaurantProvider.restaurants[index];
                      return ListTile(
                        leading: NetworkAvatar(
                          url: restaurant.imageUrl,
                          fallback: const Icon(Icons.restaurant),
                        ),
                        title: Text(restaurant.name),
                        subtitle: Text(restaurant.email),
                        onTap: () {
                          Navigator.of(context).pop();
                          _showRestaurantIssueDialog(context, restaurant);
                        },
                      );
                    },
                  ),
                );
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
            ],
          ),
    );
  }

  void _showRestaurantIssueDialog(BuildContext context, restaurant) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              AppStrings.format(
                context,
                'Report Issue - {name}',
                values: {'name': restaurant.name},
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.format(
                    context,
                    'This issue will be sent to: {email}',
                    values: {'email': restaurant.email},
                  ),
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: AppStrings.translate(
                      context,
                      'Describe the issue with this restaurant:',
                    ),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _sendRestaurantIssueEmail(
                    context,
                    restaurant.email,
                    controller.text,
                    restaurant.name,
                  );
                },
                child: Text(
                  AppStrings.translate(context, 'Send to Restaurant'),
                ),
              ),
            ],
          ),
    );
  }

  void _sendRestaurantIssueEmail(
    BuildContext context,
    String restaurantEmail,
    String issue,
    String restaurantName,
  ) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: restaurantEmail,
      query: 'subject=Customer Issue Report - $restaurantName&body=$issue',
    );

    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Issue report sent to {name}',
              values: {'name': restaurantName},
            ),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(context, 'Could not open email client'),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _showReportDialog(BuildContext context, String title, String hint) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, title)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(
                    context,
                    'This will be sent to: hello@enginex.ink',
                  ),
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: AppStrings.translate(context, hint),
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 5,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _sendBugReportOrFeedback(context, title, controller.text);
                },
                child: Text(AppStrings.translate(context, 'Send Email')),
              ),
            ],
          ),
    );
  }

  void _sendBugReportOrFeedback(
    BuildContext context,
    String type,
    String content,
  ) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'hello@enginex.ink',
      query: 'subject=$type - snako&body=$content',
    );

    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              '{type} sent successfully!',
              values: {'type': AppStrings.translate(context, type)},
            ),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(context, 'Could not open email client'),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  void _showTerms(BuildContext context) {
    LegalScreen.open(context, LegalDocument.terms);
  }

  void _showPrivacyPolicy(BuildContext context) {
    LegalScreen.open(context, LegalDocument.privacy);
  }

  void _showInfoDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(content)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Close')),
              ),
            ],
          ),
    );
  }
}
