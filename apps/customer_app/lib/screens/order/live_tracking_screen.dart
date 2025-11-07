import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import '../../config/env_config.dart';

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
  StreamSubscription<Order?>? _orderSubscription;
  Timer? _routeUpdateTimer;
  DateTime? _lastCameraUpdate;
  static const _cameraUpdateThrottle = Duration(seconds: 3); // Update camera every 3 seconds

  @override
  void initState() {
    super.initState();
    // Initialize Directions Service with API key
    DirectionsService.setApiKey(EnvConfig.googleMapsApiKey);
    _loadOrderDetails();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _orderSubscription?.cancel();
    _routeUpdateTimer?.cancel();
    _mapController?.dispose();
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
        });
        
        // Try to get restaurant location
        try {
          final restaurantDoc = await FirebaseFirestore.instance
              .collection('restaurants')
              .doc(order.restaurantId)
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
        
        await _updateMarkersAndRoute();
        _isLoading = false;
        
        // Subscribe to order updates first (this will handle driver assignment)
        _subscribeToOrderUpdates(orderProvider);
        
        // Start tracking driver location if driver is already assigned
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

  void _subscribeToOrderUpdates(OrderProvider orderProvider) {
    // Listen to order changes from Firestore
    final orderStream = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        return Order.fromFirestore(snapshot);
      }
      return null;
    });
    
    _orderSubscription = orderStream.listen((order) {
      if (order != null && mounted) {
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
    
    _locationSubscription = LocationTrackingService.streamDriverLocation(driverId).listen(
      (locationData) {
        if (locationData != null && mounted) {
          final lat = (locationData['latitude'] as num?)?.toDouble();
          final lng = (locationData['longitude'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            setState(() {
              _driverLocation = LatLng(lat, lng);
            });
            _updateMarkersAndRoute();
            
            // Throttle camera updates to avoid jittery movement
            final now = DateTime.now();
            if (_lastCameraUpdate == null || 
                now.difference(_lastCameraUpdate!) > _cameraUpdateThrottle) {
              _lastCameraUpdate = now;
              _updateCameraPosition();
            }
          }
        } else {
          // Driver location not available yet
          print('Driver location not available in Firebase yet');
        }
      },
      onError: (error) {
        print('Error tracking driver location: $error');
        if (mounted) {
          setState(() {
            _driverLocation = null;
          });
        }
      },
    );
    
    // Update route periodically even if location hasn't changed much
    _routeUpdateTimer?.cancel();
    _routeUpdateTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_driverLocation != null && _customerLocation != null) {
        _updateRoute();
      }
    });
  }

  void _updateCameraPosition() {
    if (_mapController == null) return;
    
    // If driver location is available, show driver and customer
    if (_driverLocation != null && _customerLocation != null) {
      // Calculate bounds to show both driver and customer
      double minLat = _driverLocation!.latitude < _customerLocation!.latitude
          ? _driverLocation!.latitude
          : _customerLocation!.latitude;
      double maxLat = _driverLocation!.latitude > _customerLocation!.latitude
          ? _driverLocation!.latitude
          : _customerLocation!.latitude;
      double minLng = _driverLocation!.longitude < _customerLocation!.longitude
          ? _driverLocation!.longitude
          : _customerLocation!.longitude;
      double maxLng = _driverLocation!.longitude > _customerLocation!.longitude
          ? _driverLocation!.longitude
          : _customerLocation!.longitude;
      
      final bounds = LatLngBounds(
        southwest: LatLng(minLat - 0.01, minLng - 0.01),
        northeast: LatLng(maxLat + 0.01, maxLng + 0.01),
      );
      
      _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100));
    } else if (_customerLocation != null) {
      // Just show customer location
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(_customerLocation!, 15),
      );
    }
  }

  Future<void> _updateMarkersAndRoute() async {
    final markers = <Marker>{};
    
    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: const InfoWindow(
            title: 'Your Location',
            snippet: 'Delivery address',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        ),
      );
    }
    
    if (_restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: _restaurantLocation!,
          infoWindow: const InfoWindow(
            title: 'Restaurant',
            snippet: 'Pickup location',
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
          infoWindow: const InfoWindow(
            title: 'Driver',
            snippet: 'On the way',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }
    
    setState(() {
      _markers = markers;
    });
    
    // Update route if driver is available
    if (_driverLocation != null && _customerLocation != null) {
      await _updateRoute();
    }
  }

  Future<void> _updateRoute() async {
    if (_driverLocation == null || _customerLocation == null) return;
    
    try {
      final points = await DirectionsService.getRoute(
        startLat: _driverLocation!.latitude,
        startLng: _driverLocation!.longitude,
        endLat: _customerLocation!.latitude,
        endLng: _customerLocation!.longitude,
        mode: 'driving',
      );
      
      if (points.isNotEmpty && mounted) {
        setState(() {
          _polylines = {
            Polyline(
              polylineId: const PolylineId('route'),
              points: points,
              color: Colors.blue,
              width: 5,
              geodesic: true,
            ),
          };
        });
      } else {
        // Fallback: show straight line
        setState(() {
          _polylines = {
            Polyline(
              polylineId: const PolylineId('fallback_route'),
              points: [_driverLocation!, _customerLocation!],
              color: Colors.blue,
              width: 5,
              patterns: [PatternItem.dash(30), PatternItem.gap(10)],
            ),
          };
        });
      }
    } catch (e) {
      print('Error updating route: $e');
      // Fallback: show straight line
      if (mounted && _driverLocation != null && _customerLocation != null) {
        setState(() {
          _polylines = {
            Polyline(
              polylineId: const PolylineId('fallback_route'),
              points: [_driverLocation!, _customerLocation!],
              color: Colors.blue,
              width: 5,
              patterns: [PatternItem.dash(30), PatternItem.gap(10)],
            ),
          };
        });
      }
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    // Initial camera positioning
    Future.delayed(const Duration(milliseconds: 500), () {
      _updateCameraPosition();
    });
  }

  String _getStatusMessage() {
    if (_order == null) return 'Loading...';
    
    switch (_order!.status) {
      case OrderStatus.pending:
        return 'Order pending - waiting for confirmation';
      case OrderStatus.confirmed:
        return 'Order confirmed - restaurant is preparing';
      case OrderStatus.preparing:
        return 'Restaurant is preparing your order';
      case OrderStatus.ready:
        return 'Order is ready - driver is on the way';
      case OrderStatus.pickedup:
      case OrderStatus.pickedUp:
        return 'Driver has picked up your order - delivering now';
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
      case OrderStatus.pending:
        return Colors.orange;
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
        body: Center(child: CircularProgressIndicator()),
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
            onPressed: () {
              setState(() {
                _isLoading = true;
              });
              _loadOrderDetails();
            },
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
            myLocationButtonEnabled: true,
            mapType: MapType.normal,
            compassEnabled: true,
            zoomControlsEnabled: true,
            trafficEnabled: true,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            tiltGesturesEnabled: true,
            rotateGesturesEnabled: true,
            mapToolbarEnabled: false,
          ),
          // Status Card
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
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
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                      if (_order!.driverId != null && _driverLocation == null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_searching, size: 16, color: Colors.orange[700]),
                            const SizedBox(width: 4),
                            Text(
                              'Waiting for driver location...',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.orange[700],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ] else if (_driverLocation != null && _customerLocation != null) ...[
                        const SizedBox(height: 4),
                        FutureBuilder<Map<String, dynamic>?>(
                          future: DirectionsService.getRouteInfo(
                            startLat: _driverLocation!.latitude,
                            startLng: _driverLocation!.longitude,
                            endLat: _customerLocation!.latitude,
                            endLng: _customerLocation!.longitude,
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.hasData && snapshot.data != null) {
                              final info = snapshot.data!;
                              return Row(
                                children: [
                                  Icon(Icons.drive_eta, size: 16, color: Colors.grey[600]),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${info['duration']} away',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Icon(Icons.straighten, size: 16, color: Colors.grey[600]),
                                  const SizedBox(width: 4),
                                  Text(
                                    info['distance'] as String,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Order Details Card
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      _buildDetailRow('Items', '${_order!.items.length}'),
                      _buildDetailRow('Total', '${_order!.totalAmount.toStringAsFixed(0)} Ft'),
                      _buildDetailRow('Restaurant', _order!.restaurantName ?? 'Unknown'),
                      if (_order!.deliveryAddress.isNotEmpty)
                        _buildDetailRow('Delivery Address', _order!.deliveryAddress),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
