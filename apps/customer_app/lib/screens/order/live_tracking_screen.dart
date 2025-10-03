import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String orderId;
  
  const LiveTrackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  GoogleMapController? _mapController;
  LatLng? _customerLocation;
  LatLng? _restaurantLocation;
  LatLng? _driverLocation;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  bool _isLoading = true;
  String? _error;
  Order? _order;
  StreamSubscription<Map<String, dynamic>?>? _locationSubscription;

  @override
  void initState() {
    super.initState();
    _loadOrderDetails();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadOrderDetails() async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final order = await orderProvider.getOrderById(widget.orderId);
      
      if (order != null) {
        setState(() {
          _order = order;
          _customerLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
          _restaurantLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
          // For demo purposes, simulate driver location
          _driverLocation = LatLng(
            order.deliveryLocation.latitude + 0.01,
            order.deliveryLocation.longitude + 0.01,
          );
        });
        
        _updateMarkers();
        _isLoading = false;
        
        // Start tracking driver location if driver is assigned
        if (order.driverId != null) {
          _startDriverLocationTracking(order.driverId!);
        }
      } else {
        setState(() {
          _error = 'Order not found';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to load order details: $e';
        _isLoading = false;
      });
    }
  }

  void _startDriverLocationTracking(String driverId) {
    _locationSubscription = LocationTrackingService.streamDriverLocation(driverId).listen(
      (locationData) {
        if (locationData != null && mounted) {
          setState(() {
            _driverLocation = LatLng(
              locationData['latitude'] as double,
              locationData['longitude'] as double,
            );
          });
          _updateMarkers();
        }
      },
      onError: (error) {
        print('Error tracking driver location: $error');
      },
    );
  }

  void _updateMarkers() {
    final markers = <Marker>{};
    
    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: const InfoWindow(title: 'Your Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        ),
      );
    }
    
    if (_restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: _restaurantLocation!,
          infoWindow: const InfoWindow(title: 'Restaurant'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }
    
    if (_driverLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: _driverLocation!,
          infoWindow: const InfoWindow(title: 'Driver'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }
    
    setState(() {
      _markers = markers;
    });
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  String _getStatusMessage() {
    if (_order == null) return 'Loading...';
    
    switch (_order!.status) {
      case OrderStatus.confirmed:
        return 'Order confirmed - waiting for restaurant';
      case OrderStatus.preparing:
        return 'Restaurant is preparing your order';
      case OrderStatus.ready:
        return 'Order is ready - driver is on the way';
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return 'Driver has picked up your order';
      case OrderStatus.delivered:
        return 'Order delivered successfully!';
      case OrderStatus.cancelled:
        return 'Order was cancelled';
      default:
        return 'Order status: ${_order!.status.name}';
    }
  }

  Color _getStatusColor() {
    if (_order == null) return Colors.grey;
    
    switch (_order!.status) {
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.orange;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return Colors.teal;
      case OrderStatus.delivered:
        return Colors.green;
      case OrderStatus.cancelled:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Live Tracking')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    _isLoading = true;
                  });
                  _loadOrderDetails();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Tracking'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadOrderDetails,
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: CameraPosition(
              target: _customerLocation ?? const LatLng(47.4979, 19.0402),
              zoom: 15,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.local_shipping,
                          color: _getStatusColor(),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _getStatusMessage(),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _getStatusColor(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_order != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Order #${_order!.id.substring(0, 8)}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                      if (_order!.driverId != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Driver: ${_order!.driverId!.substring(0, 8)}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text(
                      'Order Details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_order != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Items:'),
                          Text('${_order!.items.length}'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total:'),
                          Text(
                            '${_order!.totalAmount.toStringAsFixed(0)} Ft',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Restaurant:'),
                          Text(_order!.restaurantName ?? 'Unknown'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
