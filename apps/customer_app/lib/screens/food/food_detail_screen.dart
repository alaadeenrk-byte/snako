import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/order_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/auth_provider.dart';

class FoodDetailScreen extends StatefulWidget {
  final String menuItemId;
  final String restaurantId;

  const FoodDetailScreen({
    super.key,
    required this.menuItemId,
    required this.restaurantId,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  MenuItem? _menuItem;
  Restaurant? _restaurant;
  bool _isLoading = true;
  String? _error;
  int _quantity = 1;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      // Load restaurant data
      final restaurantProvider = context.read<RestaurantProvider>();
      _restaurant = await restaurantProvider.getRestaurant(widget.restaurantId);

      // Load menu items for the restaurant
      final menuItems = await restaurantProvider.getRestaurantMenu(widget.restaurantId);
      _menuItem = menuItems.firstWhere(
        (item) => item.id == widget.menuItemId,
        orElse: () => throw Exception('Menu item not found'),
      );

      // Check if item is in favorites
      final favoritesProvider = context.read<FavoritesProvider>();
      _isFavorite = await favoritesProvider.isFavorite(_menuItem!.id);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _addToCart() {
    if (_menuItem != null) {
      final orderProvider = context.read<OrderProvider>();
      final orderItem = OrderItem.fromMenuItem(_menuItem!);
      
      // Add multiple quantities
      for (int i = 0; i < _quantity; i++) {
        orderProvider.addToCart(orderItem);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_menuItem!.name} x$_quantity added to cart'),
          backgroundColor: Colors.green,
          action: SnackBarAction(
            label: 'View Cart',
            textColor: Colors.white,
            onPressed: () {
              Navigator.of(context).pushNamed('/cart');
            },
          ),
        ),
      );
    }
  }

  void _toggleFavorite() async {
    if (_menuItem != null) {
      final favoritesProvider = context.read<FavoritesProvider>();
      final authProvider = context.read<AuthProvider>();
      
      if (_isFavorite) {
        await favoritesProvider.removeFromFavorites(authProvider.user!.id, _menuItem!.id);
      } else {
        await favoritesProvider.addToFavorites(authProvider.user!.id, _menuItem!);
      }
      
      setState(() {
        _isFavorite = !_isFavorite;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isFavorite ? 'Added to favorites' : 'Removed from favorites'),
          backgroundColor: _isFavorite ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Food Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Food Details')),
        body: CustomErrorWidget(
          message: _error!,
          onRetry: _loadData,
        ),
      );
    }

    if (_menuItem == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Food Details')),
        body: const Center(
          child: Text('Menu item not found'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_menuItem!.name),
        actions: [
          IconButton(
            icon: Icon(_isFavorite ? Icons.favorite : Icons.favorite_border),
            color: _isFavorite ? Colors.red : null,
            onPressed: _toggleFavorite,
          ),
          IconButton(
            icon: const Icon(Icons.shopping_cart),
            onPressed: () {
              Navigator.of(context).pushNamed('/cart');
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Food Image
            Container(
              width: double.infinity,
              height: 250,
              decoration: BoxDecoration(
                color: Colors.grey[200],
              ),
              child: _menuItem!.imageUrl != null && _menuItem!.imageUrl!.isNotEmpty
                  ? Image.network(
                      _menuItem!.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.fastfood, size: 100, color: Colors.grey);
                      },
                    )
                  : const Icon(Icons.fastfood, size: 100, color: Colors.grey),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Food Name and Price
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _menuItem!.name,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        Formatters.formatHungarianForint(_menuItem!.price),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Rating and Preparation Time
                  Row(
                    children: [
                      if (_menuItem!.rating > 0) ...[
                        const Icon(Icons.star, color: Colors.amber, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          '${_menuItem!.rating.toStringAsFixed(1)}',
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(width: 16),
                      ],
                      if (_menuItem!.preparationTime > 0) ...[
                        const Icon(Icons.access_time, color: Colors.grey, size: 20),
                        const SizedBox(width: 4),
                        Text(
                          '${_menuItem!.preparationTime} min',
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Description
                  Text(
                    'Description',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _menuItem!.description,
                    style: const TextStyle(fontSize: 16),
                  ),

                  const SizedBox(height: 16),

                  // Categories
                  if (_menuItem!.categories.isNotEmpty) ...[
                    Text(
                      'Categories',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _menuItem!.categories.map((category) {
                        return Chip(
                          label: Text(category),
                          backgroundColor: Colors.blue[100],
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Allergens
                  if (_menuItem!.allergens.isNotEmpty) ...[
                    Text(
                      'Allergens',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _menuItem!.allergens.map((allergen) {
                        return Chip(
                          label: Text(allergen),
                          backgroundColor: Colors.red[100],
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Restaurant Info
                  if (_restaurant != null) ...[
                    Text(
                      'From Restaurant',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: _restaurant!.imageUrl != null
                              ? NetworkImage(_restaurant!.imageUrl!)
                              : null,
                          child: _restaurant!.imageUrl == null
                              ? const Icon(Icons.restaurant)
                              : null,
                        ),
                        title: Text(_restaurant!.name),
                        subtitle: Text(_restaurant!.description),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () {
                          Navigator.of(context).pushNamed(
                            '/restaurant-detail',
                            arguments: _restaurant!.id,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Quantity Selector
                  Text(
                    'Quantity',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _quantity > 1 ? () {
                          setState(() {
                            _quantity--;
                          });
                        } : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$_quantity',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _quantity++;
                          });
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Add to Cart Button
                  SizedBox(
                    width: double.infinity,
                    child: CustomButton(
                      text: 'Add to Cart - ${Formatters.formatHungarianForint(_menuItem!.price * _quantity)}',
                      onPressed: _menuItem!.isAvailable ? _addToCart : null,
                      icon: Icons.shopping_cart,
                    ),
                  ),

                  if (!_menuItem!.isAvailable) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'This item is currently unavailable',
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
