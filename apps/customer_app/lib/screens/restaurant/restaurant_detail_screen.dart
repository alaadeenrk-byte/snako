import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/order_provider.dart';
import '../../widgets/restaurant_status_widget.dart';
import '../../widgets/shop_widgets.dart';

class RestaurantDetailScreen extends StatefulWidget {
  const RestaurantDetailScreen({super.key});

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  String? _requestedRestaurantId;
  RestaurantProvider? _restaurantProvider;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restaurantProvider = context.read<RestaurantProvider>();
    final restaurantId = ModalRoute.of(context)?.settings.arguments as String?;
    if (restaurantId != null && restaurantId != _requestedRestaurantId) {
      _requestedRestaurantId = restaurantId;
      _restaurantProvider?.selectRestaurant(restaurantId);
    }
  }

  Future<void> _shareRestaurant(Restaurant restaurant) async {
    final link = ShareLinks.restaurant(restaurant.id);
    try {
      await ShareLinkService.share(
        context: context,
        link: link,
        message: AppStrings.format(
          context,
          'Discover {name} on Snako',
          values: {'name': restaurant.name},
        ),
        subject: AppStrings.translate(context, 'Share restaurant'),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not share link: {error}',
              values: {'error': error.toString()},
            ),
          ),
        ),
      );
    }
  }

  Future<void> _copyRestaurantLink(Restaurant restaurant) async {
    try {
      final copied = await ShareLinkService.copy(
        ShareLinks.restaurant(restaurant.id),
        context: context,
      );
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_tr('Link copied'))));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not share link: {error}',
              values: {'error': error.toString()},
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    // Stop menu items stream when leaving the screen to save resources
    // The stream will restart when selecting a restaurant again
    // Kept from didChangeDependencies: context lookups fail in dispose.
    _restaurantProvider?.stopMenuItemsStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const CartBar(),
      body: Consumer2<RestaurantProvider, OrderProvider>(
        builder: (context, restaurantProvider, orderProvider, child) {
          if (restaurantProvider.isLoadingSelectedRestaurant) {
            return LoadingWidget(message: _tr('Loading restaurant...'));
          }

          if (restaurantProvider.isLoading) {
            return LoadingWidget(message: _tr('Loading restaurant...'));
          }

          if (_requestedRestaurantId != null &&
              restaurantProvider.selectedRestaurant == null &&
              restaurantProvider.error == null) {
            return LoadingWidget(message: _tr('Loading restaurant...'));
          }

          if (restaurantProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error, size: 64, color: SnakoColors.harissa),
                  SizedBox(height: 16),
                  Text(
                    restaurantProvider.error!,
                    style: TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final restaurantId =
                          ModalRoute.of(context)?.settings.arguments as String?;
                      if (restaurantId != null) {
                        restaurantProvider.selectRestaurant(restaurantId);
                      }
                    },
                    child: Text(_tr('Retry')),
                  ),
                ],
              ),
            );
          }

          final restaurant = restaurantProvider.selectedRestaurant;
          if (restaurant == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    _tr('Restaurant not found'),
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
                actions: [
                  IconButton(
                    tooltip: _tr('Share restaurant'),
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => _shareRestaurant(restaurant),
                  ),
                  IconButton(
                    tooltip: _tr('Copy link'),
                    icon: const Icon(Icons.copy_outlined),
                    onPressed: () => _copyRestaurantLink(restaurant),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background:
                      restaurant.imageUrl != null
                          ? Image.network(
                            restaurant.imageUrl!,
                            fit: BoxFit.cover,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.prefer,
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
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          RestaurantStatusWidget(restaurant: restaurant),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(restaurant.description),
                      const SizedBox(height: 12),
                      // The store's note (e.g. very busy) and running offers.
                      StoreExtrasPanel(restaurantId: restaurant.id),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.access_time),
                          const SizedBox(width: 4),
                          Text(
                            AppStrings.format(
                              context,
                              '{minutes} min',
                              values: {
                                'minutes':
                                    '~${restaurant.typicalPrepMin + 10}',
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          const Icon(Icons.local_shipping),
                          const SizedBox(width: 4),
                          Text(
                            AppStrings.format(
                              context,
                              '{amount} delivery',
                              values: {
                                'amount':
                                    '${AppStrings.translate(context, 'from')} ${Formatters.formatPrice(150)}',
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Score and reviews from customers' delivered orders.
                      RatingBadge(
                        role: RatingRole.store,
                        targetId: restaurant.id,
                        showTags: true,
                      ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          AppStrings.translate(context, 'Customer reviews'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        children: [
                          ReviewsList(
                            role: RatingRole.store,
                            targetId: restaurant.id,
                          ),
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
                    _tr('Menu'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              if (restaurantProvider.menuItems.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: EmptyStateWidget(
                      title: _tr('No menu items'),
                      message: _tr(
                        'This restaurant has no menu items available',
                      ),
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

  Widget _buildMenuByCategories(
    RestaurantProvider restaurantProvider,
    OrderProvider orderProvider,
  ) {
    // Group menu items by category
    final Map<String, List<MenuItem>> menuByCategory = {};

    for (final menuItem in restaurantProvider.menuItems) {
      final category =
          menuItem.categories.isNotEmpty ? menuItem.categories.first : 'Other';
      if (!menuByCategory.containsKey(category)) {
        menuByCategory[category] = [];
      }
      menuByCategory[category]!.add(menuItem);
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, categoryIndex) {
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
                  color: SnakoColors.harissa,
                ),
              ),
            ),

            // Menu Items in Category - Grid Layout
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                childAspectRatio: 0.74,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                return _buildMenuItemCard(
                  items[index],
                  orderProvider,
                  restaurantProvider.selectedRestaurant!,
                );
              },
            ),
          ],
        );
      }, childCount: menuByCategory.length),
    );
  }

  Widget _buildMenuItemCard(
    MenuItem menuItem,
    OrderProvider orderProvider,
    Restaurant restaurant,
  ) => DishCard(
    item: menuItem,
    storeOpen: restaurant.isOpen,
    width: double.infinity,
  );
}
