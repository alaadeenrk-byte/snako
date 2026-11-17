import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';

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
            _buildSection(context, 'Frequently Asked Questions', [
              _buildFAQItem(
                context,
                'How do I manage my orders?',
                'Go to the Orders tab to see all customer orders. Click on any order to view details and assign a driver.',
              ),
              _buildFAQItem(
                context,
                'How do I assign a driver to an order?',
                'Click on a pending order, then click "Find & Assign Driver" to select an available driver.',
              ),
              _buildFAQItem(
                context,
                'How do I mark an order as picked up?',
                'When the driver arrives, tap "Pickup code" on the order and let the driver scan it. You can also tap "The driver has the order" to confirm yourself.',
              ),
              _buildFAQItem(
                context,
                'How do I update my restaurant information?',
                'Go to Profile > Edit Profile to update your restaurant details.',
              ),
            ]),
            const SizedBox(height: 24),
            // Sent to the Snako team's Reports page (admin panel).
            _buildSection(context, 'Report a problem', [
              _buildContactItem(
                context,
                Icons.bug_report,
                'Report a problem',
                'Something is not working?',
                () => ReportProblemSheet.open(context, app: 'partner'),
              ),
              _buildContactItem(
                context,
                Icons.feedback,
                'Send feedback or an idea',
                'Help us improve Snako Partner',
                () => ReportProblemSheet.open(
                  context,
                  app: 'partner',
                  type: 'feedback',
                ),
              ),
            ]),
            const SizedBox(height: 24),
            _buildSection(context, 'Contact Support', [
              _buildContactItem(
                context,
                Icons.email,
                'Email Support',
                'hello@enginex.ink',
                () => _showEmailDialog(context),
              ),
            ]),
            const SizedBox(height: 24),
            _buildSection(context, 'App Information', [
              _buildInfoItem(context, 'Version', '1.0.0'),
              _buildInfoItem(context, 'Last Updated', 'November 2026'),
              _buildInfoItem(context, 'Platform', 'Web, Android & iOS'),
            ]),
            const SizedBox(height: 24),
            _buildSection(context, 'Legal', [
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(AppStrings.translate(context, 'Terms of Service')),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => LegalScreen.open(context, LegalDocument.terms),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(AppStrings.translate(context, 'Privacy Policy')),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () => LegalScreen.open(context, LegalDocument.privacy),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.translate(context, title),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Card(child: Column(children: children)),
      ],
    );
  }

  Widget _buildFAQItem(BuildContext context, String question, String answer) {
    return ExpansionTile(
      title: Text(
        AppStrings.translate(context, question),
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            AppStrings.translate(context, answer),
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      ],
    );
  }

  Widget _buildContactItem(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: SnakoColors.harissa),
      title: Text(AppStrings.translate(context, title)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: onTap,
    );
  }

  Widget _buildInfoItem(BuildContext context, String label, String value) {
    return ListTile(
      title: Text(AppStrings.translate(context, label)),
      trailing: Text(
        AppStrings.translate(context, value),
        style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
      ),
    );
  }

  void _showEmailDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Email Support')),
            content: Text(
              AppStrings.translate(
                context,
                'Send us an email at hello@enginex.ink and we\'ll get back to you within 24 hours.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'OK')),
              ),
            ],
          ),
    );
  }
}
