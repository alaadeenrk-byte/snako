import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;

/// Simple order service for basic functionality
class SimpleOrderService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Create a new order
  static Future<String> createOrder(models.Order order) async {
    try {
      final docRef = await _firestore.collection('orders').add(order.toFirestore());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create order: $e');
    }
  }

  /// Get order by ID
  static Future<models.Order?> getOrder(String orderId) async {
    try {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists) {
        return models.Order.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get order: $e');
    }
  }

  /// Update order status
  static Future<void> updateOrderStatus(String orderId, String status) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update order status: $e');
    }
  }

  /// Get orders for customer
  static Future<List<models.Order>> getCustomerOrders(String customerId) async {
    try {
      final snapshot = await _firestore
          .collection('orders')
          .where('customerId', isEqualTo: customerId)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      return snapshot.docs
          .map((doc) => models.Order.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get customer orders: $e');
    }
  }

  /// Get orders for restaurant
  static Future<List<models.Order>> getRestaurantOrders(String restaurantId) async {
    try {
      final snapshot = await _firestore
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      return snapshot.docs
          .map((doc) => models.Order.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get restaurant orders: $e');
    }
  }

  /// Get available orders for driver
  static Future<List<models.Order>> getAvailableOrders() async {
    try {
      final snapshot = await _firestore
          .collection('orders')
          .where('driverId', isNull: true)
          .where('status', isEqualTo: 'confirmed')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      return snapshot.docs
          .map((doc) => models.Order.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get available orders: $e');
    }
  }

  /// Assign driver to order
  static Future<void> assignDriver(String orderId, String driverId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'driverId': driverId,
        'status': 'confirmed',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to assign driver: $e');
    }
  }

  /// Complete order
  static Future<void> completeOrder(String orderId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'delivered',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to complete order: $e');
    }
  }
}





