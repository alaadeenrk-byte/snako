import 'dart:convert';
import 'package:http/http.dart' as http;

class SimplePaymentService {
  // Stripe configuration
  // WARNING: These are placeholder keys. Replace with actual keys from Stripe Dashboard.
  // In production, use a gitignored local config file instead.
  static const String _publishableKey = 'pk_test_YOUR_STRIPE_PUBLISHABLE_KEY_HERE';
  static const String _secretKey = 'sk_test_YOUR_STRIPE_SECRET_KEY_HERE';
  static const String _baseUrl = 'https://api.stripe.com/v1';
  
  // In production, the secret key should NEVER be stored in the client app
  // All server-side operations should be done on the backend server
  
  /// Initialize the payment service
  static Future<void> initialize() async {
    // No initialization needed for simple HTTP-based approach
  }
  
  /// Create a payment intent on your backend
  static Future<PaymentIntentResult> createPaymentIntent({
    required double amount,
    required String currency,
    required String customerEmail,
    String? description,
  }) async {
    try {
      // In production, this should be done on the backend server
      // For demo purposes, we'll simulate the backend call
      final response = await http.post(
        Uri.parse('$_baseUrl/payment_intents'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'amount': (amount * 100).round().toString(), // Convert to cents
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
  
  /// Process payment with card details
  static Future<PaymentResult> processPayment({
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
        return PaymentResult(
          success: false,
          transactionId: null,
          message: paymentMethodResult.message,
        );
      }
      
      // Step 2: Create payment intent
      final paymentIntentResult = await createPaymentIntent(
        amount: amount,
        currency: currency,
        customerEmail: customerEmail,
        description: description,
      );
      
      if (!paymentIntentResult.success) {
        return PaymentResult(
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
      return PaymentResult(
        success: false,
        transactionId: null,
        message: 'Payment processing error: $e',
      );
    }
  }
  
  /// Process payment with saved payment method
  static Future<PaymentResult> processPaymentWithSavedMethod({
    required double amount,
    required String currency,
    required String paymentMethodId,
    required String customerEmail,
    String? description,
  }) async {
    try {
      // Step 1: Create payment intent
      final paymentIntentResult = await createPaymentIntent(
        amount: amount,
        currency: currency,
        customerEmail: customerEmail,
        description: description,
      );
      
      if (!paymentIntentResult.success) {
        return PaymentResult(
          success: false,
          transactionId: null,
          message: paymentIntentResult.error ?? 'Failed to create payment intent',
        );
      }
      
      // Step 2: Confirm payment with saved method
      final paymentResult = await _confirmPayment(
        clientSecret: paymentIntentResult.clientSecret!,
        paymentMethodId: paymentMethodId,
      );
      
      return paymentResult;
    } catch (e) {
      return PaymentResult(
        success: false,
        transactionId: null,
        message: 'Payment processing error: $e',
      );
    }
  }
  
  /// Create payment method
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
          'Authorization': 'Bearer $_secretKey',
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
        message: 'Failed to create payment method: $e',
      );
    }
  }
  
  /// Confirm payment
  static Future<PaymentResult> _confirmPayment({
    required String clientSecret,
    required String paymentMethodId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/payment_intents/$clientSecret/confirm'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'payment_method': paymentMethodId,
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'succeeded') {
          return PaymentResult(
            success: true,
            transactionId: data['id'],
            message: 'Payment successful',
          );
        } else {
          return PaymentResult(
            success: false,
            transactionId: null,
            message: 'Payment failed: ${data['status']}',
          );
        }
      } else {
        final error = json.decode(response.body);
        return PaymentResult(
          success: false,
          transactionId: null,
          message: error['error']['message'] ?? 'Payment failed',
        );
      }
    } catch (e) {
      return PaymentResult(
        success: false,
        transactionId: null,
        message: 'Payment error: $e',
      );
    }
  }
  
  /// Refund payment
  static Future<RefundResult> refundPayment({
    required String paymentIntentId,
    double? amount, // If null, full refund
    String? reason,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/refunds'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'payment_intent': paymentIntentId,
          if (amount != null) 'amount': (amount * 100).round().toString(),
          if (reason != null) 'reason': reason,
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return RefundResult(
          success: true,
          refundId: data['id'],
          message: 'Refund processed successfully',
        );
      } else {
        final error = json.decode(response.body);
        return RefundResult(
          success: false,
          refundId: null,
          message: error['error']['message'] ?? 'Refund failed',
        );
      }
    } catch (e) {
      return RefundResult(
        success: false,
        refundId: null,
        message: 'Refund error: $e',
      );
    }
  }
  
  /// Get customer payment methods
  static Future<List<PaymentMethodInfo>> getCustomerPaymentMethods(String customerId) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/payment_methods?customer=$customerId&type=card'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final paymentMethods = <PaymentMethodInfo>[];
        
        for (final pm in data['data']) {
          paymentMethods.add(PaymentMethodInfo(
            id: pm['id'],
            type: pm['type'],
            last4: pm['card']['last4'],
            brand: pm['card']['brand'],
            expiryMonth: pm['card']['exp_month'],
            expiryYear: pm['card']['exp_year'],
            isDefault: pm['id'] == data['data'].first['id'], // First one is default
          ));
        }
        
        return paymentMethods;
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }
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

class PaymentResult {
  final bool success;
  final String? transactionId;
  final String message;
  
  PaymentResult({
    required this.success,
    this.transactionId,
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

class RefundResult {
  final bool success;
  final String? refundId;
  final String message;
  
  RefundResult({
    required this.success,
    this.refundId,
    required this.message,
  });
}

class PaymentMethodInfo {
  final String id;
  final String type;
  final String last4;
  final String brand;
  final int expiryMonth;
  final int expiryYear;
  final bool isDefault;
  
  PaymentMethodInfo({
    required this.id,
    required this.type,
    required this.last4,
    required this.brand,
    required this.expiryMonth,
    required this.expiryYear,
    required this.isDefault,
  });
}









