import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  List<PaymentMethodInfo> _paymentMethods = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPaymentMethods();
  }

  Future<void> _loadPaymentMethods() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // In a real app, get customer ID from auth provider
      final customerId = 'cus_test_customer_id';
      final methods = await BasicPaymentService.getCustomerPaymentMethods(customerId);
      
      setState(() {
        _paymentMethods = methods;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load payment methods: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Methods'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _paymentMethods.isEmpty
              ? _buildEmptyState()
              : _buildPaymentMethodsList(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addPaymentMethod,
        icon: const Icon(Icons.add),
        label: const Text('Add Payment Method'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.credit_card_off,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No Payment Methods',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add a payment method to make orders',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: 'Add Payment Method',
            onPressed: _addPaymentMethod,
            backgroundColor: Colors.orange,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _paymentMethods.length,
      itemBuilder: (context, index) {
        final method = _paymentMethods[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: _getCardIcon(method.brand),
            title: Text('${method.brand.toUpperCase()} •••• ${method.last4}'),
            subtitle: Text('Expires ${method.expiryMonth}/${method.expiryYear}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (method.isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'DEFAULT',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  onSelected: (value) => _handlePaymentMethodAction(value, method),
                  itemBuilder: (context) => [
                    if (!method.isDefault)
                      const PopupMenuItem(
                        value: 'set_default',
                        child: Text('Set as Default'),
                      ),
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                  child: const Icon(Icons.more_vert),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _getCardIcon(String brand) {
    switch (brand.toLowerCase()) {
      case 'visa':
        return const Icon(Icons.credit_card, color: Colors.blue, size: 32);
      case 'mastercard':
        return const Icon(Icons.credit_card, color: Colors.red, size: 32);
      case 'amex':
        return const Icon(Icons.credit_card, color: Colors.green, size: 32);
      default:
        return const Icon(Icons.credit_card, color: Colors.grey, size: 32);
    }
  }

  void _addPaymentMethod() {
    // Navigate to add payment method screen
    Navigator.pushNamed(context, '/add-payment-method');
  }

  void _handlePaymentMethodAction(String action, PaymentMethodInfo method) {
    switch (action) {
      case 'set_default':
        _setDefaultPaymentMethod(method);
        break;
      case 'remove':
        _removePaymentMethod(method);
        break;
    }
  }

  void _setDefaultPaymentMethod(PaymentMethodInfo method) {
    // In a real app, call API to set default payment method
    setState(() {
      for (int i = 0; i < _paymentMethods.length; i++) {
        final m = _paymentMethods[i];
        _paymentMethods[i] = PaymentMethodInfo(
          id: m.id,
          type: m.type,
          last4: m.last4,
          brand: m.brand,
          expiryMonth: m.expiryMonth,
          expiryYear: m.expiryYear,
          isDefault: m.id == method.id,
        );
      }
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Default payment method updated'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _removePaymentMethod(PaymentMethodInfo method) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Payment Method'),
        content: Text('Are you sure you want to remove ${method.brand.toUpperCase()} •••• ${method.last4}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _confirmRemovePaymentMethod(method);
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _confirmRemovePaymentMethod(PaymentMethodInfo method) {
    setState(() {
      _paymentMethods.removeWhere((PaymentMethodInfo m) => m.id == method.id);
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment method removed'),
        backgroundColor: Colors.orange,
      ),
    );
  }
}
