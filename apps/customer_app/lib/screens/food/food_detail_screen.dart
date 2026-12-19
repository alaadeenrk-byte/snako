import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/order_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/shop_widgets.dart';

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

  /// Drinks the customer ticked (dishes with drink choices).
  final Set<String> _drinks = {};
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
      final menuItems = await restaurantProvider.getRestaurantMenu(
        widget.restaurantId,
      );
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
      // The quantity and the customer's note go with the dish.
      // Drinks: one of each ticked drink, times the quantity.
      final drinks = _menuItem!.drinkOptions.where(_drinks.contains).toList();
      orderProvider.addToCart(
        OrderItem.fromMenuItem(
          _menuItem!,
          quantity: _quantity * (drinks.isEmpty ? 1 : drinks.length),
          note: _note.text,
          customizations: [
            for (final d in drinks) _quantity > 1 ? '$_quantity× $d' : d,
          ],
        ),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              '{item} x{quantity} added to cart',
              values: {
                'item': _menuItem!.name,
                'quantity': _quantity.toString(),
              },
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
  }

  void _toggleFavorite() async {
    // Favourites are saved to the account: guests sign in first.
    if (context.read<AuthProvider>().user == null) {
      Navigator.of(context).pushNamed('/login');
      return;
    }
    if (_menuItem != null) {
      final favoritesProvider = context.read<FavoritesProvider>();
      final authProvider = context.read<AuthProvider>();

      if (_isFavorite) {
        await favoritesProvider.removeFromFavorites(
          authProvider.user!.id,
          _menuItem!.id,
        );
      } else {
        await favoritesProvider.addToFavorites(
          authProvider.user!.id,
          _menuItem!,
        );
      }

      setState(() {
        _isFavorite = !_isFavorite;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(
              context,
              _isFavorite ? 'Added to favorites' : 'Removed from favorites',
            ),
          ),
          backgroundColor:
              _isFavorite ? SnakoColors.mintTea : SnakoColors.harissa,
        ),
      );
    }
  }

  Future<void> _shareDish() async {
    final menuItem = _menuItem;
    if (menuItem == null) return;

    try {
      final link = ShareLinks.dish(
        restaurantId: menuItem.restaurantId,
        menuItemId: menuItem.id,
      );
      await ShareLinkService.share(
        context: context,
        link: link,
        message: AppStrings.format(
          context,
          'Try {dish} from {restaurant} on Snako',
          values: {
            'dish': menuItem.name,
            'restaurant':
                _restaurant?.name ??
                AppStrings.translate(context, 'Restaurant'),
          },
        ),
        subject: AppStrings.translate(context, 'Share dish'),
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

  Future<void> _copyDishLink() async {
    final menuItem = _menuItem;
    if (menuItem == null) return;

    try {
      final copied = await ShareLinkService.copy(
        ShareLinks.dish(
          restaurantId: menuItem.restaurantId,
          menuItemId: menuItem.id,
        ),
        context: context,
      );
      if (!mounted || !copied) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.translate(context, 'Link copied'))),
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

  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final scheme = Theme.of(context).colorScheme;
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(),
        body: LoadingWidget(message: tr('Loading...')),
      );
    }
    final item = _menuItem;
    if (_error != null || item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: CustomErrorWidget(
          message: _error ?? 'Menu item not found',
          onRetry: _loadData,
        ),
      );
    }
    final storeOpen = _restaurant?.isOpen ?? true;
    final needsDrink = item.hasDrinkChoices && _drinks.isEmpty;
    final canOrder = item.isAvailable && storeOpen && !needsDrink;
    final units =
        _quantity *
        (item.hasDrinkChoices && _drinks.isNotEmpty ? _drinks.length : 1);
    final total = Formatters.formatPrice(item.price * units);
    return Scaffold(
      appBar: AppBar(
        title: Text(item.name),
        actions: [
          IconButton(
            tooltip: tr('Share'),
            icon: const Icon(Icons.share_outlined),
            onPressed: _shareDish,
          ),
          IconButton(
            tooltip: tr('Favorites'),
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? SnakoColors.harissa : null,
            ),
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      // Quantity and the add button stay in reach while reading.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: tr('Less'),
                      onPressed:
                          _quantity > 1
                              ? () => setState(() => _quantity--)
                              : null,
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '$_quantity',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('More'),
                      onPressed:
                          _quantity < 20
                              ? () => setState(() => _quantity++)
                              : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: canOrder ? _addToCart : null,
                  child: Text(
                    canOrder
                        ? '${tr('Add to cart')} · $total'
                        : needsDrink && item.isAvailable && storeOpen
                        ? tr('Choose your drinks')
                        : tr(
                          storeOpen
                              ? 'This item is currently unavailable'
                              : 'The store is closed',
                        ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        children: [
          PhotoGallery(images: item.images),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      Formatters.formatPrice(item.price),
                      style: Theme.of(
                        context,
                      ).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.schedule, size: 16),
                      label: Text(
                        AppStrings.format(
                          context,
                          '{minutes} min',
                          values: {'minutes': '${item.preparationTime}'},
                        ),
                      ),
                    ),
                    for (final category in item.categories)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(tr(category)),
                      ),
                  ],
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    item.description,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                ],
                if (_restaurant != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.storefront),
                      title: Text(_restaurant!.name),
                      subtitle: Text(tr('See the full menu')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap:
                          () => Navigator.of(context).pushNamed(
                            '/restaurant-detail',
                            arguments: _restaurant!.id,
                          ),
                    ),
                  ),
                ],
                // Drinks: tick the ones you want (the store's checklist).
                if (item.hasDrinkChoices) ...[
                  const SizedBox(height: 20),
                  Text(
                    tr('Choose your drinks'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    tr('Tick one or more. The quantity is for each drink.'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final drink in item.drinkOptions)
                          CheckboxListTile(
                            dense: true,
                            value: _drinks.contains(drink),
                            title: Text(tr(drink)),
                            secondary: const Icon(Icons.local_drink),
                            onChanged:
                                (v) => setState(() {
                                  if (v == true) {
                                    _drinks.add(drink);
                                  } else {
                                    _drinks.remove(drink);
                                  }
                                }),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text(
                  tr('Your note for this dish'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 200,
                  decoration: InputDecoration(
                    hintText: tr(
                      'For example: no onions, extra sauce, well done…',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
