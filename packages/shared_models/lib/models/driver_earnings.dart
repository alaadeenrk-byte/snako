import 'package:cloud_firestore/cloud_firestore.dart';

class DriverEarnings {
  final String id;
  final String driverId;
  final double totalEarnings;
  final double todayEarnings;
  final double thisWeekEarnings;
  final double thisMonthEarnings;
  final int totalDeliveries;
  final int todayDeliveries;
  final int thisWeekDeliveries;
  final int thisMonthDeliveries;
  final double averageDeliveryFee;
  final DateTime lastUpdated;
  final DateTime createdAt;

  const DriverEarnings({
    required this.id,
    required this.driverId,
    this.totalEarnings = 0.0,
    this.todayEarnings = 0.0,
    this.thisWeekEarnings = 0.0,
    this.thisMonthEarnings = 0.0,
    this.totalDeliveries = 0,
    this.todayDeliveries = 0,
    this.thisWeekDeliveries = 0,
    this.thisMonthDeliveries = 0,
    this.averageDeliveryFee = 0.0,
    required this.lastUpdated,
    required this.createdAt,
  });

  factory DriverEarnings.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DriverEarnings(
      id: doc.id,
      driverId: data['driverId'] ?? '',
      totalEarnings: (data['totalEarnings'] ?? 0.0).toDouble(),
      todayEarnings: (data['todayEarnings'] ?? 0.0).toDouble(),
      thisWeekEarnings: (data['thisWeekEarnings'] ?? 0.0).toDouble(),
      thisMonthEarnings: (data['thisMonthEarnings'] ?? 0.0).toDouble(),
      totalDeliveries: data['totalDeliveries'] ?? 0,
      todayDeliveries: data['todayDeliveries'] ?? 0,
      thisWeekDeliveries: data['thisWeekDeliveries'] ?? 0,
      thisMonthDeliveries: data['thisMonthDeliveries'] ?? 0,
      averageDeliveryFee: (data['averageDeliveryFee'] ?? 0.0).toDouble(),
      lastUpdated: (data['lastUpdated'] as Timestamp).toDate(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'driverId': driverId,
      'totalEarnings': totalEarnings,
      'todayEarnings': todayEarnings,
      'thisWeekEarnings': thisWeekEarnings,
      'thisMonthEarnings': thisMonthEarnings,
      'totalDeliveries': totalDeliveries,
      'todayDeliveries': todayDeliveries,
      'thisWeekDeliveries': thisWeekDeliveries,
      'thisMonthDeliveries': thisMonthDeliveries,
      'averageDeliveryFee': averageDeliveryFee,
      'lastUpdated': Timestamp.fromDate(lastUpdated),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  DriverEarnings copyWith({
    String? id,
    String? driverId,
    double? totalEarnings,
    double? todayEarnings,
    double? thisWeekEarnings,
    double? thisMonthEarnings,
    int? totalDeliveries,
    int? todayDeliveries,
    int? thisWeekDeliveries,
    int? thisMonthDeliveries,
    double? averageDeliveryFee,
    DateTime? lastUpdated,
    DateTime? createdAt,
  }) {
    return DriverEarnings(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      totalEarnings: totalEarnings ?? this.totalEarnings,
      todayEarnings: todayEarnings ?? this.todayEarnings,
      thisWeekEarnings: thisWeekEarnings ?? this.thisWeekEarnings,
      thisMonthEarnings: thisMonthEarnings ?? this.thisMonthEarnings,
      totalDeliveries: totalDeliveries ?? this.totalDeliveries,
      todayDeliveries: todayDeliveries ?? this.todayDeliveries,
      thisWeekDeliveries: thisWeekDeliveries ?? this.thisWeekDeliveries,
      thisMonthDeliveries: thisMonthDeliveries ?? this.thisMonthDeliveries,
      averageDeliveryFee: averageDeliveryFee ?? this.averageDeliveryFee,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
