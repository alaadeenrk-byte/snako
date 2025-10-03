import 'dart:convert';
import 'package:http/http.dart' as http;

class PaymentService {
  // For demo purposes, we'll simulate real payment processing
  // In production, you would integrate with Stripe, PayPal, etc.
  
  static const String _baseUrl = 'https://api.stripe.com/v1';
  static const String _testApiKey = 'sk_test_...'; // Replace with real API key
  
  /// Process payment with Stripe
  static Future<PaymentResult> processPayment({
    required double amount,
    required String currency,
    required String paymentMethodId,
    required String customerEmail,
    String? description,
  }) async {
    try {
      // In a real implementation, this would make actual API calls
      // For demo, we'll simulate the payment process
      
      // Simulate API call delay
      await Future.delayed(const Duration(seconds: 2));
      
      // Simulate payment success/failure (90% success rate for demo)
      final random = DateTime.now().millisecondsSinceEpoch % 10;
      final isSuccess = random < 9; // 90% success rate
      
      if (isSuccess) {
        return PaymentResult(
          success: true,
          transactionId: 'txn_${DateTime.now().millisecondsSinceEpoch}',
          message: 'Payment processed successfully',
        );
      } else {
        return PaymentResult(
          success: false,
          transactionId: null,
          message: 'Payment failed: Insufficient funds',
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
  
  /// Create payment intent (Stripe)
  static Future<PaymentIntentResult> createPaymentIntent({
    required double amount,
    required String currency,
    required String customerEmail,
    String? description,
  }) async {
    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 1));
      
      return PaymentIntentResult(
        success: true,
        clientSecret: 'pi_${DateTime.now().millisecondsSinceEpoch}_secret_...',
        paymentIntentId: 'pi_${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (e) {
      return PaymentIntentResult(
        success: false,
        clientSecret: null,
        paymentIntentId: null,
        error: e.toString(),
      );
    }
  }
  
  /// Refund payment
  static Future<RefundResult> refundPayment({
    required String transactionId,
    double? amount, // If null, full refund
    String? reason,
  }) async {
    try {
      // Simulate refund process
      await Future.delayed(const Duration(seconds: 2));
      
      return RefundResult(
        success: true,
        refundId: 're_${DateTime.now().millisecondsSinceEpoch}',
        message: 'Refund processed successfully',
      );
    } catch (e) {
      return RefundResult(
        success: false,
        refundId: null,
        message: 'Refund failed: $e',
      );
    }
  }
  
  /// Get payment methods for customer
  static Future<List<PaymentMethodInfo>> getCustomerPaymentMethods(String customerId) async {
    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 1));
      
      // Return mock payment methods
      return [
        PaymentMethodInfo(
          id: 'pm_1',
          type: 'card',
          last4: '4242',
          brand: 'visa',
          expiryMonth: 12,
          expiryYear: 2025,
          isDefault: true,
        ),
        PaymentMethodInfo(
          id: 'pm_2',
          type: 'card',
          last4: '5555',
          brand: 'mastercard',
          expiryMonth: 8,
          expiryYear: 2026,
          isDefault: false,
        ),
      ];
    } catch (e) {
      return [];
    }
  }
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
