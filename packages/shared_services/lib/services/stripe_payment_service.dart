import 'dart:convert';
import 'package:http/http.dart' as http;

class StripePaymentService {
  // Stripe Configuration
  static const String _baseUrl = 'https://api.stripe.com/v1';
  
  // Stripe Test Keys (for development)
  static const String _testSecretKey = 'sk_test_YOUR_STRIPE_SECRET_KEY_HERE';
  static const String _testPublishableKey = 'pk_test_YOUR_STRIPE_PUBLISHABLE_KEY_HERE';
  
  // Stripe Live Keys (for production)
  // IMPORTANT: Never commit real API keys to version control!
  // Use environment variables or a secure config file that is gitignored
  // For local development, create a file like 'stripe_config_local.dart' and add it to .gitignore
  static const String _liveSecretKey = 'sk_live_YOUR_STRIPE_LIVE_SECRET_KEY_HERE';
  static const String _livePublishableKey = 'pk_live_YOUR_STRIPE_LIVE_PUBLISHABLE_KEY_HERE';
  
  // Test mode flag - set to true for development/testing (uses mock payments)
  static const bool _isTestMode = true;
  
  /// Initialize the payment service
  static Future<void> initialize() async {
    print('Stripe Payment Service initialized in ${_isTestMode ? "TEST" : "LIVE"} mode');
    print('Base URL: $_baseUrl');
  }
  
  /// Process payment with real Stripe integration
  static Future<StripePaymentResult> processPayment({
    required double amount,
    required String currency,
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String cardholderName,
    required String customerEmail,
    String? billingAddress,
    String? description,
  }) async {
    try {
      print('Processing payment: ${amount} ${currency}');
      
      // In test mode, use mock payment (no real API calls)
      if (_isTestMode) {
        print('Test mode: Using mock payment (no real charges)');
        
        // Validate card number format
        if (cardNumber.length < 13 || cardNumber.length > 19) {
          return StripePaymentResult(
            success: false,
            transactionId: null,
            message: 'Invalid card number',
          );
        }
        
        // Validate CVV (3 digits for most cards, 4 for Amex)
        if (cvv.length != 3 && cvv.length != 4) {
          return StripePaymentResult(
            success: false,
            transactionId: null,
            message: 'CVV must be 3 digits (or 4 for American Express)',
          );
        }
        
        // Simulate payment processing delay
        await Future.delayed(const Duration(seconds: 2));
        
        // Check for test decline cards
        if (cardNumber == '4000000000000002') {
          return StripePaymentResult(
            success: false,
            transactionId: null,
            message: 'Your card was declined.',
          );
        }
        
        if (cardNumber == '4000000000009995') {
          return StripePaymentResult(
            success: false,
            transactionId: null,
            message: 'Your card has insufficient funds.',
          );
        }
        
        // Mock successful payment
        final transactionId = 'pi_test_${DateTime.now().millisecondsSinceEpoch}';
        return StripePaymentResult(
          success: true,
          transactionId: transactionId,
          message: 'Payment processed successfully',
        );
      }
      
      // Production mode: Use real Stripe API
      // WARNING: Sending card details directly from client is not recommended
      // In production, use Stripe Elements or a secure backend
      
      // Step 1: Create payment method
      final paymentMethodResult = await _createPaymentMethod(
        cardNumber: cardNumber,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvv: cvv,
        cardholderName: cardholderName,
        billingAddress: billingAddress,
      );
      
      if (!paymentMethodResult.success) {
        return StripePaymentResult(
          success: false,
          transactionId: null,
          message: paymentMethodResult.message,
        );
      }
      
      // Step 2: Create payment intent
      final paymentIntentResult = await _createPaymentIntent(
        amount: amount,
        currency: currency,
        customerEmail: customerEmail,
        description: description,
      );
      
      if (!paymentIntentResult.success) {
        return StripePaymentResult(
          success: false,
          transactionId: null,
          message: paymentIntentResult.error ?? 'Failed to create payment intent',
        );
      }
      
      // Step 3: Confirm payment
      final paymentResult = await _confirmPayment(
        clientSecret: paymentIntentResult.clientSecret!,
        paymentMethodId: paymentMethodResult.paymentMethodId!,
      );
      
      return paymentResult;
    } catch (e) {
      return StripePaymentResult(
        success: false,
        transactionId: null,
        message: 'Payment processing error: $e',
      );
    }
  }
  
  /// Create payment method with Stripe
  static Future<PaymentMethodResult> _createPaymentMethod({
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String cardholderName,
    String? billingAddress,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/payment_methods'),
        headers: {
          'Authorization': 'Bearer ${_getSecretKey()}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'type': 'card',
          'card[number]': cardNumber,
          'card[exp_month]': expiryMonth,
          'card[exp_year]': expiryYear,
          'card[cvc]': cvv,
          'billing_details[name]': cardholderName,
          if (billingAddress != null) 'billing_details[address][line1]': billingAddress,
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return PaymentMethodResult(
          success: true,
          paymentMethodId: data['id'],
          message: 'Payment method created successfully',
        );
      } else {
        final error = json.decode(response.body);
        return PaymentMethodResult(
          success: false,
          paymentMethodId: null,
          message: error['error']['message'] ?? 'Failed to create payment method',
        );
      }
    } catch (e) {
      return PaymentMethodResult(
        success: false,
        paymentMethodId: null,
        message: 'Error creating payment method: $e',
      );
    }
  }
  
  /// Create payment intent with Stripe
  static Future<PaymentIntentResult> _createPaymentIntent({
    required double amount,
    required String currency,
    required String customerEmail,
    String? description,
  }) async {
    try {
      // Convert amount to cents (Stripe requires integer amounts)
      final amountInCents = (amount * 100).round();
      
      final response = await http.post(
        Uri.parse('$_baseUrl/payment_intents'),
        headers: {
          'Authorization': 'Bearer ${_getSecretKey()}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'amount': amountInCents.toString(),
          'currency': currency.toLowerCase(),
          'customer_email': customerEmail,
          'description': description ?? 'Food delivery order',
          'automatic_payment_methods[enabled]': 'true',
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return PaymentIntentResult(
          success: true,
          clientSecret: data['client_secret'],
          paymentIntentId: data['id'],
        );
      } else {
        final error = json.decode(response.body);
        return PaymentIntentResult(
          success: false,
          clientSecret: null,
          paymentIntentId: null,
          error: error['error']['message'] ?? 'Failed to create payment intent',
        );
      }
    } catch (e) {
      return PaymentIntentResult(
        success: false,
        clientSecret: null,
        paymentIntentId: null,
        error: e.toString(),
      );
    }
  }
  
  /// Confirm payment with Stripe
  static Future<StripePaymentResult> _confirmPayment({
    required String clientSecret,
    required String paymentMethodId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/payment_intents/$clientSecret/confirm'),
        headers: {
          'Authorization': 'Bearer ${_getSecretKey()}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'payment_method': paymentMethodId,
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return StripePaymentResult(
          success: true,
          transactionId: data['id'],
          message: 'Payment processed successfully',
        );
      } else {
        final error = json.decode(response.body);
        return StripePaymentResult(
          success: false,
          transactionId: null,
          message: error['error']['message'] ?? 'Payment confirmation failed',
        );
      }
    } catch (e) {
      return StripePaymentResult(
        success: false,
        transactionId: null,
        message: 'Error confirming payment: $e',
      );
    }
  }
  
  /// Get the current secret key based on mode
  static String _getSecretKey() {
    return _isTestMode ? _testSecretKey : _liveSecretKey;
  }
  
  /// Get publishable key for frontend
  static String getPublishableKey() {
    return _isTestMode ? _testPublishableKey : _livePublishableKey;
  }
  
  /// Check if in test mode
  static bool isTestMode() {
    return _isTestMode;
  }
  
  /// Get test card numbers for testing
  static List<TestCard> getTestCards() {
    return [
      TestCard(
        number: '4242424242424242',
        brand: 'Visa',
        description: 'Successful payment',
        expiryMonth: '12',
        expiryYear: '2025',
        cvv: '123',
      ),
      TestCard(
        number: '4000056655665556',
        brand: 'Visa Debit',
        description: 'Successful payment',
        expiryMonth: '12',
        expiryYear: '2025',
        cvv: '123',
      ),
      TestCard(
        number: '5555555555554444',
        brand: 'Mastercard',
        description: 'Successful payment',
        expiryMonth: '12',
        expiryYear: '2025',
        cvv: '123',
      ),
      TestCard(
        number: '4000000000000002',
        brand: 'Visa',
        description: 'Card declined',
        expiryMonth: '12',
        expiryYear: '2025',
        cvv: '123',
      ),
      TestCard(
        number: '4000000000009995',
        brand: 'Visa',
        description: 'Insufficient funds',
        expiryMonth: '12',
        expiryYear: '2025',
        cvv: '123',
      ),
    ];
  }
}

// Data classes for payment results
class StripePaymentResult {
  final bool success;
  final String? transactionId;
  final String message;
  
  StripePaymentResult({
    required this.success,
    this.transactionId,
    required this.message,
  });
}

class PaymentMethodResult {
  final bool success;
  final String? paymentMethodId;
  final String message;
  
  PaymentMethodResult({
    required this.success,
    this.paymentMethodId,
    required this.message,
  });
}

class PaymentIntentResult {
  final bool success;
  final String? clientSecret;
  final String? paymentIntentId;
  final String? error;
  
  PaymentIntentResult({
    required this.success,
    this.clientSecret,
    this.paymentIntentId,
    this.error,
  });
}

class TestCard {
  final String number;
  final String brand;
  final String description;
  final String expiryMonth;
  final String expiryYear;
  final String cvv;
  
  TestCard({
    required this.number,
    required this.brand,
    required this.description,
    required this.expiryMonth,
    required this.expiryYear,
    required this.cvv,
  });
}
