import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';

class OrderSuccessScreen extends StatelessWidget {
  final List<String> orderIds;
  final double totalAmount;

  const OrderSuccessScreen({
    super.key,
    required this.orderIds,
    required this.totalAmount,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Success Icon
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: SnakoColors.mintTea.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    size: 80,
                    color: SnakoColors.mintTea,
                  ),
                ),
                const SizedBox(height: 32),

                // Success Message
                Text(
                  AppStrings.translate(context, 'Order Placed Successfully!'),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: SnakoColors.mintTea,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Order Details
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        if (orderIds.length == 1)
                          _buildInfoRow(
                            context,
                            'Order ID',
                            '#${orderIds.first.substring(0, 8)}',
                            Icons.receipt,
                          )
                        else
                          _buildInfoRow(
                            context,
                            'Orders Placed',
                            AppStrings.format(
                              context,
                              '{count} orders',
                              values: {'count': orderIds.length.toString()},
                            ),
                            Icons.receipt_long,
                          ),
                        const Divider(height: 32),
                        _buildInfoRow(
                          context,
                          'Total Amount',
                          Formatters.formatPrice(totalAmount),
                          Icons.payments,
                          isAmount: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // Message
                Text(
                  orderIds.length == 1
                      ? AppStrings.translate(
                        context,
                        'Your order has been confirmed and will be prepared soon.',
                      )
                      : AppStrings.translate(
                        context,
                        'Your orders have been confirmed and will be prepared soon.',
                      ),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 48),

                // Action Buttons
                CustomButton(
                  text: AppStrings.translate(context, 'View Orders'),
                  onPressed: () {
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/home', (route) => false);
                    // Navigate to order history after a short delay
                    Future.delayed(const Duration(milliseconds: 300), () {
                      Navigator.of(context).pushNamed('/order-history');
                    });
                  },
                  isFullWidth: true,
                  backgroundColor: SnakoColors.harissa,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () {
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/home', (route) => false);
                  },
                  child: Text(
                    AppStrings.translate(context, 'Continue Shopping'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value,
    IconData icon, {
    bool isAmount = false,
  }) {
    return Row(
      children: [
        Icon(icon, color: SnakoColors.harissa, size: 24),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.translate(context, label),
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
