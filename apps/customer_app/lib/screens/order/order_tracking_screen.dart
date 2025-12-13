import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart' hide Order;
import 'package:shared_models/models/order.dart' as order_model show Order;
import 'package:shared_models/models/order.dart' show OrderStatus;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';

class OrderTrackingScreen extends StatefulWidget {
  final String orderId;
  
  const OrderTrackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  order_model.Order? _order;
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  LatLng? _driverLocation;
  LatLng? _customerLocation;
  StreamSubscription<Map<String, dynamic>?>? _locationSubscription;
  StreamSubscription<DocumentSnapshot>? _orderSubscription;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _orderSubscription?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _loadOrder() async {
    final orderProvider = context.read<OrderProvider>();
    final authProvider = context.read<AuthProvider>();
    
    if (authProvider.user != null) {
      await orderProvider.loadCustomerOrders(authProvider.user!.id);
      
      // Find the specific order
      final orders = orderProvider.customerOrders;
      final order = orders.firstWhere(
        (o) => o.id == widget.orderId,
        orElse: () => throw Exception('Order not found'),
      );
      
      setState(() {
        _order = order;
        // Set customer location from order's delivery location
        _customerLocation = LatLng(
          order.deliveryLocation.latitude,
          order.deliveryLocation.longitude,
        );
      });
      
      // Subscribe to order updates to detect when driver is assigned
      _subscribeToOrderUpdates();
      
      // If driver is already assigned, start tracking
      if (order.driverId != null) {
        _startDriverLocationTracking(order.driverId!);
      }
      
      _updateMap();
      _updateCameraPosition();
    }
  }

  void _subscribeToOrderUpdates() {
    // Listen to order changes from Firestore
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && mounted) {
        final order = order_model.Order.fromFirestore(snapshot);
        setState(() {
          _order = order;
        });
        
        // If driver is assigned and we're not tracking yet, start tracking
        if (order.driverId != null && _locationSubscription == null) {
          _startDriverLocationTracking(order.driverId!);
        }
      }
    });
  }

  void _startDriverLocationTracking(String driverId) {
    // Cancel existing subscription if any
    _locationSubscription?.cancel();
    
    print('[OrderTracking] Starting driver location tracking for driver: $driverId');
    
    // First, try to get current location immediately
    LocationTrackingService.getDriverLocation(driverId).then((locationData) {
      if (locationData != null && mounted) {
        final lat = (locationData['latitude'] as num?)?.toDouble();
        final lng = (locationData['longitude'] as num?)?.toDouble();
        
        if (lat != null && lng != null) {
          print('[OrderTracking] Got initial driver location: $lat, $lng');
          setState(() {
            _driverLocation = LatLng(lat, lng);
          });
          _updateMap();
          _updateCameraPosition();
        }
      }
    }).catchError((error) {
      print('[OrderTracking] Error getting initial driver location: $error');
    });
    
    // Then listen for real-time updates
    _locationSubscription = LocationTrackingService.streamDriverLocation(driverId).listen(
      (locationData) {
        if (locationData != null && mounted) {
          final lat = (locationData['latitude'] as num?)?.toDouble();
          final lng = (locationData['longitude'] as num?)?.toDouble();
          
          if (lat != null && lng != null) {
            print('[OrderTracking] Driver location updated: $lat, $lng');
            setState(() {
              _driverLocation = LatLng(lat, lng);
            });
            _updateMap();
            _updateCameraPosition();
          }
        } else {
          print('[OrderTracking] Driver location not available yet');
        }
      },
      onError: (error) {
        print('[OrderTracking] Error tracking driver location: $error');
        if (mounted) {
          setState(() {
            _driverLocation = null;
          });
          _updateMap();
        }
      },
    );
  }

  void _updateCameraPosition() {
    if (_mapController == null) return;
    
    // Collect all locations to show
    final locations = <LatLng>[];
    if (_customerLocation != null) locations.add(_customerLocation!);
    if (_driverLocation != null) locations.add(_driverLocation!);
    
    if (locations.isEmpty) {
      // If no locations yet, center on default location (Pécs)
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(const LatLng(46.0725, 18.2308), 13),
      );
      return;
    }
    
    if (locations.length > 1) {
      // Calculate bounds to show all locations
      double minLat = locations.map((l) => l.latitude).reduce((a, b) => a < b ? a : b);
      double maxLat = locations.map((l) => l.latitude).reduce((a, b) => a > b ? a : b);
      double minLng = locations.map((l) => l.longitude).reduce((a, b) => a < b ? a : b);
      double maxLng = locations.map((l) => l.longitude).reduce((a, b) => a > b ? a : b);
      
      // Add padding (20% on each side)
      final latPadding = (maxLat - minLat) * 0.2;
      final lngPadding = (maxLng - minLng) * 0.2;
      
      // Ensure minimum padding for very close locations
      final minPadding = 0.01; // ~1km
      final finalLatPadding = latPadding < minPadding ? minPadding : latPadding;
      final finalLngPadding = lngPadding < minPadding ? minPadding : lngPadding;
      
      final bounds = LatLngBounds(
        southwest: LatLng(minLat - finalLatPadding, minLng - finalLngPadding),
        northeast: LatLng(maxLat + finalLatPadding, maxLng + finalLngPadding),
      );
      
      _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100));
    } else {
      // Just show the single location with appropriate zoom
      final zoom = _driverLocation != null ? 16.0 : 15.0;
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(locations.first, zoom),
      );
    }
  }

  void _updateMap() {
    if (_order == null) return;
    
    setState(() {
      _markers.clear();
      
      // Add customer location marker
      if (_customerLocation != null) {
        _markers.add(
          Marker(
            markerId: const MarkerId('customer'),
            position: _customerLocation!,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: const InfoWindow(
              title: 'Your Location',
              snippet: 'Delivery address',
            ),
          ),
        );
      }
      
      // Add driver location marker
      if (_driverLocation != null) {
        _markers.add(
          Marker(
            markerId: const MarkerId('driver'),
            position: _driverLocation!,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
            infoWindow: const InfoWindow(
              title: 'Driver Location',
              snippet: 'Your delivery driver',
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Tracking'),
        centerTitle: true,
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: _order == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Order Status Card
                Card(
                  margin: const EdgeInsets.all(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _getStatusIcon(_order!.status),
                              color: _getStatusColor(_order!.status),
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Order #${_order!.id.substring(0, 8)}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _getStatusText(_order!.status),
                          style: TextStyle(
                            fontSize: 16,
                            color: _getStatusColor(_order!.status),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Estimated delivery: ${_formatTime(_order!.estimatedDeliveryTime)}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Map
                Expanded(
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: _customerLocation ?? 
                              _driverLocation ?? 
                              const LatLng(46.0725, 18.2308), // Default: Pécs, Hungary
                      zoom: _customerLocation != null || _driverLocation != null ? 15.0 : 13.0,
                    ),
                    markers: _markers,
                    onMapCreated: (GoogleMapController controller) {
                      _mapController = controller;
                      // Update camera position after map is created
                      Future.delayed(const Duration(milliseconds: 300), () {
                        if (mounted) {
                          _updateCameraPosition();
                        }
                      });
                    },
                    myLocationEnabled: true,
                    myLocationButtonEnabled: true,
                    zoomControlsEnabled: true,
                    mapType: MapType.normal,
                  ),
                ),
                
                // Driver Info Card
                if (_order!.driverId != null)
                  Card(
                    margin: const EdgeInsets.all(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Driver Information',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.person, size: 20),
                              const SizedBox(width: 8),
                              Text('Driver ID: ${_order!.driverId!.substring(0, 8)}'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (_driverLocation == null)
                            Row(
                              children: [
                                Icon(Icons.location_searching, size: 20, color: Colors.orange[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Waiting for driver location...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.orange[700],
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Icon(Icons.location_on, size: 20, color: Colors.green[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Driver location: Active',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.green[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.phone, size: 20),
                              const SizedBox(width: 8),
                              const Text('Call Driver'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                
                // Action Buttons
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            // Refresh order status
                            _loadOrder();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Refresh'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      if (_order!.driverId != null && _order!.status != OrderStatus.delivered) ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pushNamed(
                                '/live-tracking',
                                arguments: _order!.id,
                              );
                            },
                            icon: const Icon(Icons.navigation),
                            label: const Text('Track Live'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Contacting support...'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.support_agent),
                          label: const Text('Support'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  IconData _getStatusIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.pending;
      case OrderStatus.confirmed:
        return Icons.check_circle_outline;
      case OrderStatus.preparing:
        return Icons.restaurant;
      case OrderStatus.ready:
        return Icons.check_circle;
      case OrderStatus.pickedUp:
      case OrderStatus.pickedup:
        return Icons.local_shipping;
      case OrderStatus.delivered:
        return Icons.done_all;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.purple;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.pickedUp:
      case OrderStatus.pickedup:
        return Colors.teal;
      case OrderStatus.delivered:
        return Colors.green;
      case OrderStatus.cancelled:
        return Colors.red;
    }
  }

  String _getStatusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Order placed, waiting for confirmation';
      case OrderStatus.confirmed:
        return 'Order confirmed by restaurant';
      case OrderStatus.preparing:
        return 'Restaurant is preparing your order';
      case OrderStatus.ready:
        return 'Order is ready for pickup';
      case OrderStatus.pickedUp:
      case OrderStatus.pickedup:
        return 'Driver is on the way to you';
      case OrderStatus.delivered:
        return 'Order delivered successfully';
      case OrderStatus.cancelled:
        return 'Order was cancelled';
    }
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = dateTime.difference(now);
    
    if (difference.inMinutes < 0) {
      return 'Delivered';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minutes';
    } else {
      return '${difference.inHours} hours ${difference.inMinutes % 60} minutes';
    }
  }
}