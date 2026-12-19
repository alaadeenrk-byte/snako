import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../../providers/order_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/shop_widgets.dart';

/// The customer's home page, built to get from "hungry" to "ordered" fast:
/// search and categories on top, then today's offers, the most ordered
/// dishes (one tap to add), then the restaurants. A cart bar stays at the
/// bottom as soon as the cart has something in it.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static const _categories = <(String, IconData)>[
    ('All', Icons.apps),
    ('Pizza', Icons.local_pizza),
    ('Burger', Icons.lunch_dining),
    ('Fast Food', Icons.fastfood),
    ('Main Course', Icons.restaurant),
    ('Appetizers', Icons.tapas),
    ('Dessert', Icons.cake),
    ('Beverages', Icons.local_drink),
    ('Healthy', Icons.eco),
    ('Seafood', Icons.set_meal),
    ('Asian', Icons.ramen_dining),
    ('Italian', Icons.dinner_dining),
    ('Mexican', Icons.local_dining),
    ('Vegetarian', Icons.spa),
    ('Vegan', Icons.grass),
    ('Other', Icons.more_horiz),
  ];

  final _search = TextEditingController();
  String _category = 'All';
  late final Stream<List<StoreOffer>> _offers = OfferService.running();

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool force = false}) async {
    final provider = context.read<RestaurantProvider>();
    // Closed stores too: they are listed last and dimmed, and their dishes
    // stay visible (marked "Closed") so the page never looks empty.
    await provider.loadAllRestaurants();
    if (force || !provider.allMenuItemsLoaded) {
      await provider.loadAllMenuItems().timeout(
        const Duration(seconds: 15),
        onTimeout: () {},
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openStore(String id) =>
      Navigator.of(context).pushNamed('/restaurant-detail', arguments: id);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const SnakoLogo(width: 120, height: 38),
        centerTitle: false,
        backgroundColor: scheme.surface,
        elevation: 0,
        actions: [
          Consumer<OrderProvider>(
            builder:
                (context, orders, _) => IconButton(
                  tooltip: _tr('Cart'),
                  onPressed: () => Navigator.of(context).pushNamed('/cart'),
                  icon: Badge(
                    isLabelVisible: orders.cartItemCount > 0,
                    label: Text('${orders.cartItemCount}'),
                    child: const Icon(Icons.shopping_cart_outlined),
                  ),
                ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: const CartBar(),
      body: Consumer<RestaurantProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.restaurants.isEmpty) {
            return LoadingWidget(message: _tr('Loading restaurants...'));
          }
          if (provider.error != null && provider.restaurants.isEmpty) {
            return CustomErrorWidget(
              message: provider.error!,
              onRetry: () => _load(force: true),
            );
          }
          return RefreshIndicator(
            onRefresh: () => _load(force: true),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _searchField(scheme),
                _categoryChips(scheme),
                ..._content(provider),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _searchField(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: _tr('What do you want to eat?'),
        prefixIcon: const Icon(Icons.search),
        suffixIcon:
            _search.text.isEmpty
                ? null
                : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(_search.clear),
                ),
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _categoryChips(ColorScheme scheme) => SizedBox(
    height: 48,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _categories.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final (name, icon) = _categories[index];
        final selected = _category == name;
        return ChoiceChip(
          selected: selected,
          showCheckmark: false,
          avatar: Icon(
            icon,
            size: 18,
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
          label: Text(_tr(name)),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: selected ? scheme.onPrimary : scheme.onSurface,
          ),
          selectedColor: scheme.primary,
          onSelected: (_) => setState(() => _category = name),
        );
      },
    ),
  );

  List<Widget> _content(RestaurantProvider provider) {
    final stores = {for (final r in provider.restaurants) r.id: r};
    final query = _search.text.trim().toLowerCase();
    final browsing = query.isEmpty && _category == 'All';

    // Dishes of stores we know, most ordered first.
    final dishes =
        provider.allMenuItems
            .where((d) => stores.containsKey(d.restaurantId))
            .toList()
          ..sort((a, b) {
            final byOrders = b.orderCount.compareTo(a.orderCount);
            return byOrders != 0 ? byOrders : b.rating.compareTo(a.rating);
          });
    bool open(MenuItem d) => stores[d.restaurantId]?.isOpen ?? false;

    if (browsing) {
      final popular =
          [
            ...dishes.where((d) => d.isAvailable && open(d)),
            ...dishes.where((d) => !(d.isAvailable && open(d))),
          ].take(12).toList();
      final sortedStores = [
        ...provider.restaurants.where((r) => r.isOpen),
        ...provider.restaurants.where((r) => !r.isOpen),
      ];
      return [
        _offersRow(stores),
        if (provider.isLoadingMenuItems && dishes.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (popular.isNotEmpty) ...[
          const SectionHeader(
            title: 'Most ordered',
            subtitle: 'Tap + to add it to your cart',
          ),
          SizedBox(
            height: 232,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: popular.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final dish = popular[index];
                return DishCard(
                  item: dish,
                  storeName: stores[dish.restaurantId]?.name,
                  storeOpen: open(dish),
                  badge:
                      index < 3 && dish.orderCount > 0 ? _tr('🔥 Top') : null,
                );
              },
            ),
          ),
        ],
        SectionHeader(
          title: 'Restaurants',
          onSeeAll:
              sortedStores.length > 4
                  ? () => Navigator.of(context).pushNamed('/restaurants')
                  : null,
        ),
        if (sortedStores.isEmpty)
          const EmptyStateWidget(
            title: 'No restaurants available',
            message: 'Check back later for new restaurants',
            icon: Icons.restaurant,
          )
        else
          for (final store in sortedStores) _storeCard(store),
      ];
    }

    // Search or a category: matching dishes, then matching stores.
    bool dishMatches(MenuItem d) {
      final inCategory =
          _category == 'All' ||
          d.categories.any((c) => c.toLowerCase() == _category.toLowerCase());
      final inSearch =
          query.isEmpty ||
          d.name.toLowerCase().contains(query) ||
          d.description.toLowerCase().contains(query);
      return inCategory && inSearch;
    }

    final foundDishes = dishes.where(dishMatches).toList();
    final storeIds = foundDishes.map((d) => d.restaurantId).toSet();
    final foundStores =
        provider.restaurants.where((r) {
          final byName =
              query.isNotEmpty &&
              _category == 'All' &&
              (r.name.toLowerCase().contains(query) ||
                  r.description.toLowerCase().contains(query));
          return byName || storeIds.contains(r.id);
        }).toList();

    if (foundDishes.isEmpty && foundStores.isEmpty) {
      return [
        const SizedBox(height: 40),
        const EmptyStateWidget(
          title: 'Nothing found',
          message: 'Try another word or another category',
          icon: Icons.search_off,
        ),
        Center(
          child: TextButton(
            onPressed:
                () => setState(() {
                  _search.clear();
                  _category = 'All';
                }),
            child: Text(_tr('Show everything')),
          ),
        ),
      ];
    }
    return [
      if (foundDishes.isNotEmpty) ...[
        const SectionHeader(title: 'Dishes'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 190).floor().clamp(2, 6);
              final width =
                  (constraints.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final dish in foundDishes)
                    SizedBox(
                      height: 232,
                      child: DishCard(
                        item: dish,
                        width: width,
                        storeName: stores[dish.restaurantId]?.name,
                        storeOpen: open(dish),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
      if (foundStores.isNotEmpty) ...[
        const SectionHeader(title: 'Restaurants'),
        for (final store in foundStores) _storeCard(store),
      ],
    ];
  }

  /// Round store photos with their discount: today's offers.
  Widget _offersRow(Map<String, Restaurant> stores) {
    return StreamBuilder<List<StoreOffer>>(
      stream: _offers,
      builder: (context, snapshot) {
        // One bubble per store: its biggest offer.
        final best = <String, StoreOffer>{};
        for (final offer in snapshot.data ?? const <StoreOffer>[]) {
          if (!stores.containsKey(offer.restaurantId)) continue;
          final current = best[offer.restaurantId];
          if (current == null || offer.value > current.value) {
            best[offer.restaurantId] = offer;
          }
        }
        if (best.isEmpty) return const SizedBox.shrink();
        final offers = best.values.toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Offers',
              subtitle: 'Discounts applied automatically in your cart',
            ),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: offers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final offer = offers[index];
                  return OfferBubble(
                    offer: offer,
                    imageUrl: stores[offer.restaurantId]?.imageUrl,
                    onTap: () => _openStore(offer.restaurantId),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _storeCard(Restaurant store) {
    final scheme = Theme.of(context).colorScheme;
    Widget chip(IconData icon, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: InkWell(
          onTap: () => _openStore(store.id),
          child: Opacity(
            opacity: store.isOpen ? 1 : 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 150,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      IgnorePointer(
                        child: ShopImage(
                          url: store.imageUrl,
                          placeholder: Icons.storefront,
                        ),
                      ),
                      if (!store.isOpen)
                        Container(
                          color: Colors.black45,
                          alignment: Alignment.center,
                          child: Text(
                            _tr('Closed'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (store.description.isNotEmpty)
                        Text(
                          store.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          chip(
                            Icons.schedule,
                            AppStrings.format(
                              context,
                              '{minutes} min',
                              values: {
                                // Learned preparation time + a usual ride.
                                'minutes': '~${store.typicalPrepMin + 10}',
                              },
                            ),
                          ),
                          // Score from delivered orders (Snako keeps it).
                          chip(
                            Icons.star_rounded,
                            store.reviewCount == 0
                                ? AppStrings.translate(context, 'New')
                                : '${store.rating.toStringAsFixed(1)} (${store.reviewCount})',
                          ),
                          chip(
                            Icons.delivery_dining,
                            // Set from the road distance at checkout.
                            '${AppStrings.translate(context, 'from')} ${Formatters.formatPrice(150)}',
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
      ),
    );
  }
}
