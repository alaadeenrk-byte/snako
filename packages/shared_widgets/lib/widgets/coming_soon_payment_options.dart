import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

class ComingSoonPaymentOptions extends StatelessWidget {
  const ComingSoonPaymentOptions({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.primary,
      fontWeight: FontWeight.w700,
    );

    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.credit_card_outlined),
            title: Text(AppStrings.translate(context, 'Dahabiya card')),
            trailing: Text(
              AppStrings.translate(context, 'Coming soon'),
              style: labelStyle,
            ),
            enabled: false,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.account_balance_outlined),
            title: Text(AppStrings.translate(context, 'CIB card')),
            trailing: Text(
              AppStrings.translate(context, 'Coming soon'),
              style: labelStyle,
            ),
            enabled: false,
          ),
        ],
      ),
    );
  }
}
