import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;

class EarningsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Driver Earnings Methods
  Future<void> updateDriverEarnings(String driverId, double deliveryFee) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: today.weekday - 1));
      final monthStart = DateTime(now.year, now.month, 1);

      // Get or create driver earnings document
      final earningsDoc = await _firestore
          .collection('driverEarnings')
          .doc(driverId)
          .get();

      models.DriverEarnings earnings;
      if (earningsDoc.exists) {
        earnings = models.DriverEarnings.fromFirestore(earningsDoc);
      } else {
        earnings = models.DriverEarnings(
          id: driverId,
          driverId: driverId,
          createdAt: now,
          lastUpdated: now,
        );
      }

      // Update earnings
      final updatedEarnings = earnings.copyWith(
        totalEarnings: earnings.totalEarnings + deliveryFee,
        totalDeliveries: earnings.totalDeliveries + 1,
        lastUpdated: now,
      );

      // Update daily earnings
      if (earnings.lastUpdated.isAfter(today)) {
        updatedEarnings.copyWith(
          todayEarnings: earnings.todayEarnings + deliveryFee,
          todayDeliveries: earnings.todayDeliveries + 1,
        );
      } else {
        updatedEarnings.copyWith(
          todayEarnings: deliveryFee,
          todayDeliveries: 1,
        );
      }

      // Update weekly earnings
      if (earnings.lastUpdated.isAfter(weekStart)) {
        updatedEarnings.copyWith(
          thisWeekEarnings: earnings.thisWeekEarnings + deliveryFee,
          thisWeekDeliveries: earnings.thisWeekDeliveries + 1,
        );
      } else {
        updatedEarnings.copyWith(
          thisWeekEarnings: deliveryFee,
          thisWeekDeliveries: 1,
        );
      }

      // Update monthly earnings
      if (earnings.lastUpdated.isAfter(monthStart)) {
        updatedEarnings.copyWith(
          thisMonthEarnings: earnings.thisMonthEarnings + deliveryFee,
          thisMonthDeliveries: earnings.thisMonthDeliveries + 1,
        );
      } else {
        updatedEarnings.copyWith(
          thisMonthEarnings: deliveryFee,
          thisMonthDeliveries: 1,
        );
      }

      // Calculate average delivery fee
      final averageFee = updatedEarnings.totalEarnings / updatedEarnings.totalDeliveries;
      updatedEarnings.copyWith(averageDeliveryFee: averageFee);

      // Save to Firestore
      await _firestore
          .collection('driverEarnings')
          .doc(driverId)
          .set(updatedEarnings.toFirestore());
    } catch (e) {
      throw Exception('Failed to update driver earnings: $e');
    }
  }

  Future<models.DriverEarnings?> getDriverEarnings(String driverId) async {
    try {
      final doc = await _firestore
          .collection('driverEarnings')
          .doc(driverId)
          .get();
      
      if (doc.exists) {
        return models.DriverEarnings.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get driver earnings: $e');
    }
  }

  // Restaurant Earnings Methods
  Future<void> updateRestaurantEarnings(String restaurantId, double orderValue, double tax, double deliveryFee) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: today.weekday - 1));
      final monthStart = DateTime(now.year, now.month, 1);

      // Get or create restaurant earnings document
      final earningsDoc = await _firestore
          .collection('restaurantEarnings')
          .doc(restaurantId)
          .get();

      models.RestaurantEarnings earnings;
      if (earningsDoc.exists) {
        earnings = models.RestaurantEarnings.fromFirestore(earningsDoc);
      } else {
        earnings = models.RestaurantEarnings(
          id: restaurantId,
          restaurantId: restaurantId,
          createdAt: now,
          lastUpdated: now,
        );
      }

      // Calculate restaurant earnings (order value - delivery fee)
      final restaurantEarnings = orderValue - deliveryFee;

      // Update earnings
      final updatedEarnings = earnings.copyWith(
        totalEarnings: earnings.totalEarnings + restaurantEarnings,
        totalTaxCollected: earnings.totalTaxCollected + tax,
        totalDeliveryFees: earnings.totalDeliveryFees + deliveryFee,
        totalOrders: earnings.totalOrders + 1,
        lastUpdated: now,
      );

      // Update daily earnings
      if (earnings.lastUpdated.isAfter(today)) {
        updatedEarnings.copyWith(
          todayEarnings: earnings.todayEarnings + restaurantEarnings,
          todayOrders: earnings.todayOrders + 1,
        );
      } else {
        updatedEarnings.copyWith(
          todayEarnings: restaurantEarnings,
          todayOrders: 1,
        );
      }

      // Update weekly earnings
      if (earnings.lastUpdated.isAfter(weekStart)) {
        updatedEarnings.copyWith(
          thisWeekEarnings: earnings.thisWeekEarnings + restaurantEarnings,
          thisWeekOrders: earnings.thisWeekOrders + 1,
        );
      } else {
        updatedEarnings.copyWith(
          thisWeekEarnings: restaurantEarnings,
          thisWeekOrders: 1,
        );
      }

      // Update monthly earnings
      if (earnings.lastUpdated.isAfter(monthStart)) {
        updatedEarnings.copyWith(
          thisMonthEarnings: earnings.thisMonthEarnings + restaurantEarnings,
          thisMonthOrders: earnings.thisMonthOrders + 1,
        );
      } else {
        updatedEarnings.copyWith(
          thisMonthEarnings: restaurantEarnings,
          thisMonthOrders: 1,
        );
      }

      // Calculate average order value
      final averageOrderValue = updatedEarnings.totalEarnings / updatedEarnings.totalOrders;
      updatedEarnings.copyWith(averageOrderValue: averageOrderValue);

      // Save to Firestore
      await _firestore
          .collection('restaurantEarnings')
          .doc(restaurantId)
          .set(updatedEarnings.toFirestore());
    } catch (e) {
      throw Exception('Failed to update restaurant earnings: $e');
    }
  }

  Future<models.RestaurantEarnings?> getRestaurantEarnings(String restaurantId) async {
    try {
      final doc = await _firestore
          .collection('restaurantEarnings')
          .doc(restaurantId)
          .get();
      
      if (doc.exists) {
        return models.RestaurantEarnings.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get restaurant earnings: $e');
    }
  }

  // Process order completion and update all earnings
  Future<void> processOrderCompletion(models.Order order) async {
    try {
      if (order.driverId != null) {
        // Update driver earnings with delivery fee
        await updateDriverEarnings(order.driverId!, order.deliveryFee);
      }

      // Update restaurant earnings
      await updateRestaurantEarnings(
        order.restaurantId,
        order.subtotal,
        order.tax,
        order.deliveryFee,
      );
    } catch (e) {
      throw Exception('Failed to process order completion: $e');
    }
  }
}
