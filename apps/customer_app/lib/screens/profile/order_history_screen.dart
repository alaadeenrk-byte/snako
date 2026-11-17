import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<OrderProvider>().loadCustomerOrders(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Order History')),
        centerTitle: true,
        actions: [
          Consumer<OrderProvider>(
            builder: (context, orderProvider, child) {
              // Filter out deleted orders
              final orders =
                  orderProvider.customerOrders.where((order) {
                    return !(order.specialInstructions?.contains(
                          '[DELETED BY CUSTOMER]',
                        ) ??
                        false);
                  }).toList();

              // Only show delete all button if there are orders to delete
              if (orders.isEmpty) {
                return const SizedBox.shrink();
              }

              return IconButton(
                icon: const Icon(Icons.delete_sweep),
                tooltip: AppStrings.translate(context, 'Delete All Orders'),
                onPressed: () {
                  _showDeleteAllConfirmation(context, orders.length);
                },
              );
            },
          ),
        ],
      ),
      body: Consumer<OrderProvider>(
        builder: (context, orderProvider, child) {
          if (orderProvider.isLoading) {
            return LoadingWidget(
              message: AppStrings.translate(
                context,
                'Loading order history...',
              ),
            );
          }

          if (orderProvider.error != null) {
            return CustomErrorWidget(
              message: orderProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
                if (authProvider.user != null) {
                  orderProvider.loadCustomerOrders(authProvider.user!.id);
                }
              },
            );
          }

          // Filter out deleted orders (orders with [DELETED BY CUSTOMER] in special instructions)
          final orders =
              orderProvider.customerOrders.where((order) {
                return !(order.specialInstructions?.contains(
                      '[DELETED BY CUSTOMER]',
                    ) ??
                    false);
              }).toList();

          if (orders.isEmpty) {
            return EmptyStateWidget(
              title: AppStrings.translate(context, 'No orders yet'),
              message: AppStrings.translate(
                context,
                'Your order history will appear here',
              ),
              icon: Icons.receipt_long,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              return _buildOrderCard(order);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.format(
                    context,
                    'Order #{id}',
                    values: {'id': order.id.substring(0, 8)},
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(order.status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AppStrings.translate(
                      context,
                      Formatters.formatOrderStatus(order.status.name),
                    ),
                    style: TextStyle(
                      color: _getStatusColor(order.status),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Order Details
            // Brief item summary (fetch name if missing)
            Text(
              AppStrings.format(
                context,
                '{count} items',
                values: {'count': '${order.items.length}'},
              ),
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 4),
            ...order.items
                .take(3)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: _ItemName(
                            quantity: item.quantity,
                            fallbackName: item.name,
                            menuItemId: item.menuItemId,
                          ),
                        ),
                        Text(
                          Formatters.formatPrice(item.totalPrice),
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ],
                    ),
                  ),
                ),
            if (order.items.length > 3)
              Text(
                AppStrings.format(
                  context,
                  '+ {count} more',
                  values: {'count': '${order.items.length - 3}'},
                ),
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            const SizedBox(height: 4),
            Text(
              AppStrings.format(
                context,
                'Total: {amount}',
                values: {'amount': Formatters.formatPrice(order.totalAmount)},
              ),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),

            // Order Date
            Text(
              AppStrings.format(
                context,
                'Ordered on {date}',
                values: {'date': Formatters.formatDateTime(order.createdAt)},
              ),
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
            const SizedBox(height: 12),

            // Live Tracking Map (for active orders with driver)
            if (order.driverId != null &&
                order.status != OrderStatus.delivered &&
                order.status != OrderStatus.cancelled)
              _LiveTrackingMapPreview(order: order),

            const SizedBox(height: 12),

            // Action Buttons
            Row(
              children: [
                // View Details button
                IconButton(
                  onPressed: () {
                    _showOrderDetails(order);
                  },
                  icon: const Icon(Icons.visibility, size: 22),
                  tooltip: AppStrings.translate(context, 'View Details'),
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                ),
                const SizedBox(width: 8),
                // Track Live button (if driver assigned and order not delivered)
                if (order.driverId != null &&
                    order.status != OrderStatus.delivered) ...[
                  Flexible(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(
                          context,
                        ).pushNamed('/live-tracking', arguments: order.id);
                      },
                      icon: const Icon(Icons.navigation, size: 18),
                      label: Text(
                        AppStrings.translate(context, 'Track'),
                        style: const TextStyle(fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SnakoColors.mintTea,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // Reorder button (if delivered)
                if (order.status == OrderStatus.delivered) ...[
                  Flexible(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _reorderItems(order);
                      },
                      icon: const Icon(Icons.replay, size: 18),
                      label: Text(
                        AppStrings.translate(context, 'Reorder'),
                        style: const TextStyle(fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // Delete button (if delivered or cancelled)
                if (order.status == OrderStatus.delivered ||
                    order.status == OrderStatus.cancelled)
                  IconButton(
                    onPressed: () {
                      _showDeleteConfirmation(order);
                    },
                    icon: const Icon(
                      Icons.delete_outline,
                      color: SnakoColors.harissa,
                      size: 22,
                    ),
                    tooltip: AppStrings.translate(context, 'Delete Order'),
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderDetails(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              AppStrings.format(
                context,
                'Order #{id}',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.format(
                      context,
                      'Status: {status}',
                      values: {
                        'status': AppStrings.translate(
                          context,
                          Formatters.formatOrderStatus(order.status.name),
                        ),
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(AppStrings.translate(context, 'Items:')),
                  const SizedBox(height: 4),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: _ItemName(
                              quantity: item.quantity,
                              fallbackName: item.name,
                              menuItemId: item.menuItemId,
                            ),
                          ),
                          Text(Formatters.formatPrice(item.totalPrice)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.format(
                      context,
                      'Subtotal: {amount}',
                      values: {
                        'amount': Formatters.formatPrice(order.subtotal),
                      },
                    ),
                  ),
                  Text(
                    AppStrings.format(
                      context,
                      'Delivery Fee: {amount}',
                      values: {
                        'amount': Formatters.formatPrice(order.deliveryFee),
                      },
                    ),
                  ),
                  Text(
                    AppStrings.format(
                      context,
                      'Tax: {amount}',
                      values: {'amount': Formatters.formatPrice(order.tax)},
                    ),
                  ),
                  Text(
                    AppStrings.format(
                      context,
                      'Total: {amount}',
                      values: {
                        'amount': Formatters.formatPrice(order.totalAmount),
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.format(
                      context,
                      'Ordered: {date}',
                      values: {
                        'date': Formatters.formatDateTime(order.createdAt),
                      },
                    ),
                  ),
                  if (order.specialInstructions?.isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.format(
                        context,
                        'Special Instructions: {instructions}',
                        values: {'instructions': order.specialInstructions!},
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Close')),
              ),
            ],
          ),
    );
  }

  void _reorderItems(Order order) {
    final orderProvider = context.read<OrderProvider>();

    // Clear current cart
    orderProvider.clearCart();

    // Add items from the order back to cart
    for (final item in order.items) {
      orderProvider.addToCart(item);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.translate(context, 'Items added to cart!')),
        backgroundColor: SnakoColors.mintTea,
      ),
    );

    Navigator.of(context).pop();
    Navigator.of(context).pushNamed('/cart');
  }

  void _showDeleteConfirmation(Order order) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Delete Order')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.translate(
                    context,
                    'Are you sure you want to delete this order?',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Order #${order.id.substring(0, 8)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: SnakoColors.harissa.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: SnakoColors.harissa,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            AppStrings.translate(context, 'Important:'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        AppStrings.translate(
                          context,
                          '• This order will be removed from your order history\n'
                          '• Analytics and business data will be preserved\n'
                          '• This action cannot be undone',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _deleteOrder(order);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                  foregroundColor: Colors.white,
                ),
                child: Text(AppStrings.translate(context, 'Delete')),
              ),
            ],
          ),
    );
  }

  void _deleteOrder(Order order) async {
    final orderProvider = context.read<OrderProvider>();

    try {
      await orderProvider.deleteOrder(order.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Order #{id} deleted successfully',
                values: {'id': order.id.substring(0, 8)},
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to delete order: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  void _showDeleteAllConfirmation(BuildContext context, int orderCount) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Delete All Orders')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.format(
                    context,
                    'Are you sure you want to delete all {count} order(s)?',
                    values: {'count': '$orderCount'},
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SnakoColors.harissa.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: SnakoColors.harissa.withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: SnakoColors.harissa,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            AppStrings.translate(context, 'Warning:'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        AppStrings.translate(
                          context,
                          '• All orders will be removed from your order history\n'
                          '• Analytics and business data will be preserved\n'
                          '• This action cannot be undone',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _deleteAllOrders(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: SnakoColors.harissa,
                  foregroundColor: Colors.white,
                ),
                child: Text(AppStrings.translate(context, 'Delete All')),
              ),
            ],
          ),
    );
  }

  void _deleteAllOrders(BuildContext context) async {
    final orderProvider = context.read<OrderProvider>();
    final authProvider = context.read<AuthProvider>();

    if (authProvider.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(context, 'User not authenticated'),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      return;
    }

    try {
      await orderProvider.deleteAllOrders(authProvider.user!.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(context, 'All orders deleted successfully'),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to delete all orders: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return SnakoColors.harissa;
      case OrderStatus.confirmed:
        return SnakoColors.harissa;
      case OrderStatus.preparing:
        return SnakoColors.harissa;
      case OrderStatus.ready:
        return SnakoColors.mintTea;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return SnakoColors.mintTea;
      case OrderStatus.delivered:
        return SnakoColors.mintTea;
      case OrderStatus.cancelled:
        return SnakoColors.harissa;
    }
  }
}

class _ItemName extends StatefulWidget {
  final int quantity;
  final String fallbackName;
  final String menuItemId;

  const _ItemName({
    required this.quantity,
    required this.fallbackName,
    required this.menuItemId,
  });

  @override
  State<_ItemName> createState() => _ItemNameState();
}

class _ItemNameState extends State<_ItemName> {
  String? _name;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ensureName();
  }

  Future<void> _ensureName() async {
    if (widget.fallbackName.trim().isNotEmpty) {
      setState(() => _name = widget.fallbackName);
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final snap =
          await FirebaseFirestore.instance
              .collection('menuItems')
              .doc(widget.menuItemId)
              .get();
      if (snap.exists) {
        final data = snap.data() as Map<String, dynamic>;
        setState(
          () =>
              _name =
                  (data['name'] as String?)?.trim().isNotEmpty == true
                      ? data['name'] as String
                      : widget.fallbackName,
        );
      } else {
        setState(() => _name = widget.fallbackName);
      }
    } catch (_) {
      setState(() => _name = widget.fallbackName);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final display = _name ?? widget.fallbackName;
    return Text(
      '$display x${widget.quantity}',
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Colors.grey[700]),
    );
  }
}

/// Live tracking map preview widget for order history
class _LiveTrackingMapPreview extends StatefulWidget {
  final Order order;

  const _LiveTrackingMapPreview({required this.order});

  @override
  State<_LiveTrackingMapPreview> createState() =>
      _LiveTrackingMapPreviewState();
}

class _LiveTrackingMapPreviewState extends State<_LiveTrackingMapPreview> {
  GoogleMapController? _mapController;
  LatLng? _customerLocation;
  LatLng? _restaurantLocation;
  LatLng? _driverLocation;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  StreamSubscription<Map<String, dynamic>?>? _locationSubscription;
  StreamSubscription<DocumentSnapshot>? _orderSubscription;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _orderSubscription?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    try {
      // Set customer location from order
      setState(() {
        _customerLocation = LatLng(
          widget.order.deliveryLocation.latitude,
          widget.order.deliveryLocation.longitude,
        );
      });

      // Get restaurant location
      try {
        final restaurantDoc =
            await FirebaseFirestore.instance
                .collection('restaurants')
                .doc(widget.order.restaurantId)
                .get();

        if (restaurantDoc.exists) {
          final restaurantData = restaurantDoc.data();
          final location = restaurantData?['location'] as GeoPoint?;
          if (location != null) {
            setState(() {
              _restaurantLocation = LatLng(
                location.latitude,
                location.longitude,
              );
            });
          }
        }
      } catch (e) {
        print('Error fetching restaurant location: $e');
      }

      // Start tracking driver location if driver is assigned
      if (widget.order.driverId != null) {
        _startDriverLocationTracking(widget.order.driverId!);
      }

      // Listen for order updates (in case driver gets assigned)
      _orderSubscription = FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.order.id)
          .snapshots()
          .listen((snapshot) {
            if (snapshot.exists) {
              final updatedOrder = Order.fromFirestore(snapshot);
              if (updatedOrder.driverId != null &&
                  _locationSubscription == null) {
                _startDriverLocationTracking(updatedOrder.driverId!);
              }
            }
          });

      await _updateMarkers();
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error initializing map: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _startDriverLocationTracking(String driverId) {
    _locationSubscription?.cancel();

    _locationSubscription = LocationTrackingService.streamDriverLocation(
      driverId,
    ).listen(
      (locationData) {
        if (locationData != null && mounted) {
          final lat = (locationData['latitude'] as num?)?.toDouble();
          final lng = (locationData['longitude'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            setState(() {
              _driverLocation = LatLng(lat, lng);
            });
            _updateMarkers();
            _updateRoute();
          }
        }
      },
      onError: (error) {
        print('Error tracking driver location: $error');
      },
    );
  }

  Future<void> _updateMarkers() async {
    final markers = <Marker>{};

    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Your Location'),
            snippet: AppStrings.translate(context, 'Delivery address'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      );
    }

    if (_restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: _restaurantLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Restaurant'),
            snippet:
                widget.order.restaurantName ??
                AppStrings.translate(context, 'Pickup location'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }

    if (_driverLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: _driverLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Driver'),
            snippet: AppStrings.translate(context, 'On the way'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }

    setState(() {
      _markers = markers;
    });
  }

  Future<void> _updateRoute() async {
    if (_driverLocation == null) return;

    final polylines = <Polyline>{};
    final orderStatus = widget.order.status;

    // Show route to restaurant if order is ready/preparing
    if ((orderStatus == OrderStatus.ready ||
            orderStatus == OrderStatus.preparing) &&
        _restaurantLocation != null) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('route_to_restaurant'),
          points: [_driverLocation!, _restaurantLocation!],
          color: SnakoColors.harissa,
          width: 4,
          patterns: [PatternItem.dash(20), PatternItem.gap(10)],
        ),
      );
    }

    // Show route to customer if order is picked up
    if ((orderStatus == OrderStatus.pickedUp ||
            orderStatus == OrderStatus.pickedup) &&
        _customerLocation != null) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('route_to_customer'),
          points: [_driverLocation!, _customerLocation!],
          color: SnakoColors.mintTea,
          width: 4,
          patterns: [PatternItem.dash(20), PatternItem.gap(10)],
        ),
      );
    }

    // Show reference route from restaurant to customer
    if (_restaurantLocation != null && _customerLocation != null) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('route_restaurant_to_customer'),
          points: [_restaurantLocation!, _customerLocation!],
          color: Colors.grey.withOpacity(0.3),
          width: 2,
          patterns: [PatternItem.dash(15), PatternItem.gap(10)],
        ),
      );
    }

    setState(() {
      _polylines = polylines;
    });
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    Future.delayed(const Duration(milliseconds: 300), () {
      _fitBounds();
    });
  }

  void _fitBounds() {
    if (_mapController == null) return;

    final locations = <LatLng>[];
    if (_customerLocation != null) locations.add(_customerLocation!);
    if (_restaurantLocation != null) locations.add(_restaurantLocation!);
    if (_driverLocation != null) locations.add(_driverLocation!);

    if (locations.isEmpty) {
      if (_customerLocation != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(_customerLocation!, 15),
        );
      }
      return;
    }

    if (locations.length > 1) {
      double minLat = locations
          .map((l) => l.latitude)
          .reduce((a, b) => a < b ? a : b);
      double maxLat = locations
          .map((l) => l.latitude)
          .reduce((a, b) => a > b ? a : b);
      double minLng = locations
          .map((l) => l.longitude)
          .reduce((a, b) => a < b ? a : b);
      double maxLng = locations
          .map((l) => l.longitude)
          .reduce((a, b) => a > b ? a : b);

      final latPadding = (maxLat - minLat) * 0.2;
      final lngPadding = (maxLng - minLng) * 0.2;

      final bounds = LatLngBounds(
        southwest: LatLng(minLat - latPadding, minLng - lngPadding),
        northeast: LatLng(maxLat + latPadding, maxLng + lngPadding),
      );

      _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
    } else {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(locations.first, 15),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Container(
      height: 200,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: _customerLocation ?? const LatLng(47.4979, 19.0402),
                zoom: 13,
              ),
              markers: _markers,
              polylines: _polylines,
              mapType: MapType.normal,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              scrollGesturesEnabled: true,
              zoomGesturesEnabled: true,
            ),
            // Tap to open full screen
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.of(
                      context,
                    ).pushNamed('/live-tracking', arguments: widget.order.id);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.3),
                        ],
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.fullscreen,
                              color: Colors.white,
                              size: 16,
                            ),
                            SizedBox(width: 4),
                            Text(
                              AppStrings.translate(
                                context,
                                'Tap to view full map',
                              ),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
