import 'menu_item.dart';

class OrderItem {
  final String menuItemId;
  final String restaurantId;
  final String name;
  final double price;
  final int quantity;
  final String? specialInstructions;
  final List<String> customizations;

  const OrderItem({
    required this.menuItemId,
    required this.restaurantId,
    required this.name,
    required this.price,
    required this.quantity,
    this.specialInstructions,
    this.customizations = const [],
  });

  factory OrderItem.fromMenuItem(MenuItem menuItem, {int quantity = 1}) {
    return OrderItem(
      menuItemId: menuItem.id,
      restaurantId: menuItem.restaurantId,
      name: menuItem.name,
      price: menuItem.price,
      quantity: quantity,
    );
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      menuItemId: map['menuItemId'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      name: map['name'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      quantity: map['quantity'] ?? 1,
      specialInstructions: map['specialInstructions'],
      customizations: List<String>.from(map['customizations'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'menuItemId': menuItemId,
      'restaurantId': restaurantId,
      'name': name,
      'price': price,
      'quantity': quantity,
      'specialInstructions': specialInstructions,
      'customizations': customizations,
    };
  }

  double get totalPrice => price * quantity;

  OrderItem copyWith({
    String? menuItemId,
    String? restaurantId,
    String? name,
    double? price,
    int? quantity,
    String? specialInstructions,
    List<String>? customizations,
  }) {
    return OrderItem(
      menuItemId: menuItemId ?? this.menuItemId,
      restaurantId: restaurantId ?? this.restaurantId,
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      customizations: customizations ?? this.customizations,
    );
  }
}


