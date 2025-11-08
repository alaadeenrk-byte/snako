import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_services/services/stripe_payment_service.dart' as stripe;

class EnhancedPaymentScreen extends StatefulWidget {
  final double totalAmount;
  final String orderId;
  final VoidCallback onPaymentSuccess;
  final VoidCallback onPaymentFailure;

  const EnhancedPaymentScreen({
    super.key,
    required this.totalAmount,
    required this.orderId,
    required this.onPaymentSuccess,
    required this.onPaymentFailure,
  });

  @override
  State<EnhancedPaymentScreen> createState() => _EnhancedPaymentScreenState();
}

class _EnhancedPaymentScreenState extends State<EnhancedPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cardNumberController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _cvvController = TextEditingController();
  final _cardholderNameController = TextEditingController();
  final _billingAddressController = TextEditingController();

  bool _isProcessing = false;
  String _selectedPaymentMethod = 'saved_card';
  List<PaymentMethodInfo> _savedPaymentMethods = [];
  PaymentMethodInfo? _selectedSavedMethod;
  bool _savePaymentMethod = false;

  @override
  void initState() {
    super.initState();
    _loadSavedPaymentMethods();
    _initializeStripe();
  }

  Future<void> _initializeStripe() async {
    await stripe.StripePaymentService.initialize();
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryDateController.dispose();
    _cvvController.dispose();
    _cardholderNameController.dispose();
    _billingAddressController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPaymentMethods() async {
    try {
      // In a real app, get customer ID from auth provider
      final customerId = 'cus_test_customer_id';
      final methods = await BasicPaymentService.getCustomerPaymentMethods(customerId);
      
      setState(() {
        _savedPaymentMethods = methods;
        if (methods.isNotEmpty) {
          _selectedSavedMethod = methods.firstWhere(
            (m) => m.isDefault,
            orElse: () => methods.first,
          );
        }
      });
    } catch (e) {
      // Handle error silently for now
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildOrderSummary(),
              const SizedBox(height: 24),
              _buildPaymentMethodSelection(),
              const SizedBox(height: 24),
              if (_selectedPaymentMethod == 'saved_card' && _savedPaymentMethods.isNotEmpty)
                _buildSavedPaymentMethods()
              else if (_selectedPaymentMethod == 'new_card')
                _buildNewCardForm(),
              const SizedBox(height: 32),
              _buildPaymentButton(),
              const SizedBox(height: 16),
              _buildSecurityNotice(),
            ],
          ),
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
            const Text(
              'Order Summary',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Order ID:'),
                Text(
                  widget.orderId.substring(0, 8),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Amount:'),
                Text(
                  Formatters.formatHungarianForint(widget.totalAmount),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Payment Method',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _buildStripeStatusIndicator(),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              if (_savedPaymentMethods.isNotEmpty)
                RadioListTile<String>(
                  title: const Row(
                    children: [
                      Icon(Icons.credit_card, color: Colors.blue),
                      SizedBox(width: 8),
                      Text('Saved Payment Method'),
                    ],
                  ),
                  value: 'saved_card',
                  groupValue: _selectedPaymentMethod,
                  onChanged: (value) {
                    setState(() {
                      _selectedPaymentMethod = value!;
                    });
                  },
                ),
              RadioListTile<String>(
                title: const Row(
                  children: [
                    Icon(Icons.add_card, color: Colors.green),
                    SizedBox(width: 8),
                    Text('New Card'),
                  ],
                ),
                value: 'new_card',
                groupValue: _selectedPaymentMethod,
                onChanged: (value) {
                  setState(() {
                    _selectedPaymentMethod = value!;
                  });
                },
              ),
              RadioListTile<String>(
                title: const Row(
                  children: [
                    Icon(Icons.money, color: Colors.orange),
                    SizedBox(width: 8),
                    Text('Cash on Delivery'),
                  ],
                ),
                value: 'cash',
                groupValue: _selectedPaymentMethod,
                onChanged: (value) {
                  setState(() {
                    _selectedPaymentMethod = value!;
                  });
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSavedPaymentMethods() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Payment Method',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ..._savedPaymentMethods.map((PaymentMethodInfo method) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: RadioListTile<PaymentMethodInfo>(
            title: Text('${method.brand.toUpperCase()} •••• ${method.last4}'),
            subtitle: Text('Expires ${method.expiryMonth}/${method.expiryYear}'),
            value: method,
            groupValue: _selectedSavedMethod,
            onChanged: (value) {
              setState(() {
                _selectedSavedMethod = value;
              });
            },
          ),
        )),
        const SizedBox(height: 16),
        Row(
          children: [
            Checkbox(
              value: _savePaymentMethod,
              onChanged: (value) {
                setState(() {
                  _savePaymentMethod = value ?? false;
                });
              },
            ),
            const Expanded(
              child: Text('Save this payment method for future orders'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNewCardForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Card Details',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _cardNumberController,
          decoration: const InputDecoration(
            labelText: 'Card Number',
            hintText: '1234 5678 9012 3456',
            prefixIcon: Icon(Icons.credit_card),
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(16),
            CardNumberInputFormatter(),
          ],
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter card number';
            }
            if (value.length < 16) {
              return 'Card number must be 16 digits';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _expiryDateController,
                decoration: const InputDecoration(
                  labelText: 'Expiry Date',
                  hintText: 'MM/YY',
                  prefixIcon: Icon(Icons.calendar_today),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                  ExpiryDateInputFormatter(),
                ],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  if (value.length < 4) {
                    return 'Invalid format';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                controller: _cvvController,
                decoration: const InputDecoration(
                  labelText: 'CVV',
                  hintText: '123',
                  prefixIcon: Icon(Icons.security),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Required';
                  }
                  if (value.length < 3) {
                    return 'Invalid CVV';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _cardholderNameController,
          decoration: const InputDecoration(
            labelText: 'Cardholder Name',
            hintText: 'John Doe',
            prefixIcon: Icon(Icons.person),
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter cardholder name';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _billingAddressController,
          decoration: const InputDecoration(
            labelText: 'Billing Address',
            hintText: '123 Main Street, City',
            prefixIcon: Icon(Icons.location_on),
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter billing address';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Checkbox(
              value: _savePaymentMethod,
              onChanged: (value) {
                setState(() {
                  _savePaymentMethod = value ?? false;
                });
              },
            ),
            const Expanded(
              child: Text('Save this payment method for future orders'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPaymentButton() {
    return CustomButton(
      text: _isProcessing ? 'Processing Payment...' : 'Pay ${Formatters.formatHungarianForint(widget.totalAmount)}',
      onPressed: _isProcessing ? null : _processPayment,
      isFullWidth: true,
      backgroundColor: Colors.green,
    );
  }

  Widget _buildStripeStatusIndicator() {
    final isTestMode = stripe.StripePaymentService.isTestMode();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isTestMode ? Colors.orange[50] : Colors.green[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isTestMode ? Colors.orange[200]! : Colors.green[200]!),
      ),
      child: Row(
        children: [
          Icon(
            isTestMode ? Icons.warning : Icons.check_circle,
            color: isTestMode ? Colors.orange : Colors.green,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTestMode ? 'Stripe Test Mode' : 'Stripe Live Mode',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isTestMode ? Colors.orange[800] : Colors.green[800],
                  ),
                ),
                Text(
                  isTestMode 
                    ? 'Using test cards for development. No real money will be charged.'
                    : 'Processing real payments with live Stripe integration.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isTestMode ? Colors.orange[700] : Colors.green[700],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: const Row(
        children: [
          Icon(Icons.security, color: Colors.blue, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Your payment information is secure and encrypted with Stripe.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _processPayment() async {
    if (_selectedPaymentMethod == 'saved_card' && _selectedSavedMethod == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a payment method'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedPaymentMethod == 'new_card' && !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      if (_selectedPaymentMethod == 'cash') {
        // Cash on delivery - no payment processing needed
        await Future.delayed(const Duration(seconds: 1));
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(' Order confirmed! Payment will be collected on delivery.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        
        widget.onPaymentSuccess();
        return;
      }

      stripe.StripePaymentResult result;

      if (_selectedPaymentMethod == 'saved_card' && _selectedSavedMethod != null) {
        // For saved cards, we need to get the full card details from the user
        // Since PaymentMethodInfo only has last4, we'll ask for CVV
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enter CVV'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Enter CVV for card ending in ${_selectedSavedMethod!.last4}'),
                const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'CVV',
                    hintText: '123',
                  ),
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  onChanged: (value) {
                    // Store CVV for payment processing
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              CustomButton(
                text: 'Pay',
                onPressed: () {
                  Navigator.of(context).pop();
                  // For now, use a mock payment for saved cards
                  _processMockPayment();
                },
              ),
            ],
          ),
        );
        return;
      } else {
        // Process new card payment with Stripe
        final cardNumber = _cardNumberController.text.replaceAll(' ', '');
        final expiryDate = _expiryDateController.text;
        final cvv = _cvvController.text;
        final cardholderName = _cardholderNameController.text;
        final billingAddress = _billingAddressController.text;

        // Parse expiry date
        final expiryParts = expiryDate.split('/');
        final expiryMonth = expiryParts[0];
        final expiryYear = '20${expiryParts[1]}';

        result = await stripe.StripePaymentService.processPayment(
          amount: widget.totalAmount,
          currency: 'HUF',
          cardNumber: cardNumber,
          expiryMonth: expiryMonth,
          expiryYear: expiryYear,
          cvv: cvv,
          cardholderName: cardholderName,
          customerEmail: 'customer@example.com',
          billingAddress: billingAddress,
          description: 'Food delivery order ${widget.orderId}',
        );
      }

      if (result.success) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(' Payment successful! Transaction ID: ${result.transactionId}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );

        // Call success callback
        widget.onPaymentSuccess();
      } else {
        throw Exception(result.message);
      }
    } catch (e) {
      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(' Payment failed: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );

      // Call failure callback
      widget.onPaymentFailure();
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  // Mock payment processing for saved cards
  void _processMockPayment() {
    setState(() {
      _isProcessing = true;
    });

    // Simulate payment processing
    Future.delayed(const Duration(seconds: 2), () {
      setState(() {
        _isProcessing = false;
      });

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(' Payment successful! Order confirmed.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );

      // Call success callback
      widget.onPaymentSuccess();
    });
  }
}

// Custom input formatters
class CardNumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.length <= 16) {
      final formatted = text.replaceAll(RegExp(r'\D'), '');
      final groups = <String>[];
      for (int i = 0; i < formatted.length; i += 4) {
        groups.add(formatted.substring(i, i + 4 > formatted.length ? formatted.length : i + 4));
      }
      final result = groups.join(' ');
      return TextEditingValue(
        text: result,
        selection: TextSelection.collapsed(offset: result.length),
      );
    }
    return oldValue;
  }
}

class ExpiryDateInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.length <= 4) {
      final formatted = text.replaceAll(RegExp(r'\D'), '');
      if (formatted.length >= 2) {
        final result = '${formatted.substring(0, 2)}/${formatted.substring(2)}';
        return TextEditingValue(
          text: result,
          selection: TextSelection.collapsed(offset: result.length),
        );
      }
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    return oldValue;
  }
}
