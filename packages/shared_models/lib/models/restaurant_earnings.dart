import 'package:cloud_firestore/cloud_firestore.dart';

class RestaurantEarnings {
  final String id;
  final String restaurantId;
  final double totalEarnings;
  final double todayEarnings;
  final double thisWeekEarnings;
  final double thisMonthEarnings;
  final int totalOrders;
  final int todayOrders;
  final int thisWeekOrders;
  final int thisMonthOrders;
  final double averageOrderValue;
  final double totalTaxCollected;
  final double totalDeliveryFees;
  final DateTime lastUpdated;
  final DateTime createdAt;

  const RestaurantEarnings({
    required this.id,
    required this.restaurantId,
    this.totalEarnings = 0.0,
    this.todayEarnings = 0.0,
    this.thisWeekEarnings = 0.0,
    this.thisMonthEarnings = 0.0,
    this.totalOrders = 0,
    this.todayOrders = 0,
    this.thisWeekOrders = 0,
    this.thisMonthOrders = 0,
    this.averageOrderValue = 0.0,
    this.totalTaxCollected = 0.0,
    this.totalDeliveryFees = 0.0,
    required this.lastUpdated,
    required this.createdAt,
  });

  factory RestaurantEarnings.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return RestaurantEarnings(
      id: doc.id,
      restaurantId: data['restaurantId'] ?? '',
      totalEarnings: (data['totalEarnings'] ?? 0.0).toDouble(),
      todayEarnings: (data['todayEarnings'] ?? 0.0).toDouble(),
      thisWeekEarnings: (data['thisWeekEarnings'] ?? 0.0).toDouble(),
      thisMonthEarnings: (data['thisMonthEarnings'] ?? 0.0).toDouble(),
      totalOrders: data['totalOrders'] ?? 0,
      todayOrders: data['todayOrders'] ?? 0,
      thisWeekOrders: data['thisWeekOrders'] ?? 0,
      thisMonthOrders: data['thisMonthOrders'] ?? 0,
      averageOrderValue: (data['averageOrderValue'] ?? 0.0).toDouble(),
      totalTaxCollected: (data['totalTaxCollected'] ?? 0.0).toDouble(),
      totalDeliveryFees: (data['totalDeliveryFees'] ?? 0.0).toDouble(),
      lastUpdated: (data['lastUpdated'] as Timestamp).toDate(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'restaurantId': restaurantId,
      'totalEarnings': totalEarnings,
      'todayEarnings': todayEarnings,
      'thisWeekEarnings': thisWeekEarnings,
      'thisMonthEarnings': thisMonthEarnings,
      'totalOrders': totalOrders,
      'todayOrders': todayOrders,
      'thisWeekOrders': thisWeekOrders,
      'thisMonthOrders': thisMonthOrders,
      'averageOrderValue': averageOrderValue,
      'totalTaxCollected': totalTaxCollected,
      'totalDeliveryFees': totalDeliveryFees,
      'lastUpdated': Timestamp.fromDate(lastUpdated),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  RestaurantEarnings copyWith({
    String? id,
    String? restaurantId,
    double? totalEarnings,
    double? todayEarnings,
    double? thisWeekEarnings,
    double? thisMonthEarnings,
    int? totalOrders,
    int? todayOrders,
    int? thisWeekOrders,
    int? thisMonthOrders,
    double? averageOrderValue,
    double? totalTaxCollected,
    double? totalDeliveryFees,
    DateTime? lastUpdated,
    DateTime? createdAt,
  }) {
    return RestaurantEarnings(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      totalEarnings: totalEarnings ?? this.totalEarnings,
      todayEarnings: todayEarnings ?? this.todayEarnings,
      thisWeekEarnings: thisWeekEarnings ?? this.thisWeekEarnings,
      thisMonthEarnings: thisMonthEarnings ?? this.thisMonthEarnings,
      totalOrders: totalOrders ?? this.totalOrders,
      todayOrders: todayOrders ?? this.todayOrders,
      thisWeekOrders: thisWeekOrders ?? this.thisWeekOrders,
      thisMonthOrders: thisMonthOrders ?? this.thisMonthOrders,
      averageOrderValue: averageOrderValue ?? this.averageOrderValue,
      totalTaxCollected: totalTaxCollected ?? this.totalTaxCollected,
      totalDeliveryFees: totalDeliveryFees ?? this.totalDeliveryFees,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
