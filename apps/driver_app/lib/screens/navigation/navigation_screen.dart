import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class NavigationScreen extends StatefulWidget {
  final String orderId;
  
  const NavigationScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  GoogleMapController? _mapController;
  LatLng? _currentLocation;
  LatLng? _restaurantLocation;
  LatLng? _customerLocation;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  Future<void> _initializeLocation() async {
    try {
      // Get current location
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _isLoading = false;
      });

      // Load order details
      await _loadOrderDetails();
      
    } catch (e) {
      setState(() {
        _error = 'Failed to get location: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadOrderDetails() async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final order = await orderProvider.getOrderById(widget.orderId);
      
      if (order != null) {
        setState(() {
          _restaurantLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
          _customerLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
        });
        
        _updateMarkers();
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to load order details: $e';
      });
    }
  }

  void _updateMarkers() {
    final markers = <Marker>{};
    
    if (_currentLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation!,
          infoWindow: const InfoWindow(title: 'Your Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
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
    
    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: const InfoWindow(title: 'Customer'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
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

  Future<void> _navigateToRestaurant() async {
    if (_currentLocation != null && _restaurantLocation != null) {
      try {
        await NavigationService.openGoogleMapsNavigation(
          startLat: _currentLocation!.latitude,
          startLng: _currentLocation!.longitude,
          endLat: _restaurantLocation!.latitude,
          endLng: _restaurantLocation!.longitude,
          startAddress: 'Your Location',
          endAddress: 'Restaurant',
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening navigation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _navigateToCustomer() async {
    if (_currentLocation != null && _customerLocation != null) {
      try {
        await NavigationService.openGoogleMapsNavigation(
          startLat: _currentLocation!.latitude,
          startLng: _currentLocation!.longitude,
          endLat: _customerLocation!.latitude,
          endLng: _customerLocation!.longitude,
          startAddress: 'Your Location',
          endAddress: 'Customer',
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening navigation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
        appBar: AppBar(title: const Text('Navigation')),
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
                  _initializeLocation();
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
        title: const Text('Navigation'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: () {
              if (_mapController != null && _currentLocation != null) {
                _mapController!.animateCamera(
                  CameraUpdate.newLatLng(_currentLocation!),
                );
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: CameraPosition(
              target: _currentLocation ?? const LatLng(47.4979, 19.0402),
              zoom: 15,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
          ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text(
                          'Navigation Options',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _navigateToRestaurant,
                                icon: const Icon(Icons.restaurant),
                                label: const Text('To Restaurant'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _navigateToCustomer,
                                icon: const Icon(Icons.person),
                                label: const Text('To Customer'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
