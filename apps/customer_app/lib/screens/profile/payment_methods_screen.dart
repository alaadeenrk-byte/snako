import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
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
    print('PaymentMethodsScreen: initState called');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPaymentMethods();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh payment methods when screen becomes visible
    _loadPaymentMethods();
  }

  void _loadPaymentMethods() {
    final authProvider = context.read<AuthProvider>();
    print('PaymentMethodsScreen: Loading payment methods for user: ${authProvider.user?.id}');
    if (authProvider.user != null) {
      context.read<PaymentMethodsProvider>().loadPaymentMethods(authProvider.user!.id);
    }
  }

  @override
  void didUpdateWidget(PaymentMethodsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload when widget updates
    _loadPaymentMethods();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Methods'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadPaymentMethods();
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              Navigator.pushNamed(context, '/add-payment-method');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _loadPaymentMethods();
        },
        child: Consumer<PaymentMethodsProvider>(
          builder: (context, paymentMethodsProvider, child) {
            print('=== PaymentMethodsScreen Consumer Builder ===');
            print('isLoading: ${paymentMethodsProvider.isLoading}');
            print('error: ${paymentMethodsProvider.error}');
            print('paymentMethods count: ${paymentMethodsProvider.paymentMethods.length}');
            
            if (paymentMethodsProvider.isLoading) {
              print('Showing loading widget');
              return const LoadingWidget(message: 'Loading payment methods...');
            }

            if (paymentMethodsProvider.error != null) {
              print('Showing error widget: ${paymentMethodsProvider.error}');
              return CustomErrorWidget(
                message: paymentMethodsProvider.error!,
                onRetry: () {
                  _loadPaymentMethods();
                },
              );
            }

            final paymentMethods = paymentMethodsProvider.paymentMethods;
            print('Final paymentMethods count: ${paymentMethods.length}');

            if (paymentMethods.isEmpty) {
              print('Showing empty state widget');
              return const EmptyStateWidget(
                title: 'No payment methods',
                message: 'Add a payment method to get started',
                icon: Icons.payment,
              );
            }

            print('Showing payment methods list with ${paymentMethods.length} items');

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
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.pushNamed(context, '/add-payment-method');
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
