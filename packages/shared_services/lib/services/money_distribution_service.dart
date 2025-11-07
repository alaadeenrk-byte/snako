import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart';

class MoneyDistributionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  static const double DRIVER_FEE = 500.0; // 500 HUF to driver
  
  /// Calculate money distribution for an order
  static Map<String, double> calculateDistribution(double orderTotal) {
    final driverAmount = DRIVER_FEE;
    final restaurantAmount = orderTotal - driverAmount;
    
    return {
      'driverAmount': driverAmount,
      'restaurantAmount': restaurantAmount,
      'total': orderTotal,
    };
  }
  
  /// Record money distribution in Firestore
  Future<void> recordDistribution({
    required String orderId,
    required String driverId,
    required String restaurantId,
    required double orderTotal,
    required String customerId,
  }) async {
    try {
      final distribution = calculateDistribution(orderTotal);
      
      // Create earnings record
      final earningsData = {
        'orderId': orderId,
        'driverId': driverId,
        'restaurantId': restaurantId,
        'customerId': customerId,
        'orderTotal': orderTotal,
        'driverAmount': distribution['driverAmount'],
        'restaurantAmount': distribution['restaurantAmount'],
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'pending', // pending, completed, cancelled
      };
      
      // Save to earnings collection
      await _firestore.collection('earnings').add(earningsData);
      
      // Update driver earnings
      await _updateDriverEarnings(driverId, distribution['driverAmount']!);
      
      // Update restaurant earnings
      await _updateRestaurantEarnings(restaurantId, distribution['restaurantAmount']!);
      
    } catch (e) {
      throw Exception('Failed to record money distribution: $e');
    }
  }
  
  /// Update driver earnings
  Future<void> _updateDriverEarnings(String driverId, double amount) async {
    try {
      final driverRef = _firestore.collection('drivers').doc(driverId);
      
      await _firestore.runTransaction((transaction) async {
        final driverDoc = await transaction.get(driverRef);
        
        if (driverDoc.exists) {
          final currentEarnings = (driverDoc.data()?['totalEarnings'] ?? 0.0).toDouble();
          final newEarnings = currentEarnings + amount;
          
          transaction.update(driverRef, {
            'totalEarnings': newEarnings,
            'lastEarningDate': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      throw Exception('Failed to update driver earnings: $e');
    }
  }
  
  /// Update restaurant earnings
  Future<void> _updateRestaurantEarnings(String restaurantId, double amount) async {
    try {
      final restaurantRef = _firestore.collection('restaurants').doc(restaurantId);
      
      await _firestore.runTransaction((transaction) async {
        final restaurantDoc = await transaction.get(restaurantRef);
        
        if (restaurantDoc.exists) {
          final currentEarnings = (restaurantDoc.data()?['totalEarnings'] ?? 0.0).toDouble();
          final newEarnings = currentEarnings + amount;
          
          transaction.update(restaurantRef, {
            'totalEarnings': newEarnings,
            'lastEarningDate': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      throw Exception('Failed to update restaurant earnings: $e');
    }
  }
  
  /// Get driver earnings
  Future<Map<String, dynamic>> getDriverEarnings(String driverId) async {
    try {
      final driverDoc = await _firestore.collection('drivers').doc(driverId).get();
      
      if (driverDoc.exists) {
        final data = driverDoc.data()!;
        return {
          'totalEarnings': data['totalEarnings'] ?? 0.0,
          'lastEarningDate': data['lastEarningDate'],
        };
      }
      
      return {
        'totalEarnings': 0.0,
        'lastEarningDate': null,
      };
    } catch (e) {
      throw Exception('Failed to get driver earnings: $e');
    }
  }
  
  /// Get restaurant earnings
  Future<Map<String, dynamic>> getRestaurantEarnings(String restaurantId) async {
    try {
      final restaurantDoc = await _firestore.collection('restaurants').doc(restaurantId).get();
      
      if (restaurantDoc.exists) {
        final data = restaurantDoc.data()!;
        return {
          'totalEarnings': data['totalEarnings'] ?? 0.0,
          'lastEarningDate': data['lastEarningDate'],
        };
      }
      
      return {
        'totalEarnings': 0.0,
        'lastEarningDate': null,
      };
    } catch (e) {
      throw Exception('Failed to get restaurant earnings: $e');
    }
  }
  
  /// Get earnings history for a driver
  Future<List<Map<String, dynamic>>> getDriverEarningsHistory(String driverId) async {
    try {
      final snapshot = await _firestore
          .collection('earnings')
          .where('driverId', isEqualTo: driverId)
          .orderBy('createdAt', descending: true)
          .get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    } catch (e) {
      throw Exception('Failed to get driver earnings history: $e');
    }
  }
  
  /// Get earnings history for a restaurant
  Future<List<Map<String, dynamic>>> getRestaurantEarningsHistory(String restaurantId) async {
    try {
      final snapshot = await _firestore
          .collection('earnings')
          .where('restaurantId', isEqualTo: restaurantId)
          .orderBy('createdAt', descending: true)
          .get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();
    } catch (e) {
      throw Exception('Failed to get restaurant earnings history: $e');
    }
  }
}