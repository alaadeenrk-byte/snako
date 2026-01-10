import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('About'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // App Logo and Info
            const SizedBox(height: 32),
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.blue[100],
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.restaurant,
                size: 60,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 24),
            
            Text(
              AppConstants.appName,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Version ${AppConstants.appVersion}',
              style: TextStyle(
                color: Colors.grey[600],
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
                      'About ${AppConstants.appName}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Food Delivery is your one-stop solution for ordering food from your favorite restaurants. '
                      'We connect you with the best local restaurants and deliver delicious meals right to your doorstep.',
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Features:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text('• Browse restaurants and menus'),
                    const Text('• Real-time order tracking'),
                    const Text('• Secure payment processing'),
                    const Text('• Fast and reliable delivery'),
                    const Text('• Customer reviews and ratings'),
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
                      'Development Information',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Built with', 'Flutter & Dart'),
                    _buildInfoRow('Backend', 'Firebase'),
                    _buildInfoRow('Database', 'Cloud Firestore'),
                    _buildInfoRow('Authentication', 'Firebase Auth'),
                    _buildInfoRow('Storage', 'Firebase Storage'),
                    _buildInfoRow('Notifications', 'Firebase Messaging'),
                    _buildInfoRow('Developer', 'Aminu Iliyasu'),
                    _buildInfoRow('Year', '2025'),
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
                      'Contact Information',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildContactRow(Icons.email, 'Email', 'iliyasuaminu50@gmail.com'),
                    _buildContactRow(Icons.phone, 'Phone', '+36301241895'),
                    _buildContactRow(Icons.web, 'Website', 'www.fooddelivery.com'),
                    _buildContactRow(Icons.location_on, 'Address', '7633 Pécs, Szánto Kovács János utca 1/D'),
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
                      'Legal Information',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const Icon(Icons.description),
                      title: const Text('Terms of Service'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showTerms(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip),
                      title: const Text('Privacy Policy'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showPrivacyPolicy(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.copyright),
                      title: const Text('Copyright'),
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
              'Made with love for food lovers',
              style: TextStyle(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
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
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  Widget _buildContactRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.blue),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  void _showTerms(BuildContext context) {
    _showInfoDialog(
      context,
      'Terms of Service',
      'Our terms of service outline the rules and regulations for using our app. '
      'By using our service, you agree to these terms.',
    );
  }

  void _showPrivacyPolicy(BuildContext context) {
    _showInfoDialog(
      context,
      'Privacy Policy',
      'We are committed to protecting your privacy. This policy explains how we collect, '
      'use, and safeguard your personal information.',
    );
  }

  void _showCopyright(BuildContext context) {
    _showInfoDialog(
      context,
      'Copyright',
      '© 2025 Food Delivery App. All rights reserved. '
      'This app is developed as part of a thesis project.',
    );
  }

  void _showInfoDialog(BuildContext context, String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(content),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
