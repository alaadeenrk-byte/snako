import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Payment Methods')), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'Online payments are not available yet. Pay cash on delivery for now.',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          const ComingSoonPaymentOptions(),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.money),
              title: Text(tr('Cash on Delivery')),
              subtitle: Text(tr('Available now')),
              trailing: Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.tertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
