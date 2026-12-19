import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/restaurant_status_widget.dart';

class RestaurantListScreen extends StatefulWidget {
  const RestaurantListScreen({super.key});

  @override
  State<RestaurantListScreen> createState() => _RestaurantListScreenState();
}

class _RestaurantListScreenState extends State<RestaurantListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _sortBy = 'name'; // Default sort by name

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RestaurantProvider>().loadAllRestaurants();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'All Restaurants')),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: (value) {
              setState(() {
                _sortBy = value;
              });
            },
            itemBuilder:
                (context) => [
                  PopupMenuItem(
                    value: 'delivery_time',
                    child: Row(
                      children: [
                        Icon(Icons.access_time, color: SnakoColors.harissa),
                        SizedBox(width: 8),
                        Text(
                          AppStrings.translate(
                            context,
                            'Sort by Delivery Time',
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'rating',
                    child: Row(
                      children: [
                        Icon(Icons.star_rounded, color: SnakoColors.semoule),
                        SizedBox(width: 8),
                        Text(AppStrings.translate(context, 'Sort by rating')),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'name',
                    child: Row(
                      children: [
                        Icon(Icons.sort_by_alpha, color: SnakoColors.harissa),
                        SizedBox(width: 8),
                        Text(AppStrings.translate(context, 'Sort by Name')),
                      ],
                    ),
                  ),
                ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: AppStrings.translate(
                  context,
                  'Search restaurants...',
                ),
                prefixIcon: const Icon(Icons.search),
                suffixIcon:
                    _searchController.text.isNotEmpty
                        ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                        : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
              ),
              onChanged: (value) {
                setState(() {});
              },
            ),
          ),

          // Sort indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(_getSortIcon(), size: 16, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Text(
                  AppStrings.format(
                    context,
                    'Sorted by {option}',
                    values: {
                      'option': AppStrings.translate(context, _getSortLabel()),
                    },
                  ),
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ),

          // Restaurant List
          Expanded(
            child: Consumer<RestaurantProvider>(
              builder: (context, restaurantProvider, child) {
                if (restaurantProvider.isLoading) {
                  return LoadingWidget(
                    message: AppStrings.translate(
                      context,
                      'Loading restaurants...',
                    ),
                  );
                }

                if (restaurantProvider.error != null) {
                  return CustomErrorWidget(
                    message: restaurantProvider.error!,
                    onRetry: () {
                      restaurantProvider.loadAllRestaurants();
                    },
                  );
                }

                final restaurants = _getFilteredAndSortedRestaurants(
                  restaurantProvider,
                );

                if (restaurants.isEmpty) {
                  return EmptyStateWidget(
                    title:
                        _searchController.text.isEmpty
                            ? AppStrings.translate(
                              context,
                              'No restaurants available',
                            )
                            : AppStrings.translate(
                              context,
                              'No restaurants found',
                            ),
                    message:
                        _searchController.text.isEmpty
                            ? AppStrings.translate(
                              context,
                              'Check back later for new restaurants',
                            )
                            : AppStrings.translate(
                              context,
                              'Try searching with different keywords',
                            ),
                    icon: Icons.restaurant,
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: restaurants.length,
                  itemBuilder: (context, index) {
                    final restaurant = restaurants[index];
                    return _buildRestaurantCard(restaurant);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRestaurantCard(restaurant) {
    return RestaurantCardWithStatus(
      restaurant: restaurant,
      onTap:
          restaurant.isOpen
              ? () {
                Navigator.of(
                  context,
                ).pushNamed('/restaurant-detail', arguments: restaurant.id);
              }
              : null,
    );
  }

  List _getFilteredAndSortedRestaurants(RestaurantProvider restaurantProvider) {
    List restaurants = List.of(restaurantProvider.restaurants);

    // Filter by search
    if (_searchController.text.isNotEmpty) {
      restaurants = restaurantProvider.searchRestaurants(
        _searchController.text,
      );
    }

    // Sort restaurants
    restaurants.sort((a, b) {
      switch (_sortBy) {
        case 'delivery_time':
          return a.typicalPrepMin.compareTo(b.typicalPrepMin);
        // Best rated first; more reviews win a tie.
        case 'rating':
          final byScore = b.rating.compareTo(a.rating);
          return byScore != 0 ? byScore : b.reviewCount.compareTo(a.reviewCount);
        case 'name':
          return a.name.compareTo(b.name);
        default:
          return 0;
      }
    });

    return restaurants;
  }

  IconData _getSortIcon() {
    switch (_sortBy) {
      case 'delivery_time':
        return Icons.access_time;
      case 'rating':
        return Icons.star_rounded;
      case 'name':
        return Icons.sort_by_alpha;
      default:
        return Icons.sort;
    }
  }

  String _getSortLabel() {
    switch (_sortBy) {
      case 'delivery_time':
        return 'Delivery Time';
      case 'rating':
        return 'Rating';
      case 'name':
        return 'Name';
      default:
        return 'Default';
    }
  }
}
