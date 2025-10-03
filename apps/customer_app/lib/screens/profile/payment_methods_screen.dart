import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/payment_methods_provider.dart';
import '../../providers/auth_provider.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<PaymentMethodsProvider>().loadPaymentMethods(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Methods'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              _showAddPaymentMethodDialog();
            },
          ),
        ],
      ),
      body: Consumer<PaymentMethodsProvider>(
        builder: (context, paymentMethodsProvider, child) {
          if (paymentMethodsProvider.isLoading) {
            return const LoadingWidget(message: 'Loading payment methods...');
          }

          if (paymentMethodsProvider.error != null) {
            return CustomErrorWidget(
              message: paymentMethodsProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  paymentMethodsProvider.loadPaymentMethods(authProvider.user!.id);
                }
              },
            );
          }

          final paymentMethods = paymentMethodsProvider.paymentMethods;

          if (paymentMethods.isEmpty) {
            return const EmptyStateWidget(
              title: 'No payment methods',
              message: 'Add a payment method to get started',
              icon: Icons.payment,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: paymentMethods.length,
            itemBuilder: (context, index) {
              final paymentMethod = paymentMethods[index];
              return _buildPaymentMethodCard(paymentMethod);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showAddPaymentMethodDialog();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildPaymentMethodCard(PaymentMethod paymentMethod) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.credit_card,
                  color: Colors.blue,
                ),
                const SizedBox(width: 8),
                Text(
                  'Credit Card',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (paymentMethod.isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Default',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              paymentMethod.cardNumber,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${paymentMethod.cardHolder} • Expires ${paymentMethod.expiryDate}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _editPaymentMethod(paymentMethod);
                    },
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _setAsDefault(paymentMethod);
                    },
                    icon: const Icon(Icons.star, size: 16),
                    label: const Text('Set Default'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () {
                    _deletePaymentMethod(paymentMethod);
                  },
                  icon: const Icon(Icons.delete, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddPaymentMethodDialog() {
    final cardNumberController = TextEditingController();
    final cardHolderController = TextEditingController();
    final expiryDateController = TextEditingController();
    final cvvController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Payment Method'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cardNumberController,
                decoration: const InputDecoration(
                  labelText: 'Card Number',
                  hintText: '1234 5678 9012 3456',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: cardHolderController,
                decoration: const InputDecoration(
                  labelText: 'Card Holder Name',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: expiryDateController,
                      decoration: const InputDecoration(
                        labelText: 'Expiry Date',
                        hintText: 'MM/YY',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: cvvController,
                      decoration: const InputDecoration(
                        labelText: 'CVV',
                        hintText: '123',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      obscureText: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (cardNumberController.text.isNotEmpty && 
                  cardHolderController.text.isNotEmpty &&
                  expiryDateController.text.isNotEmpty &&
                  cvvController.text.isNotEmpty) {
                final paymentMethodsProvider = context.read<PaymentMethodsProvider>();
                final authProvider = context.read<AuthProvider>();
                
                if (authProvider.user != null) {
                  final paymentMethod = PaymentMethod(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    type: 'card',
                    cardNumber: '**** **** **** ${cardNumberController.text.substring(cardNumberController.text.length - 4)}',
                    cardHolder: cardHolderController.text,
                    expiryDate: expiryDateController.text,
                    cvv: cvvController.text,
                    isDefault: paymentMethodsProvider.paymentMethods.isEmpty,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  );
                  
                  paymentMethodsProvider.addPaymentMethod(authProvider.user!.id, paymentMethod);
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Payment method added successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _editPaymentMethod(PaymentMethod paymentMethod) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Edit functionality coming soon!'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _setAsDefault(PaymentMethod paymentMethod) {
    final paymentMethodsProvider = context.read<PaymentMethodsProvider>();
    final authProvider = context.read<AuthProvider>();
    
    if (authProvider.user != null) {
      paymentMethodsProvider.setDefaultPaymentMethod(authProvider.user!.id, paymentMethod.id);
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment method set as default'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _deletePaymentMethod(PaymentMethod paymentMethod) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Payment Method'),
        content: const Text('Are you sure you want to delete this payment method?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final paymentMethodsProvider = context.read<PaymentMethodsProvider>();
              final authProvider = context.read<AuthProvider>();
              
              if (authProvider.user != null) {
                paymentMethodsProvider.deletePaymentMethod(authProvider.user!.id, paymentMethod.id);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Payment method deleted'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
