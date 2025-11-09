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
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    size: 80,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(height: 32),
                
                // Success Message
                Text(
                  'Order Placed Successfully!',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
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
                            'Order ID',
                            '#${orderIds.first.substring(0, 8)}',
                            Icons.receipt,
                          )
                        else
                          _buildInfoRow(
                            'Orders Placed',
                            '${orderIds.length} orders',
                            Icons.receipt_long,
                          ),
                        const Divider(height: 32),
                        _buildInfoRow(
                          'Total Amount',
                          Formatters.formatHungarianForint(totalAmount),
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
                      ? 'Your order has been confirmed and will be prepared soon.'
                      : 'Your orders have been confirmed and will be prepared soon.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 48),
                
                // Action Buttons
                CustomButton(
                  text: 'View Orders',
                  onPressed: () {
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      '/home',
                      (route) => false,
                    );
                    // Navigate to order history after a short delay
                    Future.delayed(const Duration(milliseconds: 300), () {
                      Navigator.of(context).pushNamed('/order-history');
                    });
                  },
                  isFullWidth: true,
                  backgroundColor: Colors.orange,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      '/home',
                      (route) => false,
                    );
                  },
                  child: const Text('Continue Shopping'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon, {bool isAmount = false}) {
    return Row(
      children: [
        Icon(icon, color: Colors.orange, size: 24),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isAmount ? Colors.green : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

