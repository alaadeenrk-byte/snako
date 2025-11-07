import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/restaurant_provider.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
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
              'How do I place an order?',
              'Browse restaurants, select items, add to cart, and checkout with your payment method.',
            ),
            _buildFAQItem(
              'How long does delivery take?',
              'Delivery times vary by restaurant, typically 30-60 minutes.',
            ),
            _buildFAQItem(
              'Can I track my order?',
              'Yes! You can track your order in real-time from the order details screen.',
            ),
            _buildFAQItem(
              'What payment methods do you accept?',
              'We accept all major credit cards, debit cards, and digital wallets.',
            ),
            _buildFAQItem(
              'Can I cancel my order?',
              'You can cancel your order before it\'s confirmed by the restaurant.',
            ),
            
            const SizedBox(height: 24),
            
            // Contact Support
            _buildSectionTitle(context, 'Contact Support'),
            _buildContactCard(
              icon: Icons.phone,
              title: 'Call Us',
              subtitle: '+36204267723',
              onTap: () => _makePhoneCall(context, '+36204267723'),
            ),
            _buildContactCard(
              icon: Icons.email,
              title: 'Email Us',
              subtitle: 'xioleb@tr.pte.hu',
              onTap: () => _sendEmail(context, 'xioleb@tr.pte.hu'),
            ),
            
            const SizedBox(height: 24),
            
            // Report Issues
            _buildSectionTitle(context, 'Report Issues'),
            _buildActionCard(
              icon: Icons.bug_report,
              title: 'Report a Bug',
              subtitle: 'Found something that\'s not working?',
              onTap: () => _reportBug(context),
            ),
            _buildActionCard(
              icon: Icons.feedback,
              title: 'Send Feedback',
              subtitle: 'Help us improve our app',
              onTap: () => _sendFeedback(context),
            ),
            _buildActionCard(
              icon: Icons.restaurant,
              title: 'Restaurant Issues',
              subtitle: 'Problems with a specific restaurant?',
              onTap: () => _reportRestaurantIssue(context),
            ),
            
            const SizedBox(height: 24),
            
            // App Info
            _buildSectionTitle(context, 'App Information'),
            _buildInfoCard(
              'Version',
              '1.0.0',
            ),
            _buildInfoCard(
              'Last Updated',
              'January 2025',
            ),
            _buildInfoCard(
              'Terms of Service',
              'View our terms and conditions',
              onTap: () => _showTerms(context),
            ),
            _buildInfoCard(
              'Privacy Policy',
              'How we handle your data',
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
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFAQItem(String question, String answer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(question),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              answer,
              style: TextStyle(
                color: Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: Colors.blue),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: Colors.green),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }

  Widget _buildInfoCard(String title, String subtitle, {VoidCallback? onTap}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: onTap != null ? const Icon(Icons.arrow_forward_ios) : null,
        onTap: onTap,
      ),
    );
  }

  void _makePhoneCall(BuildContext context, String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not make phone call'),
          backgroundColor: Colors.red,
        ),
      );
    }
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
        const SnackBar(
          content: Text('Could not open email client'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }


  void _reportBug(BuildContext context) {
    _showReportDialog(context, 'Bug Report', 'Describe the bug you encountered:');
  }

  void _sendFeedback(BuildContext context) {
    _showReportDialog(context, 'Feedback', 'Share your feedback with us:');
  }

  void _reportRestaurantIssue(BuildContext context) {
    _showRestaurantSelectionDialog(context);
  }

  void _showRestaurantSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Restaurant'),
        content: Consumer<RestaurantProvider>(
          builder: (context, restaurantProvider, child) {
            if (restaurantProvider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            
            if (restaurantProvider.restaurants.isEmpty) {
              return const Text('No restaurants available');
            }
            
            return SizedBox(
              height: 300,
              width: double.maxFinite,
              child: ListView.builder(
                itemCount: restaurantProvider.restaurants.length,
                itemBuilder: (context, index) {
                  final restaurant = restaurantProvider.restaurants[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: restaurant.imageUrl != null 
                          ? NetworkImage(restaurant.imageUrl!)
                          : null,
                      child: restaurant.imageUrl == null 
                          ? const Icon(Icons.restaurant)
                          : null,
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
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showRestaurantIssueDialog(BuildContext context, restaurant) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Report Issue - ${restaurant.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This issue will be sent to: ${restaurant.email}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Describe the issue with this restaurant:',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _sendRestaurantIssueEmail(context, restaurant.email, controller.text, restaurant.name);
            },
            child: const Text('Send to Restaurant'),
          ),
        ],
      ),
    );
  }

  void _sendRestaurantIssueEmail(BuildContext context, String restaurantEmail, String issue, String restaurantName) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: restaurantEmail,
      query: 'subject=Customer Issue Report - $restaurantName&body=$issue',
    );
    
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Issue report sent to $restaurantName'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open email client'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showReportDialog(BuildContext context, String title, String hint) {
    final controller = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will be sent to: xioleb@tr.pte.hu',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _sendBugReportOrFeedback(context, title, controller.text);
            },
            child: const Text('Send Email'),
          ),
        ],
      ),
    );
  }

  void _sendBugReportOrFeedback(BuildContext context, String type, String content) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'xioleb@tr.pte.hu',
      query: 'subject=$type - Food Delivery App&body=$content',
    );
    
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$type sent successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open email client'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showTerms(BuildContext context) {
    const termsContent = '''
TERMS OF SERVICE

Last Updated: January 2025

1. ACCEPTANCE OF TERMS
By using our food delivery service, you agree to be bound by these Terms of Service.

2. SERVICE DESCRIPTION
We provide a platform connecting customers with local restaurants for food delivery services.

3. USER ACCOUNTS
- You must provide accurate information when creating an account
- You are responsible for maintaining the security of your account
- You must be at least 18 years old to use our service

4. ORDERS AND PAYMENTS
- All orders are subject to restaurant availability
- Payment is required at the time of order placement
- Prices may vary and are subject to change
- Delivery fees and taxes apply as shown

5. CANCELLATION POLICY
- Orders can be cancelled before restaurant confirmation
- Refunds are processed according to our refund policy
- Restaurant-prepared orders cannot be cancelled

6. DELIVERY
- Delivery times are estimates only
- We are not responsible for delays due to weather or traffic
- Contact information must be accurate for delivery

7. LIMITATION OF LIABILITY
Our service is provided "as is" without warranties of any kind.

8. CONTACT INFORMATION
For questions about these terms, contact us at:
Email: xioleb@tr.pte.hu
Phone: +36204267723
''';
    _showInfoDialog(context, 'Terms of Service', termsContent);
  }

  void _showPrivacyPolicy(BuildContext context) {
    const privacyContent = '''
PRIVACY POLICY

Last Updated: January 2025

1. INFORMATION WE COLLECT
- Personal information (name, email, phone, address)
- Payment information (processed securely)
- Location data for delivery services
- Usage data and preferences

2. HOW WE USE YOUR INFORMATION
- Process and fulfill your orders
- Provide customer support
- Improve our services
- Send important updates about your orders

3. INFORMATION SHARING
- We share necessary information with restaurants for order fulfillment
- We share delivery information with drivers
- We do not sell your personal information to third parties

4. DATA SECURITY
- We use industry-standard security measures
- Payment information is encrypted and secure
- Regular security audits and updates

5. YOUR RIGHTS
- Access your personal information
- Update or correct your information
- Delete your account and data
- Opt-out of marketing communications

6. COOKIES AND TRACKING
- We use cookies to improve your experience
- You can disable cookies in your browser settings

7. DATA RETENTION
- We retain your information as long as your account is active
- Some information may be retained for legal compliance

8. CONTACT US
For privacy concerns, contact us at:
Email: xioleb@tr.pte.hu
Phone: +36204267723
''';
    _showInfoDialog(context, 'Privacy Policy', privacyContent);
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
