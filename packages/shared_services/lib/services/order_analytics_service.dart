import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_models/shared_models.dart' as models;
import 'package:shared_models/models/order.dart' as OrderModel;

/// Order analytics service for tracking and analyzing order data
class OrderAnalyticsService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Track order creation
  static Future<void> trackOrderCreation(OrderModel.Order order) async {
    try {
      await _firestore.collection('order_analytics').add({
        'orderId': order.id,
        'event': 'order_created',
        'customerId': order.customerId,
        'restaurantId': order.restaurantId,
        'totalAmount': order.total,
        'itemCount': order.items.length,
        'timestamp': FieldValue.serverTimestamp(),
        'date': _getDateString(DateTime.now()),
        'hour': DateTime.now().hour,
        'dayOfWeek': DateTime.now().weekday,
      });
    } catch (e) {
      print('Error tracking order creation: $e');
    }
  }

  /// Track order status change
  static Future<void> trackOrderStatusChange({
    required String orderId,
    required models.OrderStatus oldStatus,
    required models.OrderStatus newStatus,
    required String updatedBy,
    required String userType,
  }) async {
    try {
      await _firestore.collection('order_analytics').add({
        'orderId': orderId,
        'event': 'status_change',
        'oldStatus': oldStatus.toString().split('.').last,
        'newStatus': newStatus.toString().split('.').last,
        'updatedBy': updatedBy,
        'userType': userType,
        'timestamp': FieldValue.serverTimestamp(),
        'date': _getDateString(DateTime.now()),
      });
    } catch (e) {
      print('Error tracking status change: $e');
    }
  }

  /// Track order completion
  static Future<void> trackOrderCompletion(OrderModel.Order order) async {
    try {
      final deliveryTime = order.actualDeliveryTime != null
          ? order.actualDeliveryTime!.difference(order.createdAt).inMinutes
          : null;

      await _firestore.collection('order_analytics').add({
        'orderId': order.id,
        'event': 'order_completed',
        'customerId': order.customerId,
        'restaurantId': order.restaurantId,
        'driverId': order.driverId,
        'totalAmount': order.total,
        'deliveryTime': deliveryTime,
        'timestamp': FieldValue.serverTimestamp(),
        'date': _getDateString(DateTime.now()),
        'completionDate': _getDateString(order.actualDeliveryTime ?? DateTime.now()),
      });

      // Update restaurant analytics
      await _updateRestaurantAnalytics(order.restaurantId, order);
      
      // Update driver analytics
      if (order.driverId != null) {
        await _updateDriverAnalytics(order.driverId!, order);
      }
    } catch (e) {
      print('Error tracking order completion: $e');
    }
  }

  /// Track order cancellation
  static Future<void> trackOrderCancellation({
    required String orderId,
    required String cancelledBy,
    required String reason,
    required models.OrderStatus statusAtCancellation,
  }) async {
    try {
      await _firestore.collection('order_analytics').add({
        'orderId': orderId,
        'event': 'order_cancelled',
        'cancelledBy': cancelledBy,
        'reason': reason,
        'statusAtCancellation': statusAtCancellation.toString().split('.').last,
        'timestamp': FieldValue.serverTimestamp(),
        'date': _getDateString(DateTime.now()),
      });
    } catch (e) {
      print('Error tracking order cancellation: $e');
    }
  }

  /// Get restaurant analytics
  static Future<Map<String, dynamic>> getRestaurantAnalytics(
    String restaurantId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get order statistics
      final ordersSnapshot = await _firestore
          .collection('order_analytics')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('event', isEqualTo: 'order_created')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final completedSnapshot = await _firestore
          .collection('order_analytics')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('event', isEqualTo: 'order_completed')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final cancelledSnapshot = await _firestore
          .collection('order_analytics')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('event', isEqualTo: 'order_cancelled')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final totalOrders = ordersSnapshot.docs.length;
      final completedOrders = completedSnapshot.docs.length;
      final cancelledOrders = cancelledSnapshot.docs.length;
      final completionRate = totalOrders > 0 ? (completedOrders / totalOrders) * 100 : 0;
      final cancellationRate = totalOrders > 0 ? (cancelledOrders / totalOrders) * 100 : 0;

      // Calculate total revenue
      double totalRevenue = 0;
      for (final doc in completedSnapshot.docs) {
        final data = doc.data();
        totalRevenue += (data['totalAmount'] ?? 0).toDouble();
      }

      // Calculate average delivery time
      double totalDeliveryTime = 0;
      int deliveryTimeCount = 0;
      for (final doc in completedSnapshot.docs) {
        final data = doc.data();
        final deliveryTime = data['deliveryTime'];
        if (deliveryTime != null) {
          totalDeliveryTime += deliveryTime.toDouble();
          deliveryTimeCount++;
        }
      }
      final averageDeliveryTime = deliveryTimeCount > 0 ? totalDeliveryTime / deliveryTimeCount : 0;

      return {
        'totalOrders': totalOrders,
        'completedOrders': completedOrders,
        'cancelledOrders': cancelledOrders,
        'completionRate': completionRate,
        'cancellationRate': cancellationRate,
        'totalRevenue': totalRevenue,
        'averageDeliveryTime': averageDeliveryTime,
        'period': {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
        },
      };
    } catch (e) {
      print('Error getting restaurant analytics: $e');
      return {};
    }
  }

  /// Get driver analytics
  static Future<Map<String, dynamic>> getDriverAnalytics(
    String driverId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get completed orders
      final completedSnapshot = await _firestore
          .collection('order_analytics')
          .where('driverId', isEqualTo: driverId)
          .where('event', isEqualTo: 'order_completed')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final totalDeliveries = completedSnapshot.docs.length;
      double totalEarnings = 0;
      double totalDeliveryTime = 0;
      int deliveryTimeCount = 0;

      for (final doc in completedSnapshot.docs) {
        final data = doc.data();
        totalEarnings += (data['totalAmount'] ?? 0).toDouble() * 0.1; // 10% commission
        
        final deliveryTime = data['deliveryTime'];
        if (deliveryTime != null) {
          totalDeliveryTime += deliveryTime.toDouble();
          deliveryTimeCount++;
        }
      }

      final averageDeliveryTime = deliveryTimeCount > 0 ? totalDeliveryTime / deliveryTimeCount : 0;

      return {
        'totalDeliveries': totalDeliveries,
        'totalEarnings': totalEarnings,
        'averageDeliveryTime': averageDeliveryTime,
        'period': {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
        },
      };
    } catch (e) {
      print('Error getting driver analytics: $e');
      return {};
    }
  }

  /// Get customer analytics
  static Future<Map<String, dynamic>> getCustomerAnalytics(
    String customerId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get order statistics
      final ordersSnapshot = await _firestore
          .collection('order_analytics')
          .where('customerId', isEqualTo: customerId)
          .where('event', isEqualTo: 'order_created')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final completedSnapshot = await _firestore
          .collection('order_analytics')
          .where('customerId', isEqualTo: customerId)
          .where('event', isEqualTo: 'order_completed')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final totalOrders = ordersSnapshot.docs.length;
      final completedOrders = completedSnapshot.docs.length;
      double totalSpent = 0;

      for (final doc in completedSnapshot.docs) {
        final data = doc.data();
        totalSpent += (data['totalAmount'] ?? 0).toDouble();
      }

      return {
        'totalOrders': totalOrders,
        'completedOrders': completedOrders,
        'totalSpent': totalSpent,
        'averageOrderValue': completedOrders > 0 ? totalSpent / completedOrders : 0,
        'period': {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
        },
      };
    } catch (e) {
      print('Error getting customer analytics: $e');
      return {};
    }
  }

  /// Get system-wide analytics
  static Future<Map<String, dynamic>> getSystemAnalytics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      // Get all order events
      final ordersSnapshot = await _firestore
          .collection('order_analytics')
          .where('event', isEqualTo: 'order_created')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final completedSnapshot = await _firestore
          .collection('order_analytics')
          .where('event', isEqualTo: 'order_completed')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final cancelledSnapshot = await _firestore
          .collection('order_analytics')
          .where('event', isEqualTo: 'order_cancelled')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      final totalOrders = ordersSnapshot.docs.length;
      final completedOrders = completedSnapshot.docs.length;
      final cancelledOrders = cancelledSnapshot.docs.length;
      final completionRate = totalOrders > 0 ? (completedOrders / totalOrders) * 100 : 0;
      final cancellationRate = totalOrders > 0 ? (cancelledOrders / totalOrders) * 100 : 0;

      // Calculate total revenue
      double totalRevenue = 0;
      for (final doc in completedSnapshot.docs) {
        final data = doc.data();
        totalRevenue += (data['totalAmount'] ?? 0).toDouble();
      }

      return {
        'totalOrders': totalOrders,
        'completedOrders': completedOrders,
        'cancelledOrders': cancelledOrders,
        'completionRate': completionRate,
        'cancellationRate': cancellationRate,
        'totalRevenue': totalRevenue,
        'period': {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
        },
      };
    } catch (e) {
      print('Error getting system analytics: $e');
      return {};
    }
  }

  /// Get hourly order distribution
  static Future<List<Map<String, dynamic>>> getHourlyOrderDistribution({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 7));
      final end = endDate ?? DateTime.now();

      final snapshot = await _firestore
          .collection('order_analytics')
          .where('event', isEqualTo: 'order_created')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      // Group by hour
      Map<int, int> hourlyCount = {};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final hour = data['hour'] ?? 0;
        hourlyCount[hour] = (hourlyCount[hour] ?? 0) + 1;
      }

      // Convert to list
      List<Map<String, dynamic>> distribution = [];
      for (int hour = 0; hour < 24; hour++) {
        distribution.add({
          'hour': hour,
          'count': hourlyCount[hour] ?? 0,
        });
      }

      return distribution;
    } catch (e) {
      print('Error getting hourly distribution: $e');
      return [];
    }
  }

  /// Get daily order trends
  static Future<List<Map<String, dynamic>>> getDailyOrderTrends({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
      final end = endDate ?? DateTime.now();

      final snapshot = await _firestore
          .collection('order_analytics')
          .where('event', isEqualTo: 'order_created')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .get();

      // Group by date
      Map<String, int> dailyCount = {};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final date = data['date'] ?? '';
        dailyCount[date] = (dailyCount[date] ?? 0) + 1;
      }

      // Convert to list and sort by date
      List<Map<String, dynamic>> trends = dailyCount.entries
          .map((entry) => {
                'date': entry.key,
                'count': entry.value,
              })
          .toList();

      trends.sort((a, b) => a['date'].compareTo(b['date']));
      return trends;
    } catch (e) {
      print('Error getting daily trends: $e');
      return [];
    }
  }

  /// Private helper methods

  static Future<void> _updateRestaurantAnalytics(String restaurantId, OrderModel.Order order) async {
    try {
      await _firestore.collection('restaurant_stats').doc(restaurantId).set({
        'totalOrders': FieldValue.increment(1),
        'totalRevenue': FieldValue.increment(order.total),
        'lastOrderAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating restaurant analytics: $e');
    }
  }

  static Future<void> _updateDriverAnalytics(String driverId, OrderModel.Order order) async {
    try {
      await _firestore.collection('driver_stats').doc(driverId).set({
        'totalDeliveries': FieldValue.increment(1),
        'totalEarnings': FieldValue.increment(order.total * 0.1), // 10% commission
        'lastDeliveryAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating driver analytics: $e');
    }
  }

  static String _getDateString(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
