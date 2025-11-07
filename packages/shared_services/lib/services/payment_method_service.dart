import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentMethodService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get user's payment methods
  static Future<List<Map<String, dynamic>>> getUserPaymentMethods(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .orderBy('createdAt', descending: true)
          .get();

      final paymentMethods = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'type': data['type'] ?? 'card',
          'cardNumber': data['cardNumber'] ?? '',
          'cardHolder': data['cardHolder'] ?? '',
          'expiryDate': data['expiryDate'] ?? '',
          'cvv': data['cvv'] ?? '',
          'isDefault': data['isDefault'] ?? false,
          'createdAt': (data['createdAt'] as Timestamp).toDate(),
          'updatedAt': (data['updatedAt'] as Timestamp).toDate(),
        };
      }).toList();

      print('Found ${paymentMethods.length} payment methods for user: $userId');
      return paymentMethods;
    } catch (e) {
      print('Error getting user payment methods: $e');
      return [];
    }
  }

  /// Add new payment method
  static Future<String?> addPaymentMethod(String userId, Map<String, dynamic> paymentMethodData) async {
    try {
      // If this payment method is being set as default, clear other defaults
      if (paymentMethodData['isDefault'] == true) {
        await _clearDefaultPaymentMethods(userId);
      }

      final docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .add({
        'type': paymentMethodData['type'],
        'cardNumber': paymentMethodData['cardNumber'],
        'cardHolder': paymentMethodData['cardHolder'],
        'expiryDate': paymentMethodData['expiryDate'],
        'cvv': paymentMethodData['cvv'],
        'isDefault': paymentMethodData['isDefault'],
        'createdAt': Timestamp.fromDate(paymentMethodData['createdAt']),
        'updatedAt': Timestamp.fromDate(paymentMethodData['updatedAt']),
      });

      print('Payment method added successfully with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('Error adding payment method: $e');
      return null;
    }
  }

  /// Update payment method
  static Future<bool> updatePaymentMethod(String userId, Map<String, dynamic> paymentMethodData) async {
    try {
      // If this payment method is being set as default, clear other defaults
      if (paymentMethodData['isDefault'] == true) {
        await _clearDefaultPaymentMethods(userId);
      }

      await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .doc(paymentMethodData['id'])
          .update({
        'type': paymentMethodData['type'],
        'cardNumber': paymentMethodData['cardNumber'],
        'cardHolder': paymentMethodData['cardHolder'],
        'expiryDate': paymentMethodData['expiryDate'],
        'cvv': paymentMethodData['cvv'],
        'isDefault': paymentMethodData['isDefault'],
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return true;
    } catch (e) {
      print('Error updating payment method: $e');
      return false;
    }
  }

  /// Delete payment method
  static Future<bool> deletePaymentMethod(String userId, String paymentMethodId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .doc(paymentMethodId)
          .delete();

      return true;
    } catch (e) {
      print('Error deleting payment method: $e');
      return false;
    }
  }

  /// Set default payment method
  static Future<bool> setDefaultPaymentMethod(String userId, String paymentMethodId) async {
    try {
      // Clear all default flags
      await _clearDefaultPaymentMethods(userId);

      // Set this payment method as default
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .doc(paymentMethodId)
          .update({
        'isDefault': true,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return true;
    } catch (e) {
      print('Error setting default payment method: $e');
      return false;
    }
  }

  /// Get default payment method
  static Future<Map<String, dynamic>?> getDefaultPaymentMethod(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('paymentMethods')
          .where('isDefault', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        final data = doc.data();
        return {
          'id': doc.id,
          'type': data['type'] ?? 'card',
          'cardNumber': data['cardNumber'] ?? '',
          'cardHolder': data['cardHolder'] ?? '',
          'expiryDate': data['expiryDate'] ?? '',
          'cvv': data['cvv'] ?? '',
          'isDefault': data['isDefault'] ?? false,
          'createdAt': (data['createdAt'] as Timestamp).toDate(),
          'updatedAt': (data['updatedAt'] as Timestamp).toDate(),
        };
      }
      return null;
    } catch (e) {
      print('Error getting default payment method: $e');
      return null;
    }
  }

  /// Clear all default payment methods
  static Future<void> _clearDefaultPaymentMethods(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('paymentMethods')
        .where('isDefault', isEqualTo: true)
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'isDefault': false,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    }
    await batch.commit();
  }
}
