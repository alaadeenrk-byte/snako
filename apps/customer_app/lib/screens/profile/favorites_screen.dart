import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      await context.read<FavoritesProvider>().loadFavorites(
        authProvider.user!.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'My Favorites')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadFavorites,
          ),
        ],
      ),
      body: Consumer3<FavoritesProvider, AuthProvider, RestaurantProvider>(
        builder: (
          context,
          favoritesProvider,
          authProvider,
          restaurantProvider,
          child,
        ) {
          if (favoritesProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (favoritesProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: SnakoColors.harissa,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppStrings.translate(context, 'Error loading favorites'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    favoritesProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    text: AppStrings.translate(context, 'Retry'),
                    onPressed: _loadFavorites,
                  ),
                ],
              ),
            );
          }

          // Filter favorites based on search query
          final filteredFavorites =
              _searchQuery.isEmpty
                  ? favoritesProvider.favorites
                  : favoritesProvider.searchFavorites(_searchQuery);

          if (filteredFavorites.isEmpty) {
            return Column(
              children: [
                // Search bar
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: AppStrings.translate(
                        context,
                        'Search favorites...',
                      ),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon:
                          _searchQuery.isNotEmpty
                              ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                  });
                                },
                              )
                              : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                  ),
                ),
                // Empty state
                Expanded(
                  child: EmptyStateWidget(
                    title:
                        _searchQuery.isEmpty
                            ? AppStrings.translate(context, 'No Favorites Yet')
                            : AppStrings.translate(context, 'No Results Found'),
                    message:
                        _searchQuery.isEmpty
                            ? AppStrings.translate(
                              context,
                              'Add some delicious food to your favorites to see them here',
                            )
                            : AppStrings.translate(
                              context,
                              'Try searching with different keywords',
                            ),
                    icon:
                        _searchQuery.isEmpty
                            ? Icons.favorite_border
                            : Icons.search_off,
                    action:
                        _searchQuery.isEmpty
                            ? CustomButton(
                              text: AppStrings.translate(
                                context,
                                'Browse Food',
                              ),
                              onPressed: () {
                                Navigator.of(context).pushNamed('/');
                              },
                            )
                            : null,
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: AppStrings.translate(
                      context,
                      'Search favorites...',
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon:
                        _searchQuery.isNotEmpty
                            ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                            : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                ),
              ),
              // Favorites list
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredFavorites.length,
                  itemBuilder: (context, index) {
                    final favorite = filteredFavorites[index];
                    return _buildFavoriteCard(context, favorite);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFavoriteCard(BuildContext context, MenuItem favorite) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          // Navigate to food detail screen
          Navigator.of(context).pushNamed(
            '/food-detail',
            arguments: {
              'menuItemId': favorite.id,
              'restaurantId': favorite.restaurantId,
            },
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Food image
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey[200],
                ),
                child:
                    favorite.imageUrl != null
                        ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            favorite.imageUrl!,
                            fit: BoxFit.cover,
                          ),
                        )
                        : const Icon(
                          Icons.fastfood,
                          color: Colors.grey,
                          size: 30,
                        ),
              ),
              const SizedBox(width: 12),
              // Food details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      favorite.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      favorite.description,
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (favorite.preparationTime > 0) ...[
                          const Icon(
                            Icons.access_time,
                            size: 16,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppStrings.format(
                              context,
                              '{minutes} min',
                              values: {
                                'minutes': '${favorite.preparationTime}',
                              },
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          Formatters.formatPrice(favorite.price),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        Row(
                          children: [
                            // Add to cart button
                            IconButton(
                              icon: const Icon(Icons.add_shopping_cart),
                              onPressed: () {
                                _addToCart(favorite);
                              },
                              tooltip: AppStrings.translate(
                                context,
                                'Add to Cart',
                              ),
                            ),
                            // Remove from favorites button
                            IconButton(
                              icon: const Icon(
                                Icons.favorite,
                                color: SnakoColors.harissa,
                              ),
                              onPressed: () {
                                _removeFromFavorites(favorite);
                              },
                              tooltip: AppStrings.translate(
                                context,
                                'Remove from Favorites',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addToCart(MenuItem favorite) {
    final orderProvider = context.read<OrderProvider>();
    final orderItem = OrderItem.fromMenuItem(favorite);

    orderProvider.addToCart(orderItem);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.format(
            context,
            '{name} added to cart',
            values: {'name': favorite.name},
          ),
        ),
        backgroundColor: SnakoColors.mintTea,
        action: SnackBarAction(
          label: AppStrings.translate(context, 'View Cart'),
          textColor: Colors.white,
          onPressed: () {
            Navigator.of(context).pushNamed('/cart');
          },
        ),
      ),
    );
  }

  void _removeFromFavorites(MenuItem favorite) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Remove from Favorites')),
            content: Text(
              AppStrings.format(
                context,
                'Are you sure you want to remove "{name}" from your favorites?',
                values: {'name': favorite.name},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              CustomButton(
                text: AppStrings.translate(context, 'Remove'),
                onPressed: () async {
                  Navigator.of(context).pop();

                  final authProvider = context.read<AuthProvider>();
                  if (authProvider.user != null) {
                    await context.read<FavoritesProvider>().removeFromFavorites(
                      authProvider.user!.id,
                      favorite.id,
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppStrings.format(
                            context,
                            '{name} removed from favorites',
                            values: {'name': favorite.name},
                          ),
                        ),
                        backgroundColor: SnakoColors.harissa,
                      ),
                    );
                  }
                },
                backgroundColor: SnakoColors.harissa,
              ),
            ],
          ),
    );
  }
}
