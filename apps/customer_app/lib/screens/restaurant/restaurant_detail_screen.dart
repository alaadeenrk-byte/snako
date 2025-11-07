import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/restaurant_status_widget.dart';

class RestaurantDetailScreen extends StatefulWidget {
  const RestaurantDetailScreen({super.key});

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final restaurantId = ModalRoute.of(context)?.settings.arguments as String?;
    if (restaurantId != null) {
      context.read<RestaurantProvider>().selectRestaurant(restaurantId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer2<RestaurantProvider, OrderProvider>(
        builder: (context, restaurantProvider, orderProvider, child) {
          if (restaurantProvider.isLoading) {
            return const LoadingWidget(message: 'Loading restaurant...');
          }

          if (restaurantProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error, size: 64, color: Colors.red),
                  SizedBox(height: 16),
                  Text(
                    restaurantProvider.error!,
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final restaurantId = ModalRoute.of(context)?.settings.arguments as String?;
                      if (restaurantId != null) {
                        restaurantProvider.selectRestaurant(restaurantId);
                      }
                    },
                    child: Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final restaurant = restaurantProvider.selectedRestaurant;
          if (restaurant == null) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Restaurant not found',
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              // Restaurant Header
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  background: restaurant.imageUrl != null
                      ? Image.network(
                          restaurant.imageUrl!,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: Colors.grey[300],
                          child: const Icon(
                            Icons.restaurant,
                            size: 80,
                            color: Colors.grey,
                          ),
                        ),
                ),
              ),

              // Restaurant Info
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              restaurant.name,
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          RestaurantStatusWidget(restaurant: restaurant),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(restaurant.description),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text('${restaurant.rating.toStringAsFixed(1)} (${restaurant.reviewCount} reviews)'),
                          const SizedBox(width: 16),
                          const Icon(Icons.access_time),
                          const SizedBox(width: 4),
                          Text('${restaurant.estimatedDeliveryTime} min'),
                          const SizedBox(width: 16),
                          const Icon(Icons.local_shipping),
                          const SizedBox(width: 4),
                          Text('${Formatters.formatHungarianForint(restaurant.deliveryFee)} delivery'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Closed restaurant banner
              if (!restaurant.isOpen)
                SliverToBoxAdapter(
                  child: RestaurantStatusBanner(restaurant: restaurant),
                ),

              // Menu Items
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Menu',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              if (restaurantProvider.menuItems.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: EmptyStateWidget(
                      title: 'No menu items',
                      message: 'This restaurant has no menu items available',
                      icon: Icons.restaurant_menu,
                    ),
                  ),
                )
              else
                _buildMenuByCategories(restaurantProvider, orderProvider),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMenuByCategories(RestaurantProvider restaurantProvider, OrderProvider orderProvider) {
    // Group menu items by category
    final Map<String, List<MenuItem>> menuByCategory = {};
    
    for (final menuItem in restaurantProvider.menuItems) {
      final category = menuItem.categories.isNotEmpty ? menuItem.categories.first : 'Other';
      if (!menuByCategory.containsKey(category)) {
        menuByCategory[category] = [];
      }
      menuByCategory[category]!.add(menuItem);
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, categoryIndex) {
          final category = menuByCategory.keys.elementAt(categoryIndex);
          final items = menuByCategory[category]!;
          
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Category Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Text(
                  category,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[700],
                  ),
                ),
              ),
              
              // Menu Items in Category - Grid Layout
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.65, // Further reduced aspect ratio for more height
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  return _buildMenuItemCard(items[index], orderProvider, restaurantProvider.selectedRestaurant!);
                },
              ),
            ],
          );
        },
        childCount: menuByCategory.length,
      ),
    );
  }

  Widget _buildMenuItemCard(MenuItem menuItem, OrderProvider orderProvider, Restaurant restaurant) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: (menuItem.isAvailable && restaurant.isOpen)
            ? () {
                // Navigate to food detail screen instead of adding to cart
                Navigator.of(context).pushNamed('/food-detail', arguments: {
                  'menuItemId': menuItem.id,
                  'restaurantId': menuItem.restaurantId,
                });
              }
            : null,
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, // Use minimum space needed
            children: [
              // Menu Item Image
              Container(
                width: double.infinity,
                height: 80, // Further reduced height
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: Colors.grey[200],
                ),
                child: menuItem.imageUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(
                          menuItem.imageUrl!,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const Icon(Icons.fastfood, color: Colors.grey, size: 30),
              ),
              
              const SizedBox(height: 6),
              
              // Menu Item Name
              Text(
                menuItem.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              
              const SizedBox(height: 2),
              
              // Description
              Text(
                menuItem.description,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 10,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              
              const SizedBox(height: 4),
              
              // Rating and Prep Time
              Row(
                children: [
                  if (menuItem.rating > 0) ...[
                    const Icon(Icons.star, size: 10, color: Colors.amber),
                    const SizedBox(width: 2),
                    Text(
                      '${menuItem.rating.toStringAsFixed(1)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (menuItem.preparationTime > 0) ...[
                    const Icon(Icons.access_time, size: 10, color: Colors.grey),
                    const SizedBox(width: 2),
                    Text(
                      '${menuItem.preparationTime}m',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
              
              const SizedBox(height: 6),
              
              // Price and Action Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      Formatters.formatHungarianForint(menuItem.price),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (menuItem.isAvailable && restaurant.isOpen)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        iconSize: 12,
                        padding: const EdgeInsets.all(3),
                        icon: const Icon(Icons.visibility, color: Colors.white),
                        onPressed: () {
                          Navigator.of(context).pushNamed('/food-detail', arguments: {
                            'menuItemId': menuItem.id,
                            'restaurantId': menuItem.restaurantId,
                          });
                        },
                      ),
                    )
                  else if (!restaurant.isOpen)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const IconButton(
                        iconSize: 12,
                        padding: EdgeInsets.all(3),
                        icon: Icon(Icons.close, color: Colors.white),
                        onPressed: null,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Unavailable',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

