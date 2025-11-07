import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_widgets/shared_widgets.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Contact Information
            Text(
              'Contact Information',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildContactCard(
                      context,
                      icon: Icons.phone,
                      title: 'Call Support',
                      subtitle: '+36204267723',
                      onTap: () => _makePhoneCall(context, '+36204267723'),
                    ),
                    const Divider(),
                    _buildContactCard(
                      context,
                      icon: Icons.email,
                      title: 'Email Support',
                      subtitle: 'xioleb@tr.pte.hu',
                      onTap: () => _sendEmail(context, 'xioleb@tr.pte.hu'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // FAQ Section
            Text(
              'Frequently Asked Questions',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Card(
              child: Column(
                children: [
                  _buildFAQItem(
                    context,
                    'How do I accept an order?',
                    'Go to the Available Orders tab, review the order details, and tap "Accept" to take the delivery.',
                  ),
                  const Divider(),
                  _buildFAQItem(
                    context,
                    'How do I update my location?',
                    'Your location is automatically updated when you have the app open. Make sure location permissions are enabled.',
                  ),
                  const Divider(),
                  _buildFAQItem(
                    context,
                    'How do I get paid?',
                    'You earn 500 Ft per completed delivery. Earnings are calculated daily and shown in the Earnings section.',
                  ),
                  const Divider(),
                  _buildFAQItem(
                    context,
                    'What if I can\'t find the delivery address?',
                    'Use the navigation feature in the order details, or contact the customer using the provided phone number.',
                  ),
                  const Divider(),
                  _buildFAQItem(
                    context,
                    'How do I report a problem?',
                    'Contact support using the phone number or email above, or use the report issue feature in the app.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Report Issue
            Text(
              'Report an Issue',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.bug_report, color: Colors.red),
                      title: const Text('Report a Bug'),
                      subtitle: const Text('Report technical issues or app problems'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showReportDialog(context, 'Bug Report'),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.feedback, color: Colors.blue),
                      title: const Text('Send Feedback'),
                      subtitle: const Text('Share your suggestions and feedback'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showReportDialog(context, 'Feedback'),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.help, color: Colors.green),
                      title: const Text('General Support'),
                      subtitle: const Text('Get help with account or delivery issues'),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _showReportDialog(context, 'General Support'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: onTap,
    );
  }

  Widget _buildFAQItem(BuildContext context, String question, String answer) {
    return ExpansionTile(
      title: Text(
        question,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            answer,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      ],
    );
  }

  void _makePhoneCall(BuildContext context, String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not make phone call'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _sendEmail(BuildContext context, String email) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=Driver Support Request',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open email client'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showReportDialog(BuildContext context, String type) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(type),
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
                hintText: 'Describe your issue or feedback...',
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.all(12),
              ),
              maxLines: 4,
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
              _sendReportEmail(context, type, controller.text);
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  void _sendReportEmail(BuildContext context, String type, String content) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'xioleb@tr.pte.hu',
      query: 'subject=$type - Driver App&body=$content',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open email client'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}




