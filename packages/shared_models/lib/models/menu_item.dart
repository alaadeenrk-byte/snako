import 'package:cloud_firestore/cloud_firestore.dart';

class MenuItem {
  final String id;
  final String restaurantId;
  final String name;
  final String description;
  final double price;
  final double deliveryFee; // Dynamic delivery fee per menu item
  final String? imageUrl;

  /// Up to 3 photos of the dish; the first is also [imageUrl].
  final List<String> imageUrls;

  /// How many were delivered (kept by the server); used for "most ordered".
  final int orderCount;
  final List<String> categories;
  final bool isAvailable;
  final List<String> allergens;

  /// Drinks: the choices the store has (Hamoud, Coca-Cola, ...). The customer
  /// ticks the ones they want. Empty for other dishes.
  final List<String> drinkOptions;
  final int preparationTime; // in minutes
  final double rating;
  final int reviewCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.description,
    required this.price,
    this.deliveryFee = 0.0, // Default to 0, restaurant can set per item
    this.imageUrl,
    this.imageUrls = const [],
    this.orderCount = 0,
    this.categories = const [],
    this.isAvailable = true,
    this.allergens = const [],
    this.drinkOptions = const [],
    this.preparationTime = 15,
    this.rating = 0.0,
    this.reviewCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MenuItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MenuItem(
      id: doc.id,
      restaurantId: data['restaurantId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0.0).toDouble(),
      deliveryFee: (data['deliveryFee'] ?? 0.0).toDouble(),
      imageUrl: data['imageUrl'],
      imageUrls: _urls(data['imageUrls']),
      orderCount: (data['orderCount'] as num?)?.toInt() ?? 0,
      categories: List<String>.from(data['categories'] ?? []),
      isAvailable: data['isAvailable'] ?? true,
      allergens: List<String>.from(data['allergens'] ?? []),
      drinkOptions: _strings(data['drinkOptions']),
      preparationTime: data['preparationTime'] ?? 15,
      rating: (data['rating'] ?? 0.0).toDouble(),
      reviewCount: data['reviewCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'restaurantId': restaurantId,
      'name': name,
      'description': description,
      'price': price,
      'deliveryFee': deliveryFee,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'categories': categories,
      'isAvailable': isAvailable,
      'allergens': allergens,
      'drinkOptions': drinkOptions,
      'preparationTime': preparationTime,
      'rating': rating,
      'reviewCount': reviewCount,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Map<String, dynamic> toMap() {
    return toFirestore();
  }

  factory MenuItem.fromMap(Map<String, dynamic> map) {
    return MenuItem(
      id: map['id'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      deliveryFee: (map['deliveryFee'] ?? 0.0).toDouble(),
      imageUrl: map['imageUrl'],
      imageUrls: _urls(map['imageUrls']),
      orderCount: (map['orderCount'] as num?)?.toInt() ?? 0,
      categories: List<String>.from(map['categories'] ?? []),
      isAvailable: map['isAvailable'] ?? true,
      allergens: List<String>.from(map['allergens'] ?? []),
      drinkOptions: _strings(map['drinkOptions']),
      preparationTime: map['preparationTime'] ?? 15,
      rating: (map['rating'] ?? 0.0).toDouble(),
      reviewCount: map['reviewCount'] ?? 0,
      createdAt:
          map['createdAt'] != null
              ? (map['createdAt'] as Timestamp).toDate()
              : DateTime.now(),
      updatedAt:
          map['updatedAt'] != null
              ? (map['updatedAt'] as Timestamp).toDate()
              : DateTime.now(),
    );
  }

  static List<String> _strings(Object? value) =>
      value is List
          ? value.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
          : const [];

  /// A drink with choices for the customer to tick.
  bool get hasDrinkChoices => drinkOptions.isNotEmpty;

  static List<String> _urls(Object? value) =>
      value is List
          ? value.whereType<String>().where((u) => u.isNotEmpty).toList()
          : const [];

  /// Every photo of the dish (older dishes have only [imageUrl]).
  List<String> get images =>
      imageUrls.isNotEmpty
          ? imageUrls
          : [if (imageUrl != null && imageUrl!.isNotEmpty) imageUrl!];

  // Getter for category (singular) for backward compatibility
  String get category => categories.isNotEmpty ? categories.first : '';

  MenuItem copyWith({
    String? id,
    String? restaurantId,
    String? name,
    String? description,
    double? price,
    double? deliveryFee,
    String? imageUrl,
    List<String>? categories,
    bool? isAvailable,
    List<String>? allergens,
    List<String>? drinkOptions,
    int? preparationTime,
    double? rating,
    int? reviewCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MenuItem(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls,
      orderCount: orderCount,
      categories: categories ?? this.categories,
      isAvailable: isAvailable ?? this.isAvailable,
      allergens: allergens ?? this.allergens,
      drinkOptions: drinkOptions ?? this.drinkOptions,
      preparationTime: preparationTime ?? this.preparationTime,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
