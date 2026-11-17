import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

class AddPaymentMethodScreen extends StatelessWidget {
  const AddPaymentMethodScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Payment Methods')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            AppStrings.translate(
              context,
              'Online payments are not available yet. Pay cash on delivery for now.',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          const ComingSoonPaymentOptions(),
        ],
      ),
    );
  }
}
