import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'About')),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // App Logo and Info
            const SizedBox(height: 32),
            const SnakoLogo(width: 240, height: 74),
            const SizedBox(height: 24),
            const SizedBox(height: 8),
            Text(
              AppStrings.format(
                context,
                'Version {version}',
                values: {'version': AppConstants.appVersion},
              ),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 32),

            // App Description
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.format(
                        context,
                        'About {name}',
                        values: {'name': AppConstants.appName},
                      ),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.translate(
                        context,
                        'snako is your one-stop solution for ordering food from your favorite restaurants. We connect you with the best local restaurants and deliver delicious meals right to your doorstep.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.translate(context, 'Features:'),
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    for (final feature in [
                      '• Browse restaurants and menus',
                      '• Real-time order tracking',
                      '• Secure payment processing',
                      '• Fast and reliable delivery',
                      '• Customer reviews and ratings',
                    ])
                      Text(AppStrings.translate(context, feature)),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Development Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.translate(context, 'Development Information'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow(context, 'Built with', 'Flutter & Dart'),
                    _buildInfoRow(context, 'Backend', 'Firebase'),
                    _buildInfoRow(context, 'Database', 'Cloud Firestore'),
                    _buildInfoRow(context, 'Authentication', 'Firebase Auth'),
                    _buildInfoRow(context, 'Storage', 'Firebase Storage'),
                    _buildInfoRow(
                      context,
                      'Notifications',
                      'Firebase Messaging',
                    ),
                    _buildInfoRow(context, 'Year', '2026'),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Contact Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.translate(context, 'Contact Information'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildContactRow(
                      context,
                      Icons.email,
                      AppStrings.translate(context, 'Email'),
                      'hello@enginex.ink',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Legal Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.translate(context, 'Legal Information'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const Icon(Icons.description),
                      title: Text(
                        AppStrings.translate(context, 'Terms of Service'),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showTerms(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip),
                      title: Text(
                        AppStrings.translate(context, 'Privacy Policy'),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showPrivacyPolicy(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.copyright),
                      title: Text(AppStrings.translate(context, 'Copyright')),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showCopyright(context),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Credits
            Text(
              AppStrings.translate(context, 'Made with love for food lovers'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '${AppStrings.translate(context, label)}:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildContactRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Text(
            '${AppStrings.translate(context, label)}: ',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _showTerms(BuildContext context) {
    LegalScreen.open(context, LegalDocument.terms);
  }

  void _showPrivacyPolicy(BuildContext context) {
    LegalScreen.open(context, LegalDocument.privacy);
  }

  void _showCopyright(BuildContext context) {
    _showInfoDialog(context, 'Copyright', '© 2026 Snako. All rights reserved.');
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
