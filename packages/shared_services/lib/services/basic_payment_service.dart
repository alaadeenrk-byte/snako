import 'dart:convert';
import 'package:http/http.dart' as http;

class BasicPaymentService {
  // Basic payment service for demonstration
  // In production, this would integrate with real payment processors
  
  /// Initialize the payment service
  static Future<void> initialize() async {
    // No initialization needed for basic implementation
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
      // Simulate payment processing delay
      await Future.delayed(const Duration(seconds: 2));
      
      // Basic validation
      if (cardNumber.length < 16) {
        return PaymentResult(
          success: false,
          transactionId: null,
          message: 'Invalid card number',
        );
      }
      
      if (cvv.length < 3) {
        return PaymentResult(
          success: false,
          transactionId: null,
          message: 'Invalid CVV',
        );
      }
      
      // Simulate payment success (90% success rate for demo)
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
          message: 'Payment declined: Insufficient funds',
        );
      }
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
      // Simulate payment processing delay
      await Future.delayed(const Duration(seconds: 1));
      
      // Simulate payment success (95% success rate for saved methods)
      final random = DateTime.now().millisecondsSinceEpoch % 20;
      final isSuccess = random < 19; // 95% success rate
      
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
          message: 'Payment declined: Card expired',
        );
      }
    } catch (e) {
      return PaymentResult(
        success: false,
        transactionId: null,
        message: 'Payment processing error: $e',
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
  
  /// Get customer payment methods
  static Future<List<PaymentMethodInfo>> getCustomerPaymentMethods(String customerId) async {
    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 1));
      
      // Return empty list - no hardcoded payment methods
      // Users must add their own payment methods
      return [];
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

