import 'package:cloud_firestore/cloud_firestore.dart';
import 'order_item.dart';

enum OrderStatus {
  pending,
  confirmed,
  preparing,
  ready,
  pickedUp, // camelCase for compatibility
  pickedup, // lowercase for compatibility
  delivered,
  cancelled,
}

enum PaymentStatus {
  pending,
  paid,
  failed,
  refunded,
}

enum PaymentMethod {
  cash,
  card,
  digitalWallet,
}

class Order {
  // Add missing getters for compatibility with app code
  double get totalAmount => total;

  // Customer information fields
  final String? customerName;
  final String? customerPhone;
  final String? customerEmail;
  
  // Restaurant information fields  
  final String? restaurantName;
  final String? restaurantPhone;
  final String? restaurantAddress;

  // Null-safe getter for specialInstructions
  String get safeSpecialInstructions => specialInstructions ?? '';

  final String id;
  final String customerId;
  final String restaurantId;
  final String? driverId;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double tax;
  final double total;
  final OrderStatus status;
  final PaymentStatus paymentStatus;
  final PaymentMethod paymentMethod;
  final String deliveryAddress;
  final GeoPoint deliveryLocation;
  final String? specialInstructions;
  final DateTime estimatedDeliveryTime;
  final DateTime? actualDeliveryTime;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Helper function to parse order status from Firestore
  static OrderStatus _parseOrderStatus(dynamic statusValue) {
    if (statusValue == null) return OrderStatus.pending;
    
    final statusString = statusValue.toString().toLowerCase();
    
    // Try direct enum name match first
    for (final status in OrderStatus.values) {
      if (status.name.toLowerCase() == statusString) {
        return status;
      }
    }
    
    // Try with "OrderStatus." prefix
    for (final status in OrderStatus.values) {
      if (status.toString().toLowerCase() == 'orderstatus.$statusString') {
        return status;
      }
    }
    
    // Handle special cases
    if (statusString == 'pickedup' || statusString == 'picked_up') {
      return OrderStatus.pickedup;
    }
    
    print('[Order] Warning: Unknown status value "$statusValue", defaulting to pending');
    return OrderStatus.pending;
  }

  const Order({
    required this.id,
    required this.customerId,
    required this.restaurantId,
    this.driverId,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.tax,
    required this.total,
    this.status = OrderStatus.pending,
    this.paymentStatus = PaymentStatus.pending,
    this.paymentMethod = PaymentMethod.card,
    required this.deliveryAddress,
    required this.deliveryLocation,
    this.specialInstructions,
    required this.estimatedDeliveryTime,
    this.actualDeliveryTime,
    required this.createdAt,
    required this.updatedAt,
    this.customerName,
    this.customerPhone,
    this.customerEmail,
    this.restaurantName,
    this.restaurantPhone,
    this.restaurantAddress,
  });

  factory Order.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    // Handle driverId - it can be null, missing (deleted), or a string
    final driverIdValue = data['driverId'];
    final driverId = driverIdValue is String && driverIdValue.isNotEmpty ? driverIdValue : null;
    
    return Order(
      id: doc.id,
      customerId: data['customerId'] ?? '',
      restaurantId: data['restaurantId'] ?? '',
      driverId: driverId,
      items: (data['items'] as List<dynamic>?)
          ?.map((item) => OrderItem.fromMap(item as Map<String, dynamic>))
          .toList() ?? [],
      subtotal: (data['subtotal'] ?? 0.0).toDouble(),
      deliveryFee: (data['deliveryFee'] ?? 0.0).toDouble(),
      tax: (data['tax'] ?? 0.0).toDouble(),
      total: (data['total'] ?? 0.0).toDouble(),
      status: _parseOrderStatus(data['status']),
      paymentStatus: PaymentStatus.values.firstWhere(
        (e) => e.toString() == 'PaymentStatus.${data['paymentStatus']}',
        orElse: () => PaymentStatus.pending,
      ),
      paymentMethod: PaymentMethod.values.firstWhere(
        (e) => e.toString() == 'PaymentMethod.${data['paymentMethod']}',
        orElse: () => PaymentMethod.card,
      ),
      deliveryAddress: data['deliveryAddress'] ?? '',
      deliveryLocation: data['deliveryLocation'] as GeoPoint,
      specialInstructions: data['specialInstructions'],
      estimatedDeliveryTime: (data['estimatedDeliveryTime'] as Timestamp).toDate(),
      actualDeliveryTime: data['actualDeliveryTime'] != null
          ? (data['actualDeliveryTime'] as Timestamp).toDate()
          : null,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      customerName: data['customerName'],
      customerPhone: data['customerPhone'],
      customerEmail: data['customerEmail'],
      restaurantName: data['restaurantName'],
      restaurantPhone: data['restaurantPhone'],
      restaurantAddress: data['restaurantAddress'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'customerId': customerId,
      'restaurantId': restaurantId,
      'driverId': driverId,
      'items': items.map((item) => item.toMap()).toList(),
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'tax': tax,
      'total': total,
      'status': status.toString().split('.').last,
      'paymentStatus': paymentStatus.toString().split('.').last,
      'paymentMethod': paymentMethod.toString().split('.').last,
      'deliveryAddress': deliveryAddress,
      'deliveryLocation': deliveryLocation,
      'specialInstructions': specialInstructions,
      'estimatedDeliveryTime': Timestamp.fromDate(estimatedDeliveryTime),
      'actualDeliveryTime': actualDeliveryTime != null
          ? Timestamp.fromDate(actualDeliveryTime!)
          : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'customerName': customerName,
      'customerPhone': customerPhone,
      'customerEmail': customerEmail,
      'restaurantName': restaurantName,
      'restaurantPhone': restaurantPhone,
      'restaurantAddress': restaurantAddress,
    };
  }

  Order copyWith({
    String? id,
    String? customerId,
    String? restaurantId,
    String? driverId,
    List<OrderItem>? items,
    double? subtotal,
    double? deliveryFee,
    double? tax,
    double? total,
    OrderStatus? status,
    PaymentStatus? paymentStatus,
    PaymentMethod? paymentMethod,
    String? deliveryAddress,
    GeoPoint? deliveryLocation,
    String? specialInstructions,
    DateTime? estimatedDeliveryTime,
    DateTime? actualDeliveryTime,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? restaurantName,
    String? restaurantPhone,
    String? restaurantAddress,
  }) {
    return Order(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      restaurantId: restaurantId ?? this.restaurantId,
      driverId: driverId ?? this.driverId,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      tax: tax ?? this.tax,
      total: total ?? this.total,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliveryLocation: deliveryLocation ?? this.deliveryLocation,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      estimatedDeliveryTime: estimatedDeliveryTime ?? this.estimatedDeliveryTime,
      actualDeliveryTime: actualDeliveryTime ?? this.actualDeliveryTime,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerEmail: customerEmail ?? this.customerEmail,
      restaurantName: restaurantName ?? this.restaurantName,
      restaurantPhone: restaurantPhone ?? this.restaurantPhone,
      restaurantAddress: restaurantAddress ?? this.restaurantAddress,
    );
  }
}


