import 'package:cloud_firestore/cloud_firestore.dart';
import 'menu_item.dart';
import 'opening_hours.dart';

const double _defaultDeliveryFee = 500.0;

class Restaurant {
  final String id;
  final String name;
  final String description;
  final String address;
  final String phone;
  final String email;
  final String? imageUrl;
  final double rating;
  final int reviewCount;
  final double deliveryFee;
  final int estimatedDeliveryTime; // in minutes (old, typed by the store)

  /// Preparation time learned by Snako from this store's orders (minutes);
  /// null until the first orders are ready.
  final double? prepAvgMin;

  /// The preparation time to show (learned, else the usual 15 min).
  int get typicalPrepMin => (prepAvgMin ?? 15).round();
  final bool isOpen;
  final List<String> categories;
  final GeoPoint location;
  final String ownerId;
  final List<MenuItem> menuItems;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Weekly schedule; when [scheduleEnabled], Snako opens and closes the
  /// store automatically. These three fields are written only by the
  /// opening-hours screen and the server, never by [toFirestore].
  final WeeklyHours? openingHours;
  final bool scheduleEnabled;

  /// Closed by the store right now, whatever the schedule says.
  final bool emergencyClosed;
  final DateTime? temporaryClosureUntil;
  final String? temporaryClosureReason;

  const Restaurant({
    required this.id,
    required this.name,
    required this.description,
    required this.address,
    required this.phone,
    required this.email,
    this.imageUrl,
    this.rating = 0.0,
    this.reviewCount = 0,
    this.deliveryFee = _defaultDeliveryFee,
    this.estimatedDeliveryTime = 30,
    this.prepAvgMin,
    this.isOpen = true,
    this.categories = const [],
    this.menuItems = const [],
    required this.location,
    required this.ownerId,
    required this.createdAt,
    required this.updatedAt,
    this.openingHours,
    this.scheduleEnabled = false,
    this.emergencyClosed = false,
    this.temporaryClosureUntil,
    this.temporaryClosureReason,
  });

  factory Restaurant.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Restaurant(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      address: data['address'] ?? '',
      phone: data['phone'] ?? '',
      email: data['email'] ?? '',
      imageUrl: data['imageUrl'],
      rating: (data['rating'] ?? 0.0).toDouble(),
      reviewCount: data['reviewCount'] ?? 0,
      deliveryFee:
          (data['deliveryFee'] ?? 0.0).toDouble() == 0.0
              ? _defaultDeliveryFee
              : (data['deliveryFee'] ?? _defaultDeliveryFee).toDouble(),
      estimatedDeliveryTime: data['estimatedDeliveryTime'] ?? 30,
      prepAvgMin: (data['prepAvgMin'] as num?)?.toDouble(),
      isOpen: data['isOpen'] ?? true,
      categories: List<String>.from(data['categories'] ?? []),
      menuItems:
          (data['menuItems'] as List<dynamic>?)
              ?.map((item) => MenuItem.fromMap(item as Map<String, dynamic>))
              .toList() ??
          [],
      location: data['location'] as GeoPoint,
      ownerId: data['ownerId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      openingHours:
          data['openingHours'] is Map
              ? WeeklyHours.fromMap(
                Map<String, dynamic>.from(data['openingHours'] as Map),
              )
              : null,
      scheduleEnabled: data['scheduleEnabled'] == true,
      emergencyClosed: data['emergencyClosed'] == true,
      temporaryClosureUntil:
          data['temporaryClosureUntil'] is Timestamp
              ? (data['temporaryClosureUntil'] as Timestamp).toDate()
              : null,
      temporaryClosureReason: data['temporaryClosureReason'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'address': address,
      'phone': phone,
      'email': email,
      'imageUrl': imageUrl,
      'rating': rating,
      'reviewCount': reviewCount,
      'deliveryFee': deliveryFee,
      'estimatedDeliveryTime': estimatedDeliveryTime,
      'isOpen': isOpen,
      'categories': categories,
      'menuItems': menuItems.map((item) => item.toMap()).toList(),
      'location': location,
      'ownerId': ownerId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Restaurant copyWith({
    String? id,
    String? name,
    String? description,
    String? address,
    String? phone,
    String? email,
    String? imageUrl,
    double? rating,
    int? reviewCount,
    double? deliveryFee,
    int? estimatedDeliveryTime,
    bool? isOpen,
    List<String>? categories,
    List<MenuItem>? menuItems,
    GeoPoint? location,
    String? ownerId,
    DateTime? createdAt,
    DateTime? updatedAt,
    WeeklyHours? openingHours,
    bool? scheduleEnabled,
    bool? emergencyClosed,
    DateTime? temporaryClosureUntil,
    String? temporaryClosureReason,
  }) {
    return Restaurant(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      imageUrl: imageUrl ?? this.imageUrl,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      estimatedDeliveryTime:
          estimatedDeliveryTime ?? this.estimatedDeliveryTime,
      prepAvgMin: prepAvgMin,
      isOpen: isOpen ?? this.isOpen,
      categories: categories ?? this.categories,
      menuItems: menuItems ?? this.menuItems,
      location: location ?? this.location,
      ownerId: ownerId ?? this.ownerId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      openingHours: openingHours ?? this.openingHours,
      scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
      emergencyClosed: emergencyClosed ?? this.emergencyClosed,
      temporaryClosureUntil:
          temporaryClosureUntil ?? this.temporaryClosureUntil,
      temporaryClosureReason:
          temporaryClosureReason ?? this.temporaryClosureReason,
    );
  }
}
