import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:flutter/material.dart';
import 'package:shared_models/models/order.dart' as order_model;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

class EnhancedPaymentScreen extends StatefulWidget {
  final double totalAmount;
  final String orderId;
  final String deliveryAddress;
  final firestore.GeoPoint deliveryLocation;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final void Function(order_model.PaymentMethod method) onPaymentSuccess;
  final VoidCallback onPaymentFailure;

  const EnhancedPaymentScreen({
    super.key,
    required this.totalAmount,
    required this.orderId,
    required this.deliveryAddress,
    required this.deliveryLocation,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.onPaymentSuccess,
    required this.onPaymentFailure,
  });

  @override
  State<EnhancedPaymentScreen> createState() => _EnhancedPaymentScreenState();
}

class _EnhancedPaymentScreenState extends State<EnhancedPaymentScreen> {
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildOrderSummary(),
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
            _buildSecurityNotice(),
            const SizedBox(height: 32),
            CustomButton(
              text:
                  _isProcessing
                      ? _tr('Processing Payment...')
                      : AppStrings.format(
                        context,
                        'Place order · {amount}',
                        values: {
                          'amount': Formatters.formatCurrency(
                            widget.totalAmount,
                          ),
                        },
                      ),
              onPressed: _isProcessing ? null : _placeCashOrder,
              isFullWidth: true,
              backgroundColor: SnakoColors.mintTea,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderSummary() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tr('Order Summary'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            // The order ID only exists once the order is placed.
            if (widget.orderId.isNotEmpty)
              _summaryRow(_tr('Order ID:'), widget.orderId),
            const SizedBox(height: 8),
            _summaryRow(
              _tr('Total Amount:'),
              Formatters.formatCurrency(widget.totalAmount),
              bold: true,
            ),
            if (widget.deliveryAddress.isNotEmpty) ...[
              const SizedBox(height: 8),
              _summaryRow(_tr('Delivery Address'), widget.deliveryAddress),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null,
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _tr('Online payments with Dahabiya and CIB are coming soon.'),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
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
      widget.onPaymentSuccess(order_model.PaymentMethod.cash);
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
