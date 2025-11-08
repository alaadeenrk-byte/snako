import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../../config/env_config.dart';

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
  Order? _currentOrder;
  StreamSubscription<Position>? _locationSubscription;
  Polyline? _activeRoute;
  String? _activeDestination; // 'restaurant' or 'customer'
  Timer? _routeUpdateTimer;
  bool _isUserControllingCamera = false; // Track if user is manually controlling the map

  @override
  void initState() {
    super.initState();
    // Initialize Directions Service with API key
    DirectionsService.setApiKey(EnvConfig.googleMapsApiKey);
    _initializeLocation();
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _routeUpdateTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshOrderStatus();
  }

  Future<void> _refreshOrderStatus() async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final order = await orderProvider.getOrderById(widget.orderId);
      if (order != null && mounted) {
        setState(() {
          _currentOrder = order;
        });
        _updateActiveRoute(); // Update route based on order status
        print('[Navigation] Order status refreshed: ${order.status}');
      }
    } catch (e) {
      print('[Navigation] Error refreshing order status: $e');
    }
  }

  Future<void> _initializeLocation() async {
    try {
      print('[Navigation] Initializing location...');
      
      // Check location permissions first
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _error = 'Location services are disabled. Please enable location services.';
          _isLoading = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _error = 'Location permissions are denied. Please grant location permissions.';
            _isLoading = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _error = 'Location permissions are permanently denied. Please enable in app settings.';
          _isLoading = false;
        });
        return;
      }

      // Try to get current position with timeout
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Location request timed out');
        },
      );
      
      print('[Navigation] Got current position: ${position.latitude}, ${position.longitude}');
      
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _isLoading = false;
      });

      await _loadOrderDetails();
      _startLocationTracking();
      
    } catch (e) {
      print('[Navigation] Error getting location: $e');
      // Use default location (Pécs) as fallback
      setState(() {
        _currentLocation = const LatLng(46.0725, 18.2308); // Default: Pécs, Hungary
        _isLoading = false;
        print('[Navigation] Using default location as fallback');
      });
      
      await _loadOrderDetails();
      // Don't start tracking if we couldn't get real location
    }
  }

  void _startLocationTracking() {
    // Get driver ID from auth provider
    final authProvider = context.read<AuthProvider>();
    final driverId = authProvider.user?.id;
    
    if (driverId == null) {
      print('[Navigation] No driver ID available for location tracking');
      return;
    }
    
    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5, // Update every 5 meters for more frequent updates during navigation
      ),
    ).listen(
      (Position position) {
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(position.latitude, position.longitude);
          });
          
          // CRITICAL: Update driver location in Firebase for customer tracking
          // Update immediately without waiting for error handling
          LocationTrackingService.updateDriverLocation(driverId, position).catchError((error) {
            print('[Navigation] Error updating driver location in Firebase: $error');
          });
          
          // Also update immediately on every position change when navigating
          // This ensures customer sees real-time updates
          
          _updateMarkers();
          _updateActiveRoute(); // Recalculate route with new position
          
          // Smoothly follow driver location on map (only if user hasn't manually moved camera)
          if (_mapController != null && _currentLocation != null && !_isUserControllingCamera) {
            // Only auto-follow if map is not being manually controlled
            // This allows users to pan/zoom freely
            _mapController!.animateCamera(
              CameraUpdate.newLatLngZoom(_currentLocation!, 16),
            );
          }
        }
      },
      onError: (error) {
        print('[Navigation] Location stream error: $error');
      },
    );
  }

  Future<void> _loadOrderDetails() async {
    try {
      print('[Navigation] Loading order details for: ${widget.orderId}');
      final orderProvider = context.read<OrderProvider>();
      final order = await orderProvider.getOrderById(widget.orderId);
      
      if (order != null) {
        print('[Navigation] Order loaded: ${order.id}, status: ${order.status}');
        setState(() {
          _currentOrder = order;
        });
        
        // Fetch restaurant location from Firestore
        try {
          final restaurantDoc = await FirebaseFirestore.instance
              .collection('restaurants')
              .doc(order.restaurantId)
              .get();
          
          if (restaurantDoc.exists) {
            final restaurantData = restaurantDoc.data();
            final restaurantLocation = restaurantData?['location'] as GeoPoint?;
            if (restaurantLocation != null) {
              setState(() {
                _restaurantLocation = LatLng(
                  restaurantLocation.latitude,
                  restaurantLocation.longitude,
                );
              });
              print('[Navigation] Restaurant location: ${_restaurantLocation!.latitude}, ${_restaurantLocation!.longitude}');
            }
          }
        } catch (e) {
          print('[Navigation] Error fetching restaurant: $e');
        }
        
        // Customer location is the delivery location
        setState(() {
          _customerLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
        });
        print('[Navigation] Customer location: ${_customerLocation!.latitude}, ${_customerLocation!.longitude}');
        
        await _updateMarkers();
        _updateActiveRoute();
        
        // Move camera to show route
        if (_mapController != null && _currentLocation != null) {
          await Future.delayed(const Duration(milliseconds: 500));
          _fitBoundsToRoute();
        }
      } else {
        print('[Navigation] Order is null');
        setState(() {
          _error = 'Order not found';
        });
      }
    } catch (e) {
      print('[Navigation] Error loading order: $e');
      setState(() {
        _error = 'Failed to load order details: $e';
      });
    }
  }

  void _updateActiveRoute() {
    if (_currentLocation == null) return;
    
    // Determine destination based on order status
    LatLng? destination;
    String? destinationType;
    
    if (_currentOrder != null) {
      final status = _currentOrder!.status;
      // If order is picked up, navigate to customer; otherwise, navigate to restaurant
      if (status == OrderStatus.pickedup || status == OrderStatus.pickedUp) {
        destination = _customerLocation;
        destinationType = 'customer';
      } else {
        destination = _restaurantLocation;
        destinationType = 'restaurant';
      }
    } else {
      // Default to restaurant if order not loaded
      destination = _restaurantLocation;
      destinationType = 'restaurant';
    }
    
    if (destination == null) return;
    
    // Only update if destination changed
    if (_activeDestination != destinationType) {
      _activeDestination = destinationType;
      _fetchRoute(_currentLocation!, destination);
    } else if (_activeRoute == null) {
      // Fetch route if we don't have one yet
      _fetchRoute(_currentLocation!, destination);
    }
  }

  Future<void> _fetchRoute(LatLng start, LatLng end) async {
    try {
      print('[Navigation] Fetching route from ${start.latitude},${start.longitude} to ${end.latitude},${end.longitude}');
      
      final points = await DirectionsService.getRoute(
        startLat: start.latitude,
        startLng: start.longitude,
        endLat: end.latitude,
        endLng: end.longitude,
        mode: 'driving',
      );
      
      print('[Navigation] Route fetched: ${points.length} points');
      
      if (points.isNotEmpty && mounted) {
        setState(() {
          _polylines = {
            Polyline(
              polylineId: const PolylineId('active_route'),
              points: points,
              color: Colors.blue,
              width: 5,
              geodesic: true,
            ),
          };
          _activeRoute = _polylines.first;
        });
        
        print('[Navigation] Route polyline added to map');
        
        // Fit bounds to show entire route
        if (_mapController != null) {
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted && _mapController != null) {
              _fitBoundsToRoute();
            }
          });
        }
        
        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Route calculated (${points.length} points)'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        print('[Navigation] No route points returned, using fallback straight line');
        // Fallback: ALWAYS show straight line route
        if (mounted) {
          setState(() {
            _polylines = {
              Polyline(
                polylineId: const PolylineId('fallback_route'),
                points: [start, end],
                color: Colors.blue,
                width: 6,
                geodesic: true,
                // Use solid line for visibility
              ),
            };
          });
          
          // Don't show error - just silently use fallback
          print('[Navigation] Fallback route line displayed from ${start.latitude},${start.longitude} to ${end.latitude},${end.longitude}');
        }
      }
    } catch (e) {
      print('[Navigation] Error fetching route: $e');
      // ALWAYS show fallback straight line - don't fail silently
      if (mounted) {
        setState(() {
          _polylines = {
            Polyline(
              polylineId: const PolylineId('fallback_route'),
              points: [start, end],
              color: Colors.blue,
              width: 6,
              geodesic: true,
            ),
          };
        });
        
        print('[Navigation] Fallback route displayed due to error: $e');
      }
    }
  }

  void _fitBoundsToRoute() {
    if (_mapController == null || _currentLocation == null) return;
    
    final locations = <LatLng>[];
    locations.add(_currentLocation!);
    
    if (_activeDestination == 'restaurant' && _restaurantLocation != null) {
      locations.add(_restaurantLocation!);
    } else if (_activeDestination == 'customer' && _customerLocation != null) {
      locations.add(_customerLocation!);
    }
    
    if (locations.length < 2) return;
    
    double minLat = locations.first.latitude;
    double maxLat = locations.first.latitude;
    double minLng = locations.first.longitude;
    double maxLng = locations.first.longitude;
    
    for (var loc in locations) {
      if (loc.latitude < minLat) minLat = loc.latitude;
      if (loc.latitude > maxLat) maxLat = loc.latitude;
      if (loc.longitude < minLng) minLng = loc.longitude;
      if (loc.longitude > maxLng) maxLng = loc.longitude;
    }
    
    final bounds = LatLngBounds(
      southwest: LatLng(minLat - 0.005, minLng - 0.005),
      northeast: LatLng(maxLat + 0.005, maxLng + 0.005),
    );
    
    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100));
  }

  Future<void> _updateMarkers() async {
    final markers = <Marker>{};
    
    print('[Navigation] Updating markers - Current: ${_currentLocation != null}, Restaurant: ${_restaurantLocation != null}, Customer: ${_customerLocation != null}');
    
    if (_currentLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation!,
          infoWindow: const InfoWindow(
            title: 'Your Location',
            snippet: 'Driver position',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          visible: true,
        ),
      );
      print('[Navigation] Added current location marker at ${_currentLocation!.latitude}, ${_currentLocation!.longitude}');
    }
    
    if (_restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: _restaurantLocation!,
          infoWindow: const InfoWindow(
            title: 'Restaurant - Pickup',
            snippet: 'Pick up order here',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          visible: true,
        ),
      );
      print('[Navigation] Added restaurant marker at ${_restaurantLocation!.latitude}, ${_restaurantLocation!.longitude}');
    }
    
    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: const InfoWindow(
            title: 'Customer - Delivery',
            snippet: 'Deliver order here',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          visible: true,
        ),
      );
      print('[Navigation] Added customer marker at ${_customerLocation!.latitude}, ${_customerLocation!.longitude}');
    }

    setState(() {
      _markers = markers;
    });
    
    print('[Navigation] Total markers on map: ${_markers.length}');
  }

  void _onMapCreated(GoogleMapController controller) {
    print('[Navigation] Map controller created - Map is ready!');
    _mapController = controller;
    
    // Update markers immediately
    _updateMarkers();
    
    // Wait a bit for map to fully initialize, then update route
    Future.delayed(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      print('[Navigation] Map fully initialized, updating route...');
      print('[Navigation] Locations - Current: ${_currentLocation != null}, Restaurant: ${_restaurantLocation != null}, Customer: ${_customerLocation != null}');
      
      _updateMarkers();
      _updateActiveRoute();
      
      // Fit camera to show locations
      if (_currentLocation != null || _restaurantLocation != null || _customerLocation != null) {
        _fitBoundsToRoute();
      } else {
        // Show default location centered
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(const LatLng(46.0725, 18.2308), 13),
        );
      }
    });
  }

  Future<void> _openGoogleMapsNavigation(String destination) async {
    LatLng? targetLocation;
    String locationName;
    
    if (destination == 'restaurant') {
      targetLocation = _restaurantLocation;
      locationName = 'Restaurant';
    } else if (destination == 'customer') {
      targetLocation = _customerLocation;
      locationName = 'Customer';
    } else {
      return;
    }
    
    if (targetLocation == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$locationName location not loaded yet'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }
    
    // Use current location or default Pécs
    final startLocation = _currentLocation ?? const LatLng(46.0725, 18.2308);
    
    try {
      await NavigationService.openGoogleMapsNavigation(
        startLat: startLocation.latitude,
        startLng: startLocation.longitude,
        endLat: targetLocation.latitude,
        endLng: targetLocation.longitude,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Opening Google Maps navigation to $locationName'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('[Navigation] Error opening Google Maps: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open Google Maps: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _switchRoute(String destination) async {
    print('[Navigation] ==========================================');
    print('[Navigation] 🔄 BUTTON CLICKED: Switching route to: $destination');
    print('[Navigation] Current state:');
    print('[Navigation]   - CurrentLoc: ${_currentLocation?.latitude},${_currentLocation?.longitude} (null: ${_currentLocation == null})');
    print('[Navigation]   - Restaurant: ${_restaurantLocation?.latitude},${_restaurantLocation?.longitude} (null: ${_restaurantLocation == null})');
    print('[Navigation]   - Customer: ${_customerLocation?.latitude},${_customerLocation?.longitude} (null: ${_customerLocation == null})');
    print('[Navigation]   - MapController: ${_mapController != null ? "READY" : "NULL"}');
    print('[Navigation]   - Current polylines: ${_polylines.length}');
    
    // Show immediate feedback
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔄 Switching to ${destination == 'restaurant' ? 'Restaurant' : 'Customer'}...'),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.blue,
        ),
      );
    }
    
    LatLng? targetLocationNullable;
    
    if (destination == 'restaurant') {
      targetLocationNullable = _restaurantLocation;
      if (targetLocationNullable == null) {
        print('[Navigation] Restaurant location is NULL - cannot show route');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Restaurant location not loaded yet'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }
    } else if (destination == 'customer') {
      targetLocationNullable = _customerLocation;
      if (targetLocationNullable == null) {
        print('[Navigation] Customer location is NULL - cannot show route');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Customer location not loaded yet'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }
    } else {
      return;
    }
    
    // At this point, targetLocationNullable is guaranteed to be non-null
    final targetLocation = targetLocationNullable!;
    
    // Use current location or default Pécs
    final startLocation = _currentLocation ?? const LatLng(46.0725, 18.2308);
    
    print('[Navigation] Drawing route from ${startLocation.latitude},${startLocation.longitude} to ${targetLocation.latitude},${targetLocation.longitude}');
    
    // Update active destination AND draw route IMMEDIATELY
    if (mounted) {
      setState(() {
        _activeDestination = destination;
        // CRITICAL: Clear existing polylines first, then add new one
        _polylines.clear();
        _polylines.add(
          Polyline(
            polylineId: PolylineId('route_${destination}_${DateTime.now().millisecondsSinceEpoch}'),
            points: [startLocation, targetLocation],
            color: Colors.blue,
            width: 10,
            geodesic: true,
            visible: true,
            patterns: [],
          ),
        );
      });
      
      print('[Navigation] POLYLINE ADDED TO STATE: ${_polylines.length} polylines');
      print('[Navigation] Polyline points: ${_polylines.first.points.length}');
      print('[Navigation] Polyline color: ${_polylines.first.color}');
      print('[Navigation] Polyline width: ${_polylines.first.width}');
      print('[Navigation] Polyline visible: ${_polylines.first.visible}');
    }
    
    // Move camera to show route IMMEDIATELY
    if (_mapController != null) {
      print('[Navigation] Moving camera...');
      try {
        final bounds = LatLngBounds(
          southwest: LatLng(
            (startLocation.latitude < targetLocation.latitude ? startLocation.latitude : targetLocation.latitude) - 0.01,
            (startLocation.longitude < targetLocation.longitude ? startLocation.longitude : targetLocation.longitude) - 0.01,
          ),
          northeast: LatLng(
            (startLocation.latitude > targetLocation.latitude ? startLocation.latitude : targetLocation.latitude) + 0.01,
            (startLocation.longitude > targetLocation.longitude ? startLocation.longitude : targetLocation.longitude) + 0.01,
          ),
        );
        
        _mapController!.animateCamera(
          CameraUpdate.newLatLngBounds(bounds, 150),
        );
        print('[Navigation] Camera moved to bounds');
      } catch (e) {
        print('[Navigation] Error moving camera: $e');
        // Fallback: just move to center
        final centerLat = (startLocation.latitude + targetLocation.latitude) / 2;
        final centerLng = (startLocation.longitude + targetLocation.longitude) / 2;
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(centerLat, centerLng), 12),
        );
      }
    } else {
      print('[Navigation] MapController is NULL - cannot move camera');
    }
    
    // Try to fetch better route in background (optional)
    _fetchRoute(startLocation, targetLocation);
    
    // Show success
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Route to ${destination == 'restaurant' ? 'Restaurant' : 'Customer'} displayed!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
    
    print('[Navigation] ==========================================');
  }

  Future<void> _pickupOrder(OrderProvider orderProvider) async {
    try {
      await orderProvider.pickupOrder(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order picked up! Navigating to customer...'),
            backgroundColor: Colors.green,
          ),
        );
        // Route will automatically switch to customer after status update
        await Future.delayed(const Duration(seconds: 1));
        _refreshOrderStatus();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deliverOrder(OrderProvider orderProvider) async {
    try {
      await orderProvider.deliverOrder(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order delivered successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            Navigator.of(context).pop(true);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Always show the map, even during loading
    // Show loading indicator as overlay if needed
    
    if (_error != null && _currentLocation == null) {
      // Only show error screen if we have no fallback location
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
        title: Text(_activeDestination == 'customer' ? 'To Customer' : 'To Restaurant'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: () {
              if (_mapController != null && _currentLocation != null) {
                _mapController!.animateCamera(
                  CameraUpdate.newLatLngZoom(_currentLocation!, 16),
                );
              }
            },
            tooltip: 'My Location',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map Widget - ALWAYS show, even if no location data yet
          GoogleMap(
            key: const ValueKey('navigation_map'),
            onMapCreated: (GoogleMapController controller) {
              print('[Navigation] GoogleMap onMapCreated callback called - Map should be visible now!');
              _onMapCreated(controller);
            },
            initialCameraPosition: CameraPosition(
              target: _currentLocation ?? 
                     _restaurantLocation ?? 
                     _customerLocation ?? 
                     const LatLng(46.0725, 18.2308), // Default: Pécs, Hungary
              zoom: 13,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            mapType: MapType.normal,
            compassEnabled: true,
            zoomControlsEnabled: true,
            trafficEnabled: false,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            tiltGesturesEnabled: true,
            rotateGesturesEnabled: true,
            mapToolbarEnabled: false,
            onTap: (LatLng location) {
              print('[Navigation] Map tapped at: ${location.latitude}, ${location.longitude}');
            },
            onCameraMoveStarted: () {
              print('[Navigation] Camera move started');
              // User is manually controlling the camera
              _isUserControllingCamera = true;
            },
            onCameraIdle: () {
              print('[Navigation] Camera idle');
              // Reset after a delay to allow auto-follow again
              Future.delayed(const Duration(seconds: 5), () {
                if (mounted) {
                  _isUserControllingCamera = false;
                }
              });
            },
          ),
          // Debug info banner - at top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              width: double.infinity,
              color: Colors.blue[200]!.withOpacity(0.9),
              padding: const EdgeInsets.all(8),
              child: Text(
                'Map: ${_mapController != null ? "OK" : "WAIT"} | '
                'Loc: ${_currentLocation != null ? "OK" : "NO"} '
                'Rest: ${_restaurantLocation != null ? "OK" : "NO"} '
                'Cust: ${_customerLocation != null ? "OK" : "NO"}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Loading map and locations...',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          // Status Card
          Positioned(
            top: 50,
            left: 16,
            right: 16,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _activeDestination == 'customer' 
                              ? Icons.local_shipping 
                              : Icons.restaurant,
                          color: _activeDestination == 'customer' 
                              ? Colors.green 
                              : Colors.red,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _activeDestination == 'customer'
                                ? 'Delivering to Customer'
                                : 'Pickup from Restaurant',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_currentOrder != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Order #${_currentOrder!.id.substring(0, 8)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        'Status: ${_currentOrder!.status.name}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Action Buttons
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Consumer<OrderProvider>(
              builder: (context, orderProvider, _) {
                final orderStatus = _currentOrder?.status;
                final isPickedUp = orderStatus == OrderStatus.pickedup || 
                    orderStatus == OrderStatus.pickedUp;
                final canPickup = orderStatus == OrderStatus.ready || 
                    orderStatus == OrderStatus.confirmed;
                
                return Card(
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Route switching buttons - ALWAYS ENABLED for testing
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  // Ensure location tracking is active when navigating
                                  if (_locationSubscription == null) {
                                    _startLocationTracking();
                                  }
                                  _switchRoute('restaurant');
                                },
                                icon: const Icon(Icons.restaurant),
                                label: const Text('To Restaurant'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _activeDestination == 'restaurant' 
                                      ? Colors.red 
                                      : Colors.red[300],
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Navigation arrow button for restaurant
                            IconButton(
                              onPressed: _restaurantLocation != null
                                  ? () {
                                      // Ensure location tracking is active when navigating
                                      if (_locationSubscription == null) {
                                        _startLocationTracking();
                                      }
                                      _openGoogleMapsNavigation('restaurant');
                                    }
                                  : null,
                              icon: const Icon(Icons.navigation),
                              color: Colors.red,
                              iconSize: 28,
                              tooltip: 'Open Google Maps navigation to Restaurant',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.red[50],
                                padding: const EdgeInsets.all(12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  // Ensure location tracking is active when navigating
                                  if (_locationSubscription == null) {
                                    _startLocationTracking();
                                  }
                                  _switchRoute('customer');
                                },
                                icon: const Icon(Icons.person),
                                label: const Text('To Customer'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _activeDestination == 'customer' 
                                      ? Colors.green 
                                      : Colors.green[300],
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Navigation arrow button for customer
                            IconButton(
                              onPressed: _customerLocation != null
                                  ? () {
                                      // Ensure location tracking is active when navigating
                                      if (_locationSubscription == null) {
                                        _startLocationTracking();
                                      }
                                      _openGoogleMapsNavigation('customer');
                                    }
                                  : null,
                              icon: const Icon(Icons.navigation),
                              color: Colors.green,
                              iconSize: 28,
                              tooltip: 'Open Google Maps navigation to Customer',
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.green[50],
                                padding: const EdgeInsets.all(12),
                              ),
                            ),
                          ],
                        ),
                        // Debug info
                        if (_restaurantLocation == null || _customerLocation == null || _currentLocation == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Waiting for: ${_currentLocation == null ? "Location " : ""}'
                              '${_restaurantLocation == null ? "Restaurant " : ""}'
                              '${_customerLocation == null ? "Customer" : ""}',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.orange[700],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        const SizedBox(height: 12),
                        // Action button
                        if (canPickup)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _pickupOrder(orderProvider),
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Mark as Picked Up'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          )
                        else if (isPickedUp)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _deliverOrder(orderProvider),
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Mark as Delivered'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
