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

enum PaymentStatus { pending, paid, failed, refunded }

enum PaymentMethod { cash, card, digitalWallet }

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

  /// Store offer applied at checkout (amount taken off the food price).
  final double discount;
  final String? offerTitle;

  /// Set when the store gave this order a special price (the total before).
  final double? originalTotal;
  final String? specialPriceNote;

  /// Someone else receives the order (delivered to another person/place).
  final String? recipientName;
  final String? recipientPhone;

  // ─── Delivery set by the Snako server (never typed by store or driver) ───

  /// Quote the customer accepted at checkout (written by the app on create).
  final String? deliveryQuoteId;

  /// Minutes left until delivery, refreshed by the server from the driver's
  /// position; and what the driver is doing (waiting, toStore, toCustomer).
  final int? etaMinutes;
  final String? etaStage;
  final DateTime? etaUpdatedAt;

  /// Road km of the delivery (whole route for a multi-store cart).
  final double? distanceKm;

  /// The store's learned preparation time used for this order.
  final int? prepMinutes;

  /// What the driver earns for this delivery (the whole delivery fee).
  final double? driverEarning;

  /// Multi-store cart: one driver for all stores. The first store's order
  /// (the lead) carries the fee and is where the driver is chosen.
  final String? deliveryGroupId;
  final bool deliveryLead;
  final List<String> deliveryGroupStores;

  /// When the order reached each status ("confirmed", "ready", "pickedup",
  /// "delivered"...), written by the server. Empty for older orders.
  final Map<String, DateTime> statusAt;

  bool get isGroupDelivery => deliveryGroupId != null;
  bool get isAutoPriced => distanceKm != null || etaMinutes != null;

  // Null-safe getter for specialInstructions
  String get safeSpecialInstructions => specialInstructions ?? '';

  final String id;
  final String customerId;
  final String restaurantId;
  final String? driverId;

  /// Driver the store assigned who has not accepted yet. Read-only here;
  /// assignment and acceptance write it directly.
  final String? pendingDriverId;

  /// When the store sent the order to all nearby drivers (first to accept
  /// takes it); null when it did not.
  final DateTime? driverBroadcastAt;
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

    print(
      '[Order] Warning: Unknown status value "$statusValue", defaulting to pending',
    );
    return OrderStatus.pending;
  }

  const Order({
    required this.id,
    required this.customerId,
    required this.restaurantId,
    this.driverId,
    this.pendingDriverId,
    this.driverBroadcastAt,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.tax,
    required this.total,
    this.status = OrderStatus.pending,
    this.paymentStatus = PaymentStatus.pending,
    this.paymentMethod = PaymentMethod.cash,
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
    this.discount = 0,
    this.offerTitle,
    this.originalTotal,
    this.specialPriceNote,
    this.recipientName,
    this.recipientPhone,
    this.deliveryQuoteId,
    this.etaMinutes,
    this.etaStage,
    this.etaUpdatedAt,
    this.distanceKm,
    this.prepMinutes,
    this.driverEarning,
    this.deliveryGroupId,
    this.deliveryLead = true,
    this.deliveryGroupStores = const [],
    this.statusAt = const {},
  });

  factory Order.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    // Handle driverId - it can be null, missing (deleted), or a string
    final driverIdValue = data['driverId'];
    final driverId =
        driverIdValue is String && driverIdValue.isNotEmpty
            ? driverIdValue
            : null;

    return Order(
      id: doc.id,
      customerId: data['customerId'] ?? '',
      restaurantId: data['restaurantId'] ?? '',
      driverId: driverId,
      pendingDriverId:
          data['pendingDriverId'] is String
              ? data['pendingDriverId'] as String
              : null,
      driverBroadcastAt:
          data['driverBroadcast'] is Map &&
                  (data['driverBroadcast'] as Map)['at'] is Timestamp
              ? ((data['driverBroadcast'] as Map)['at'] as Timestamp).toDate()
              : null,
      items:
          (data['items'] as List<dynamic>?)
              ?.map((item) => OrderItem.fromMap(item as Map<String, dynamic>))
              .toList() ??
          [],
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
      estimatedDeliveryTime:
          (data['estimatedDeliveryTime'] as Timestamp).toDate(),
      actualDeliveryTime:
          data['actualDeliveryTime'] != null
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
      discount: (data['discount'] as num?)?.toDouble() ?? 0,
      offerTitle: data['offerTitle'] as String?,
      originalTotal: (data['originalTotal'] as num?)?.toDouble(),
      specialPriceNote:
          data['specialPrice'] is Map
              ? (data['specialPrice'] as Map)['note'] as String?
              : null,
      recipientName: data['recipientName'] as String?,
      recipientPhone: data['recipientPhone'] as String?,
      deliveryQuoteId: data['deliveryQuoteId'] as String?,
      etaMinutes:
          data['eta'] is Map
              ? ((data['eta'] as Map)['minutes'] as num?)?.toInt()
              : null,
      etaStage:
          data['eta'] is Map ? (data['eta'] as Map)['stage'] as String? : null,
      etaUpdatedAt:
          data['eta'] is Map && (data['eta'] as Map)['updatedAt'] is Timestamp
              ? ((data['eta'] as Map)['updatedAt'] as Timestamp).toDate()
              : null,
      distanceKm:
          data['deliveryPricing'] is Map
              ? ((data['deliveryPricing'] as Map)['distanceKm'] as num?)
                  ?.toDouble()
              : null,
      prepMinutes:
          data['deliveryPricing'] is Map
              ? ((data['deliveryPricing'] as Map)['prepMin'] as num?)?.toInt()
              : null,
      driverEarning: (data['driverEarning'] as num?)?.toDouble(),
      deliveryGroupId: data['deliveryGroupId'] as String?,
      deliveryLead: data['deliveryLead'] as bool? ?? true,
      deliveryGroupStores: [
        for (final s in (data['deliveryGroupStores'] as List? ?? const []))
          '$s',
      ],
      statusAt: {
        if (data['statusAt'] is Map)
          for (final e in (data['statusAt'] as Map).entries)
            if (e.value is Timestamp)
              '${e.key}'.toLowerCase(): (e.value as Timestamp).toDate(),
      },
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
      'actualDeliveryTime':
          actualDeliveryTime != null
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
      if (discount > 0) 'discount': discount,
      if (offerTitle != null) 'offerTitle': offerTitle,
      if (recipientName != null) 'recipientName': recipientName,
      if (recipientPhone != null) 'recipientPhone': recipientPhone,
      if (deliveryQuoteId != null) 'deliveryQuoteId': deliveryQuoteId,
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
      pendingDriverId: pendingDriverId,
      driverBroadcastAt: driverBroadcastAt,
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
      estimatedDeliveryTime:
          estimatedDeliveryTime ?? this.estimatedDeliveryTime,
      actualDeliveryTime: actualDeliveryTime ?? this.actualDeliveryTime,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerEmail: customerEmail ?? this.customerEmail,
      restaurantName: restaurantName ?? this.restaurantName,
      restaurantPhone: restaurantPhone ?? this.restaurantPhone,
      restaurantAddress: restaurantAddress ?? this.restaurantAddress,
      discount: discount,
      offerTitle: offerTitle,
      originalTotal: originalTotal,
      specialPriceNote: specialPriceNote,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      deliveryQuoteId: deliveryQuoteId,
      etaMinutes: etaMinutes,
      etaStage: etaStage,
      etaUpdatedAt: etaUpdatedAt,
      distanceKm: distanceKm,
      prepMinutes: prepMinutes,
      driverEarning: driverEarning,
      deliveryGroupId: deliveryGroupId,
      deliveryLead: deliveryLead,
      deliveryGroupStores: deliveryGroupStores,
      statusAt: statusAt,
    );
  }

  /// Minutes left now, counting down from the server's last update.
  int? get etaMinutesNow {
    final m = etaMinutes;
    if (m == null) return null;
    final at = etaUpdatedAt;
    if (at == null) return m;
    final left = m - DateTime.now().difference(at).inMinutes;
    return left < 1 ? 1 : left;
  }
}
