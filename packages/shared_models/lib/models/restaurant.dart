import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_utils/shared_utils.dart';
import 'menu_item.dart';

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
  final int estimatedDeliveryTime; // in minutes
  final bool isOpen;
  final List<String> categories;
  final GeoPoint location;
  final String ownerId;
  final List<MenuItem> menuItems;
  final DateTime createdAt;
  final DateTime updatedAt;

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
    this.deliveryFee = AppConstants.defaultDeliveryFee,
    this.estimatedDeliveryTime = 30,
    this.isOpen = true,
    this.categories = const [],
    this.menuItems = const [],
    required this.location,
    required this.ownerId,
    required this.createdAt,
    required this.updatedAt,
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
      deliveryFee: (data['deliveryFee'] ?? 0.0).toDouble() == 0.0 ? AppConstants.defaultDeliveryFee : (data['deliveryFee'] ?? AppConstants.defaultDeliveryFee).toDouble(),
      estimatedDeliveryTime: data['estimatedDeliveryTime'] ?? 30,
      isOpen: data['isOpen'] ?? true,
      categories: List<String>.from(data['categories'] ?? []),
      menuItems: (data['menuItems'] as List<dynamic>?)
          ?.map((item) => MenuItem.fromMap(item as Map<String, dynamic>))
          .toList() ?? [],
      location: data['location'] as GeoPoint,
      ownerId: data['ownerId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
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
      estimatedDeliveryTime: estimatedDeliveryTime ?? this.estimatedDeliveryTime,
      isOpen: isOpen ?? this.isOpen,
      categories: categories ?? this.categories,
      menuItems: menuItems ?? this.menuItems,
      location: location ?? this.location,
      ownerId: ownerId ?? this.ownerId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}


