import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Help & Support')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Contact Information
            Text(
              AppStrings.translate(context, 'Contact Information'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildContactCard(
                      context,
                      icon: Icons.email,
                      title: AppStrings.translate(context, 'Email Support'),
                      subtitle: 'hello@enginex.ink',
                      onTap: () => _sendEmail(context, 'hello@enginex.ink'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // FAQ Section
            Text(
              AppStrings.translate(context, 'Frequently Asked Questions'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                    'You earn the whole delivery fee of each order. Snako sets it from the road distance (150 to 300 DZD for one store, more for multi-store orders). Your earnings are in the Earnings section.',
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
              AppStrings.translate(context, 'Report an Issue'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.bug_report,
                        color: SnakoColors.harissa,
                      ),
                      title: Text(
                        AppStrings.translate(context, 'Report a Bug'),
                      ),
                      subtitle: Text(
                        AppStrings.translate(
                          context,
                          'Report technical issues or app problems',
                        ),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => ReportProblemSheet.open(context, app: 'driver'),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.feedback,
                        color: SnakoColors.harissa,
                      ),
                      title: Text(
                        AppStrings.translate(context, 'Send Feedback'),
                      ),
                      subtitle: Text(
                        AppStrings.translate(
                          context,
                          'Share your suggestions and feedback',
                        ),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap:
                          () => ReportProblemSheet.open(
                            context,
                            app: 'driver',
                            type: 'feedback',
                          ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.help,
                        color: SnakoColors.mintTea,
                      ),
                      title: Text(
                        AppStrings.translate(context, 'General Support'),
                      ),
                      subtitle: Text(
                        AppStrings.translate(
                          context,
                          'Get help with account or delivery issues',
                        ),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap:
                          () => _showReportDialog(context, 'General Support'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(
                      AppStrings.translate(context, 'Terms of Service'),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap: () => LegalScreen.open(context, LegalDocument.terms),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(
                      AppStrings.translate(context, 'Privacy Policy'),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios),
                    onTap:
                        () => LegalScreen.open(context, LegalDocument.privacy),
                  ),
                ],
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
      leading: Icon(icon, color: SnakoColors.harissa),
      title: Text(AppStrings.translate(context, title)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: onTap,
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
          SnackBar(
            content: Text(
              AppStrings.translate(context, 'Could not open email client'),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  void _showReportDialog(BuildContext context, String type) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, type)),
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
                    hintText: AppStrings.translate(
                      context,
                      'Describe your issue or feedback...',
                    ),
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
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _sendReportEmail(context, type, controller.text);
                },
                child: Text(AppStrings.translate(context, 'Send')),
              ),
            ],
          ),
    );
  }

  void _sendReportEmail(
    BuildContext context,
    String type,
    String content,
  ) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'hello@enginex.ink',
      query: 'subject=$type - Driver App&body=$content',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      if (context.mounted) {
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
  }
}
