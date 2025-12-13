import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/auth_provider.dart';

class RestaurantStatusScreen extends StatefulWidget {
  const RestaurantStatusScreen({super.key});

  @override
  State<RestaurantStatusScreen> createState() => _RestaurantStatusScreenState();
}

class _RestaurantStatusScreenState extends State<RestaurantStatusScreen> {
  bool _isLoading = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Restaurant Status'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                context.read<RestaurantProvider>().loadRestaurant(authProvider.user!.id);
              }
            },
          ),
        ],
      ),
      body: Consumer<RestaurantProvider>(
        builder: (context, restaurantProvider, child) {
          if (restaurantProvider.isLoading) {
            return const LoadingWidget(message: 'Loading restaurant status...');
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
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error, color: Colors.red.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(color: Colors.red.shade700),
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
                Icon(Icons.restaurant, color: Colors.orange.shade700, size: 24),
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
                    Colors.amber,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Reviews',
                    '${restaurant.reviewCount}',
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Delivery Time',
                    '${restaurant.estimatedDeliveryTime} min',
                    Colors.green,
                  ),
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
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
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
                  color: restaurant.isOpen ? Colors.green : Colors.red,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        restaurant.isOpen ? 'Restaurant is OPEN' : 'Restaurant is CLOSED',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: restaurant.isOpen ? Colors.green : Colors.red,
                        ),
                      ),
                      Text(
                        restaurant.isOpen 
                            ? 'Accepting orders from customers'
                            : 'Not accepting orders from customers',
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
                    'Toggle restaurant status:',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: restaurant.isOpen,
                  onChanged: _isLoading ? null : (value) {
                    _toggleRestaurantStatus(restaurant, value);
                  },
                  activeColor: Colors.green,
                  inactiveThumbColor: Colors.red,
                  inactiveTrackColor: Colors.red.shade200,
                ),
              ],
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Updating status...'),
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
      color: restaurant.isOpen ? Colors.green.shade50 : Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  restaurant.isOpen ? Icons.info : Icons.warning,
                  color: restaurant.isOpen ? Colors.green.shade700 : Colors.red.shade700,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  restaurant.isOpen ? 'Open Status Information' : 'Closed Status Information',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: restaurant.isOpen ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (restaurant.isOpen) ...[
              _buildStatusInfoItem(
                ' Customers can browse your menu',
                'All menu items are visible to customers',
              ),
              _buildStatusInfoItem(
                ' Customers can place orders',
                'Orders will be sent to your restaurant app',
              ),
              _buildStatusInfoItem(
                ' You will receive notifications',
                'New orders will trigger notifications',
              ),
              _buildStatusInfoItem(
                ' Drivers can accept deliveries',
                'Your orders will appear in driver app',
              ),
            ] else ...[
              _buildStatusInfoItem(
                ' Menu items are hidden',
                'Customers cannot see your menu items',
              ),
              _buildStatusInfoItem(
                ' No new orders accepted',
                'Customers cannot place orders',
              ),
              _buildStatusInfoItem(
                ' Existing orders continue',
                'Orders already placed will be processed',
              ),
              _buildStatusInfoItem(
                ' Drivers cannot accept new deliveries',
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
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
          Text(
            description,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItemsStatusCard(Restaurant restaurant) {
    final availableItems = restaurant.menuItems.where((item) => item.isAvailable).length;
    final totalItems = restaurant.menuItems.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.restaurant_menu, color: Colors.orange.shade700, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Menu Items Status',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMenuInfoItem(
                    'Total Items',
                    '$totalItems',
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildMenuInfoItem(
                    'Available',
                    '$availableItems',
                    Colors.green,
                  ),
                ),
                Expanded(
                  child: _buildMenuInfoItem(
                    'Unavailable',
                    '${totalItems - availableItems}',
                    Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (restaurant.isOpen && availableItems == 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange.shade700, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Warning: No menu items are available. Customers cannot place orders.',
                        style: TextStyle(
                          color: Colors.orange.shade700,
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
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Future<void> _toggleRestaurantStatus(Restaurant restaurant, bool newStatus) async {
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
              newStatus 
                  ? 'Restaurant is now OPEN for orders' 
                  : 'Restaurant is now CLOSED for orders',
            ),
            backgroundColor: newStatus ? Colors.green : Colors.red,
          ),
        );
      } else {
        setState(() {
          _error = 'Failed to update restaurant status';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
}








