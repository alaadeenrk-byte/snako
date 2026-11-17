import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

class PaymentScreen extends StatefulWidget {
  final double totalAmount;
  final String orderId;
  final VoidCallback onPaymentSuccess;
  final VoidCallback onPaymentFailure;

  const PaymentScreen({
    super.key,
    required this.totalAmount,
    required this.orderId,
    required this.onPaymentSuccess,
    required this.onPaymentFailure,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _isProcessing = false;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('Payment')),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _summaryRow(_tr('Order ID:'), widget.orderId),
                  const SizedBox(height: 12),
                  _summaryRow(
                    _tr('Total Amount:'),
                    Formatters.formatCurrency(widget.totalAmount),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _tr('Payment Method'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.money),
              title: Text(_tr('Cash on Delivery')),
              trailing: Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.tertiary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const ComingSoonPaymentOptions(),
          const SizedBox(height: 16),
          Text(
            _tr('Online payments with Dahabiya and CIB are coming soon.'),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          CustomButton(
            text:
                _isProcessing
                    ? _tr('Processing Payment...')
                    : AppStrings.format(
                      context,
                      'Place order · {amount}',
                      values: {
                        'amount': Formatters.formatCurrency(widget.totalAmount),
                      },
                    ),
            onPressed: _isProcessing ? null : _placeCashOrder,
            isFullWidth: true,
            backgroundColor: SnakoColors.mintTea,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text(value)],
    );
  }

  Future<void> _placeCashOrder() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr('Order confirmed! Payment will be collected on delivery.'),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );
      widget.onPaymentSuccess();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Payment failed: {error}',
              values: {'error': error.toString()},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      widget.onPaymentFailure();
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }
}
