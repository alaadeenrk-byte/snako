import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';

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
            _buildSection(
              'Frequently Asked Questions',
              [
                _buildFAQItem(
                  'How do I manage my orders?',
                  'Go to the Orders tab to see all customer orders. Click on any order to view details and assign a driver.',
                ),
                _buildFAQItem(
                  'How do I assign a driver to an order?',
                  'Click on a pending order, then click "Find & Assign Driver" to select an available driver.',
                ),
                _buildFAQItem(
                  'How do I mark an order as picked up?',
                  'When a driver arrives to collect the order, click "Mark as Picked Up" in the order details.',
                ),
                _buildFAQItem(
                  'How do I update my restaurant information?',
                  'Go to Profile > Edit Profile to update your restaurant details.',
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSection(
              'Contact Support',
              [
                _buildContactItem(
                  Icons.email,
                  'Email Support',
                  'xioleb@tr.pte.hu',
                  () => _showEmailDialog(context),
                ),
                _buildContactItem(
                  Icons.phone,
                  'Phone Support',
                  '+36204267723',
                  () => _showPhoneDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSection(
              'App Information',
              [
                _buildInfoItem('Version', '1.0.0'),
                _buildInfoItem('Last Updated', 'January 2025'),
                _buildInfoItem('Platform', 'Android & iOS'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _buildFAQItem(String question, String answer) {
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

  Widget _buildContactItem(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: onTap,
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: TextStyle(
          color: Colors.grey[600],
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  void _showEmailDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Email Support'),
        content: const Text('Send us an email at xioleb@tr.pte.hu and we\'ll get back to you within 24 hours.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showPhoneDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Phone Support'),
        content: const Text('Call us at +36204267723 for immediate assistance. Available Monday-Friday, 9 AM - 6 PM.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

}
