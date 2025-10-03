import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';

class PaymentMethod {
  final String id;
  final String type; // 'card', 'paypal', 'apple_pay', etc.
  final String cardNumber;
  final String cardHolder;
  final String expiryDate;
  final String cvv;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PaymentMethod({
    required this.id,
    required this.type,
    required this.cardNumber,
    required this.cardHolder,
    required this.expiryDate,
    required this.cvv,
    this.isDefault = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'cardNumber': cardNumber,
      'cardHolder': cardHolder,
      'expiryDate': expiryDate,
      'cvv': cvv,
      'isDefault': isDefault,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PaymentMethod.fromMap(Map<String, dynamic> map) {
    return PaymentMethod(
      id: map['id'] ?? '',
      type: map['type'] ?? 'card',
      cardNumber: map['cardNumber'] ?? '',
      cardHolder: map['cardHolder'] ?? '',
      expiryDate: map['expiryDate'] ?? '',
      cvv: map['cvv'] ?? '',
      isDefault: map['isDefault'] ?? false,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] ?? 0),
    );
  }

  PaymentMethod copyWith({
    String? id,
    String? type,
    String? cardNumber,
    String? cardHolder,
    String? expiryDate,
    String? cvv,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PaymentMethod(
      id: id ?? this.id,
      type: type ?? this.type,
      cardNumber: cardNumber ?? this.cardNumber,
      cardHolder: cardHolder ?? this.cardHolder,
      expiryDate: expiryDate ?? this.expiryDate,
      cvv: cvv ?? this.cvv,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class PaymentMethodsProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  
  List<PaymentMethod> _paymentMethods = [];
  bool _isLoading = false;
  String? _error;

  List<PaymentMethod> get paymentMethods => _paymentMethods;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Load user's payment methods
  Future<void> loadPaymentMethods(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      // In a real app, you would load from Firestore
      // _paymentMethods = await _firestoreService.getUserPaymentMethods(userId);
      
      // For now, return empty list
      _paymentMethods = [];
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Add new payment method
  Future<void> addPaymentMethod(String userId, PaymentMethod paymentMethod) async {
    _setLoading(true);
    _clearError();

    try {
      // If this is the first payment method, make it default
      if (_paymentMethods.isEmpty) {
        paymentMethod = paymentMethod.copyWith(isDefault: true);
      }

      _paymentMethods.add(paymentMethod);
      
      // In a real app, you would save to Firestore
      // await _firestoreService.addPaymentMethod(userId, paymentMethod);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Update payment method
  Future<void> updatePaymentMethod(String userId, PaymentMethod paymentMethod) async {
    _setLoading(true);
    _clearError();

    try {
      final index = _paymentMethods.indexWhere((method) => method.id == paymentMethod.id);
      if (index != -1) {
        _paymentMethods[index] = paymentMethod;
        
        // In a real app, you would update in Firestore
        // await _firestoreService.updatePaymentMethod(userId, paymentMethod);
      }
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Delete payment method
  Future<void> deletePaymentMethod(String userId, String paymentMethodId) async {
    _setLoading(true);
    _clearError();

    try {
      _paymentMethods.removeWhere((method) => method.id == paymentMethodId);
      
      // If we deleted the default payment method, make the first remaining one default
      if (_paymentMethods.isNotEmpty && !_paymentMethods.any((method) => method.isDefault)) {
        _paymentMethods[0] = _paymentMethods[0].copyWith(isDefault: true);
      }
      
      // In a real app, you would delete from Firestore
      // await _firestoreService.deletePaymentMethod(userId, paymentMethodId);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Set default payment method
  Future<void> setDefaultPaymentMethod(String userId, String paymentMethodId) async {
    _setLoading(true);
    _clearError();

    try {
      // Remove default from all payment methods
      _paymentMethods = _paymentMethods.map((method) => method.copyWith(isDefault: false)).toList();
      
      // Set the selected payment method as default
      final index = _paymentMethods.indexWhere((method) => method.id == paymentMethodId);
      if (index != -1) {
        _paymentMethods[index] = _paymentMethods[index].copyWith(isDefault: true);
      }
      
      // In a real app, you would update in Firestore
      // await _firestoreService.setDefaultPaymentMethod(userId, paymentMethodId);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Get default payment method
  PaymentMethod? get defaultPaymentMethod {
    try {
      return _paymentMethods.firstWhere((method) => method.isDefault);
    } catch (e) {
      return _paymentMethods.isNotEmpty ? _paymentMethods.first : null;
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}
