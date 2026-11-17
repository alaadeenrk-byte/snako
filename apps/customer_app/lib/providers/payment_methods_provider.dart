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
      // Load from Firestore using PaymentMethodService
      final paymentMethodsData =
          await PaymentMethodService.getUserPaymentMethods(userId);

      // Convert Map data to PaymentMethod objects
      _paymentMethods =
          paymentMethodsData.map((data) {
            DateTime createdAt;
            DateTime updatedAt;

            if (data['createdAt'] is DateTime) {
              createdAt = data['createdAt'];
            } else if (data['createdAt'] is int) {
              createdAt = DateTime.fromMillisecondsSinceEpoch(
                data['createdAt'],
              );
            } else {
              createdAt = DateTime.now();
            }

            if (data['updatedAt'] is DateTime) {
              updatedAt = data['updatedAt'];
            } else if (data['updatedAt'] is int) {
              updatedAt = DateTime.fromMillisecondsSinceEpoch(
                data['updatedAt'],
              );
            } else {
              updatedAt = DateTime.now();
            }

            return PaymentMethod(
              id: data['id'] ?? '',
              type: data['type'] ?? 'card',
              cardNumber: data['cardNumber'] ?? '',
              cardHolder: data['cardHolder'] ?? '',
              expiryDate: data['expiryDate'] ?? '',
              cvv: data['cvv'] ?? '',
              isDefault: data['isDefault'] ?? false,
              createdAt: createdAt,
              updatedAt: updatedAt,
            );
          }).toList();

      print('Loaded ${_paymentMethods.length} payment methods from Firebase');
      for (var pm in _paymentMethods) {
        print('Payment Method: ${pm.cardHolder} - ${pm.cardNumber}');
      }

      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Add new payment method
  Future<void> addPaymentMethod(
    String userId,
    PaymentMethod paymentMethod,
  ) async {
    _setLoading(true);
    _clearError();

    try {
      // If this is the first payment method, make it default
      if (_paymentMethods.isEmpty) {
        paymentMethod = paymentMethod.copyWith(isDefault: true);
      }

      // Add to local list immediately for instant UI update
      _paymentMethods.add(paymentMethod);
      notifyListeners();

      // Save to Firestore using PaymentMethodService
      final paymentMethodData = {
        'type': paymentMethod.type,
        'cardNumber': paymentMethod.cardNumber,
        'cardHolder': paymentMethod.cardHolder,
        'expiryDate': paymentMethod.expiryDate,
        'cvv': paymentMethod.cvv,
        'isDefault': paymentMethod.isDefault,
        'createdAt': paymentMethod.createdAt,
        'updatedAt': paymentMethod.updatedAt,
      };
      final paymentMethodId = await PaymentMethodService.addPaymentMethod(
        userId,
        paymentMethodData,
      );

      if (paymentMethodId != null) {
        // Update the local payment method with the Firebase ID
        final index = _paymentMethods.indexOf(paymentMethod);
        if (index != -1) {
          _paymentMethods[index] = paymentMethod.copyWith(id: paymentMethodId);
          notifyListeners();
        }
      } else {
        // Remove from local list if Firebase save failed
        _paymentMethods.remove(paymentMethod);
        _setError('Failed to add payment method');
        notifyListeners();
      }
    } catch (e) {
      // Remove from local list if error occurred
      _paymentMethods.remove(paymentMethod);
      _setError(e.toString());
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // Update payment method
  Future<void> updatePaymentMethod(
    String userId,
    PaymentMethod paymentMethod,
  ) async {
    _setLoading(true);
    _clearError();

    try {
      // Update in Firestore using PaymentMethodService
      final paymentMethodData = {
        'id': paymentMethod.id,
        'type': paymentMethod.type,
        'cardNumber': paymentMethod.cardNumber,
        'cardHolder': paymentMethod.cardHolder,
        'expiryDate': paymentMethod.expiryDate,
        'cvv': paymentMethod.cvv,
        'isDefault': paymentMethod.isDefault,
        'createdAt': paymentMethod.createdAt,
        'updatedAt': paymentMethod.updatedAt,
      };
      final success = await PaymentMethodService.updatePaymentMethod(
        userId,
        paymentMethodData,
      );

      if (success) {
        // Reload payment methods to get the updated list
        await loadPaymentMethods(userId);
      } else {
        _setError('Failed to update payment method');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Delete payment method
  Future<void> deletePaymentMethod(
    String userId,
    String paymentMethodId,
  ) async {
    _setLoading(true);
    _clearError();

    try {
      // Delete from Firestore using PaymentMethodService
      final success = await PaymentMethodService.deletePaymentMethod(
        userId,
        paymentMethodId,
      );

      if (success) {
        // Reload payment methods to get the updated list
        await loadPaymentMethods(userId);
      } else {
        _setError('Failed to delete payment method');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // Set default payment method
  Future<void> setDefaultPaymentMethod(
    String userId,
    String paymentMethodId,
  ) async {
    _setLoading(true);
    _clearError();

    try {
      // Set default in Firestore using PaymentMethodService
      final success = await PaymentMethodService.setDefaultPaymentMethod(
        userId,
        paymentMethodId,
      );

      if (success) {
        // Reload payment methods to get the updated list
        await loadPaymentMethods(userId);
      } else {
        _setError('Failed to set default payment method');
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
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
