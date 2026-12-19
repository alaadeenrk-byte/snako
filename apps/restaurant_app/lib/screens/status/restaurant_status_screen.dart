import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/restaurant_provider.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/auth_provider.dart';

class RestaurantStatusScreen extends StatefulWidget {
  const RestaurantStatusScreen({super.key});

  @override
  State<RestaurantStatusScreen> createState() => _RestaurantStatusScreenState();
}

class _RestaurantStatusScreenState extends State<RestaurantStatusScreen> {
  bool _isLoading = false;
  String? _error;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('Restaurant Status')),
        backgroundColor: SnakoColors.harissa,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                context.read<RestaurantProvider>().loadRestaurant(
                  authProvider.user!.id,
                );
              }
            },
          ),
        ],
      ),
      body: Consumer<RestaurantProvider>(
        builder: (context, restaurantProvider, child) {
          if (restaurantProvider.isLoading) {
            return LoadingWidget(message: _tr('Loading restaurant status...'));
          }

          if (restaurantProvider.error != null) {
            return CustomErrorWidget(
              message: restaurantProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  restaurantProvider.loadRestaurant(authProvider.user!.id);
                }
              },
            );
          }

          final restaurant = restaurantProvider.restaurant;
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

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Restaurant Info Card
                _buildRestaurantInfoCard(restaurant),
                const SizedBox(height: 24),

                // Status Toggle Card
                _buildStatusToggleCard(restaurant),
                const SizedBox(height: 24),

                // Status Information Card
                _buildStatusInfoCard(restaurant),
                const SizedBox(height: 24),

                // Menu Items Status Card
                _buildMenuItemsStatusCard(restaurant),
                const SizedBox(height: 24),

                // Error message
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SnakoColors.harissa.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: SnakoColors.harissa.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error, color: SnakoColors.harissa),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRestaurantInfoCard(Restaurant restaurant) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.restaurant, color: SnakoColors.harissa, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        restaurant.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        restaurant.address,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    'Rating',
                    '${restaurant.rating.toStringAsFixed(1)} ',
                    SnakoColors.semoule,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Reviews',
                    '${restaurant.reviewCount}',
                    SnakoColors.harissa,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Preparation time',
                    AppStrings.format(
                      context,
                      '{minutes} min',
                      values: {'minutes': restaurant.typicalPrepMin.toString()},
                    ),
                    SnakoColors.mintTea,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // What customers say: answer once, or report an abusive review.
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
                  canReply: true,
                  canReport: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          _tr(label),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildStatusToggleCard(Restaurant restaurant) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  restaurant.isOpen ? Icons.check_circle : Icons.cancel,
                  color:
                      restaurant.isOpen
                          ? SnakoColors.mintTea
                          : SnakoColors.harissa,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr(
                          restaurant.isOpen
                              ? 'Restaurant is OPEN'
                              : 'Restaurant is CLOSED',
                        ),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color:
                              restaurant.isOpen
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      Text(
                        _tr(
                          restaurant.isOpen
                              ? 'Accepting orders from customers'
                              : 'Not accepting orders from customers',
                        ),
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _tr('Toggle restaurant status:'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: restaurant.isOpen,
                  onChanged:
                      _isLoading
                          ? null
                          : (value) {
                            _toggleRestaurantStatus(restaurant, value);
                          },
                  activeColor: SnakoColors.mintTea,
                  inactiveThumbColor: SnakoColors.harissa,
                  inactiveTrackColor: SnakoColors.harissa.withValues(
                    alpha: 0.2,
                  ),
                ),
              ],
            ),
            if (_isLoading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text(_tr('Updating status...')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusInfoCard(Restaurant restaurant) {
    return Card(
      color:
          restaurant.isOpen
              ? SnakoColors.mintTea.withValues(alpha: 0.08)
              : SnakoColors.harissa.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  restaurant.isOpen ? Icons.info : Icons.warning,
                  color:
                      restaurant.isOpen
                          ? SnakoColors.mintTea
                          : SnakoColors.harissa,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  _tr(
                    restaurant.isOpen
                        ? 'Open Status Information'
                        : 'Closed Status Information',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color:
                        restaurant.isOpen
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (restaurant.isOpen) ...[
              _buildStatusInfoItem(
                'Customers can browse your menu',
                'All menu items are visible to customers',
              ),
              _buildStatusInfoItem(
                'Customers can place orders',
                'Orders will be sent to your restaurant app',
              ),
              _buildStatusInfoItem(
                'You will receive notifications',
                'New orders will trigger notifications',
              ),
              _buildStatusInfoItem(
                'Drivers can accept deliveries',
                'Your orders will appear in driver app',
              ),
            ] else ...[
              _buildStatusInfoItem(
                'Menu items are hidden',
                'Customers cannot see your menu items',
              ),
              _buildStatusInfoItem(
                'No new orders accepted',
                'Customers cannot place orders',
              ),
              _buildStatusInfoItem(
                'Existing orders continue',
                'Orders already placed will be processed',
              ),
              _buildStatusInfoItem(
                'Drivers cannot accept new deliveries',
                'Only existing orders will be delivered',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusInfoItem(String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr(title),
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          Text(
            _tr(description),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItemsStatusCard(Restaurant restaurant) {
    final availableItems =
        restaurant.menuItems.where((item) => item.isAvailable).length;
    final totalItems = restaurant.menuItems.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.restaurant_menu,
                  color: SnakoColors.harissa,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  _tr('Menu Items Status'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMenuInfoItem(
                    _tr('Total Items'),
                    '$totalItems',
                    SnakoColors.harissa,
                  ),
                ),
                Expanded(
                  child: _buildMenuInfoItem(
                    _tr('Available'),
                    '$availableItems',
                    SnakoColors.mintTea,
                  ),
                ),
                Expanded(
                  child: _buildMenuInfoItem(
                    _tr('Unavailable'),
                    '${totalItems - availableItems}',
                    SnakoColors.harissa,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (restaurant.isOpen && availableItems == 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SnakoColors.harissa.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SnakoColors.harissa.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: SnakoColors.harissa, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _tr(
                          'Warning: No menu items are available. Customers cannot place orders.',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuInfoItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          _tr(label),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Future<void> _toggleRestaurantStatus(
    Restaurant restaurant,
    bool newStatus,
  ) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final restaurantProvider = context.read<RestaurantProvider>();

      final updatedRestaurant = restaurant.copyWith(
        isOpen: newStatus,
        updatedAt: DateTime.now(),
      );

      await restaurantProvider.updateRestaurant(updatedRestaurant);

      if (restaurantProvider.error == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                newStatus
                    ? 'Restaurant is now OPEN for orders'
                    : 'Restaurant is now CLOSED for orders',
              ),
            ),
            backgroundColor:
                newStatus ? SnakoColors.mintTea : SnakoColors.harissa,
          ),
        );
      } else {
        setState(() {
          _error = _tr('Failed to update restaurant status');
        });
      }
    } catch (e) {
      setState(() {
        _error = AppStrings.format(
          context,
          'Error: {error}',
          values: {'error': e.toString()},
        );
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
}
