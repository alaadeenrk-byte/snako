import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import '../orders/handover_scan_screen.dart';
import '../../config/env_config.dart';

class NavigationScreen extends StatefulWidget {
  final String orderId;

  const NavigationScreen({super.key, required this.orderId});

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
  bool _isUserControllingCamera =
      false; // Track if user is manually controlling the map
  DateTime? _lastRouteUpdate; // Track last route update to throttle API calls

  @override
  void initState() {
    super.initState();
    // Initialize Google Maps Directions Service with API key
    // This enables real-time route calculation using Google Maps Directions API
    DirectionsService.setApiKey(EnvConfig.googleMapsApiKey);
    print('[Navigation] Google Maps API key initialized for in-app navigation');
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
          _error =
              'Location services are disabled. Please enable location services.';
          _isLoading = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _error =
                'Location permissions are denied. Please grant location permissions.';
            _isLoading = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _error =
              'Location permissions are permanently denied. Please enable in app settings.';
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

      print(
        '[Navigation] Got current position: ${position.latitude}, ${position.longitude}',
      );

      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _isLoading = false;
      });

      await _loadOrderDetails();
      _startLocationTracking();
    } catch (e) {
      print('[Navigation] Error getting location: $e');
      // Use default location (Algiers) as fallback
      setState(() {
        _currentLocation = const LatLng(
          36.7538,
          3.0588,
        ); // Default: Algiers, Algeria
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
        distanceFilter:
            5, // Update every 5 meters for more frequent updates during navigation
      ),
    ).listen(
      (Position position) {
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(position.latitude, position.longitude);
          });

          // CRITICAL: Update driver location in Firebase for customer tracking
          // Update immediately without waiting for error handling
          LocationTrackingService.updateDriverLocation(
            driverId,
            position,
          ).catchError((error) {
            print(
              '[Navigation] Error updating driver location in Firebase: $error',
            );
          });

          // Also update immediately on every position change when navigating
          // This ensures customer sees real-time updates

          _updateMarkers();
          _updateActiveRoute(); // Recalculate route with new position

          // Smoothly follow driver location on map in real-time (like Bolt/Uber)
          // Only auto-follow if user hasn't manually moved camera
          if (_mapController != null &&
              _currentLocation != null &&
              !_isUserControllingCamera) {
            // Use moveCamera for instant real-time updates (no animation delay)
            // This ensures the map follows the driver smoothly as they move
            _mapController!.moveCamera(
              CameraUpdate.newLatLng(_currentLocation!),
            );
          }

          // Periodically recalculate route for better navigation (throttled to avoid excessive API calls)
          if (_activeDestination != null && _currentLocation != null) {
            final destination =
                _activeDestination == 'restaurant'
                    ? _restaurantLocation
                    : _customerLocation;
            if (destination != null) {
              final now = DateTime.now();
              // Update route every 30 seconds or when driver moves significantly (500m)
              if (_lastRouteUpdate == null ||
                  now.difference(_lastRouteUpdate!).inSeconds >= 30) {
                _lastRouteUpdate = now;
                _fetchRoute(_currentLocation!, destination);
              }
            }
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
        print(
          '[Navigation] Order loaded: ${order.id}, status: ${order.status}',
        );
        setState(() {
          _currentOrder = order;
        });

        // Fetch restaurant location - try multiple sources
        bool restaurantLocationSet = false;

        // Method 1: Try to get from restaurant document in Firestore
        try {
          print(
            '[Navigation] Method 1: Fetching restaurant document: ${order.restaurantId}',
          );
          final restaurantDoc =
              await FirebaseFirestore.instance
                  .collection('restaurants')
                  .doc(order.restaurantId)
                  .get();

          if (restaurantDoc.exists) {
            final restaurantData = restaurantDoc.data();
            print(
              '[Navigation] Restaurant document exists. Data keys: ${restaurantData?.keys.toList()}',
            );

            final restaurantLocation = restaurantData?['location'] as GeoPoint?;
            if (restaurantLocation != null) {
              final lat = restaurantLocation.latitude;
              final lng = restaurantLocation.longitude;

              print(
                '[Navigation] Restaurant location from Firestore: $lat, $lng',
              );

              // A real store location is not (0, 0) and lies inside Algeria.
              final isInvalid = lat == 0.0 && lng == 0.0;
              final isOutsideAlgeria = !MapsConfig.isInAlgeria(lat, lng);

              if (isInvalid) {
                print(
                  '[Navigation] WARNING: WARNING: Restaurant location is (0, 0) - invalid! Will try geocoding address.',
                );
              } else if (isOutsideAlgeria) {
                print(
                  '[Navigation] WARNING: WARNING: Restaurant location appears to be outside Algeria!',
                );
                print(
                  '[Navigation] Will try geocoding the restaurant address from order instead.',
                );
              } else {
                // Location looks valid - use it
                setState(() {
                  _restaurantLocation = LatLng(lat, lng);
                  restaurantLocationSet = true;
                });
                print(
                  '[Navigation]  Restaurant location set from Firestore: ${_restaurantLocation!.latitude}, ${_restaurantLocation!.longitude}',
                );
              }
            } else {
              print(
                '[Navigation] Restaurant location is NULL in Firestore document',
              );
            }
          } else {
            print(
              '[Navigation] Restaurant document does not exist: ${order.restaurantId}',
            );
          }
        } catch (e, stackTrace) {
          print('[Navigation] Error fetching restaurant from Firestore: $e');
        }

        // Method 2: If location not set or invalid, geocode the restaurant address from order
        if (!restaurantLocationSet &&
            order.restaurantAddress != null &&
            order.restaurantAddress!.isNotEmpty) {
          try {
            print(
              '[Navigation] Method 2: Geocoding restaurant address from order: ${order.restaurantAddress}',
            );
            final locations = await locationFromAddress(
              order.restaurantAddress!,
            );

            if (locations.isNotEmpty) {
              final location = locations.first;
              setState(() {
                _restaurantLocation = LatLng(
                  location.latitude,
                  location.longitude,
                );
                restaurantLocationSet = true;
              });
              print(
                '[Navigation]  Restaurant location set from geocoded address: ${_restaurantLocation!.latitude}, ${_restaurantLocation!.longitude}',
              );
            } else {
              print(
                '[Navigation] ERROR: Could not geocode restaurant address: ${order.restaurantAddress}',
              );
            }
          } catch (e) {
            print('[Navigation] ERROR: Error geocoding restaurant address: $e');
          }
        }

        // Final check
        if (!restaurantLocationSet) {
          print(
            '[Navigation] ERROR: ERROR: Could not determine restaurant location from any source!',
          );
          print('[Navigation] Order restaurantId: ${order.restaurantId}');
          print(
            '[Navigation] Order restaurantAddress: ${order.restaurantAddress ?? "NULL"}',
          );
        }

        // Customer location is the delivery location
        setState(() {
          _customerLocation = LatLng(
            order.deliveryLocation.latitude,
            order.deliveryLocation.longitude,
          );
        });
        print(
          '[Navigation] Customer location: ${_customerLocation!.latitude}, ${_customerLocation!.longitude}',
        );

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
      print(
        '[Navigation] Fetching route from ${start.latitude},${start.longitude} to ${end.latitude},${end.longitude}',
      );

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
              color:
                  _activeDestination == 'customer'
                      ? SnakoColors.mintTea
                      : SnakoColors.harissa,
              width: 8, // Increased width for better visibility
              geodesic: true,
              visible: true,
              zIndex: 1, // Ensure route is above other elements
            ),
          };
          _activeRoute = _polylines.first;
        });

        print(
          '[Navigation]  Route polyline added to map with ${points.length} points',
        );
        print('[Navigation] Polyline color: ${_polylines.first.color}');
        print('[Navigation] Polyline width: ${_polylines.first.width}');

        // Fit bounds to show entire route immediately
        if (_mapController != null) {
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && _mapController != null) {
              _fitBoundsToRoute();
              print('[Navigation] Camera adjusted to show route');
            }
          });
        }
      } else {
        print(
          '[Navigation] No route points returned, using fallback straight line',
        );
        // Fallback: ALWAYS show straight line route
        if (mounted) {
          setState(() {
            _polylines = {
              Polyline(
                polylineId: const PolylineId('fallback_route'),
                points: [start, end],
                color:
                    _activeDestination == 'customer'
                        ? SnakoColors.mintTea
                        : SnakoColors.harissa,
                width: 8, // Increased width for better visibility
                geodesic: true,
                visible: true,
                zIndex: 1,
              ),
            };
          });

          // Fit camera to show the route
          if (_mapController != null) {
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted && _mapController != null) {
                _fitBoundsToRoute();
              }
            });
          }

          print(
            '[Navigation]  Fallback route line displayed from ${start.latitude},${start.longitude} to ${end.latitude},${end.longitude}',
          );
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
              color:
                  _activeDestination == 'customer'
                      ? SnakoColors.mintTea
                      : SnakoColors.harissa,
              width: 8, // Increased width for better visibility
              geodesic: true,
              visible: true,
              zIndex: 1,
            ),
          };
        });

        // Fit camera to show the route
        if (_mapController != null) {
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && _mapController != null) {
              _fitBoundsToRoute();
            }
          });
        }

        print('[Navigation]  Fallback route displayed due to error: $e');
      }
    }
  }

  void _fitBoundsToRoute() {
    if (_mapController == null) return;

    final locations = <LatLng>[];

    // Always include current location if available
    if (_currentLocation != null) {
      locations.add(_currentLocation!);
    }

    // Include destination based on active route
    if (_activeDestination == 'restaurant' && _restaurantLocation != null) {
      locations.add(_restaurantLocation!);
    } else if (_activeDestination == 'customer' && _customerLocation != null) {
      locations.add(_customerLocation!);
    }

    // If we have a route polyline, include all points from it for accurate bounds
    if (_polylines.isNotEmpty && _polylines.first.points.isNotEmpty) {
      locations.addAll(_polylines.first.points);
    }

    if (locations.isEmpty) {
      print('[Navigation] WARNING: No locations to fit bounds');
      return;
    }

    if (locations.length == 1) {
      // Single location - just center on it with good zoom
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(locations.first, 16),
      );
      print('[Navigation]  Camera centered on single location');
      return;
    }

    // Calculate bounds from all locations (including route points)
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

    // Add padding to ensure route is fully visible
    final latPadding = (maxLat - minLat) * 0.2;
    final lngPadding = (maxLng - minLng) * 0.2;
    final minPadding = 0.01; // Minimum ~1km padding

    final bounds = LatLngBounds(
      southwest: LatLng(
        minLat - (latPadding < minPadding ? minPadding : latPadding),
        minLng - (lngPadding < minPadding ? minPadding : lngPadding),
      ),
      northeast: LatLng(
        maxLat + (latPadding < minPadding ? minPadding : latPadding),
        maxLng + (lngPadding < minPadding ? minPadding : lngPadding),
      ),
    );

    try {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          bounds,
          120,
        ), // Increased padding for better visibility
      );
      print(
        '[Navigation]  Camera fitted to show route bounds (${locations.length} points)',
      );
    } catch (e) {
      print('[Navigation] WARNING: Error fitting bounds: $e');
      // Fallback: center between start and end
      if (locations.length >= 2) {
        final centerLat =
            (locations.first.latitude + locations.last.latitude) / 2;
        final centerLng =
            (locations.first.longitude + locations.last.longitude) / 2;
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(centerLat, centerLng), 14),
        );
        print('[Navigation]  Camera centered on route (fallback)');
      }
    }
  }

  Future<void> _updateMarkers() async {
    final markers = <Marker>{};

    print(
      '[Navigation] Updating markers - Current: ${_currentLocation != null}, Restaurant: ${_restaurantLocation != null}, Customer: ${_customerLocation != null}',
    );

    if (_currentLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Your Location'),
            snippet: AppStrings.translate(context, 'Driver position'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          visible: true,
        ),
      );
      print(
        '[Navigation] Added current location marker at ${_currentLocation!.latitude}, ${_currentLocation!.longitude}',
      );
    }

    if (_restaurantLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('restaurant'),
          position: _restaurantLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Restaurant - Pickup'),
            snippet: AppStrings.translate(context, 'Pick up order here'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          visible: true,
        ),
      );
      print(
        '[Navigation] Added restaurant marker at ${_restaurantLocation!.latitude}, ${_restaurantLocation!.longitude}',
      );
    }

    if (_customerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('customer'),
          position: _customerLocation!,
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Customer - Delivery'),
            snippet: AppStrings.translate(context, 'Deliver order here'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          visible: true,
        ),
      );
      print(
        '[Navigation] Added customer marker at ${_customerLocation!.latitude}, ${_customerLocation!.longitude}',
      );
    }

    setState(() {
      _markers = markers;
    });

    print('[Navigation] Total markers on map: ${_markers.length}');
  }

  void _onMapCreated(GoogleMapController controller) {
    print('[Navigation] ==========================================');
    print('[Navigation]  Map controller created - Map is ready!');
    print('[Navigation] API Key configured in AndroidManifest.xml');
    print('[Navigation] If map tiles are blank, check:');
    print('[Navigation] 1. API key restrictions in Google Cloud Console');
    print('[Navigation] 2. Package name matches: com.fooddelivery.driver_app');
    print('[Navigation] 3. SHA-1 fingerprint is added to API key restrictions');
    print('[Navigation] 4. Maps SDK for Android is enabled');
    print('[Navigation] ==========================================');
    _mapController = controller;

    // Update markers immediately
    _updateMarkers();

    // Wait a bit for map to fully initialize, then update route
    Future.delayed(const Duration(milliseconds: 1000), () {
      if (!mounted) return;
      print('[Navigation] Map fully initialized, updating route...');
      print(
        '[Navigation] Locations - Current: ${_currentLocation != null}, Restaurant: ${_restaurantLocation != null}, Customer: ${_customerLocation != null}',
      );

      _updateMarkers();
      _updateActiveRoute();

      // Fit camera to show locations
      if (_currentLocation != null ||
          _restaurantLocation != null ||
          _customerLocation != null) {
        _fitBoundsToRoute();
      } else {
        // Show default location centered
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(const LatLng(36.7538, 3.0588), 13),
        );
      }
    });
  }

  // Removed external Google Maps navigation - using in-app navigation only
  // The navigation icon now just switches routes in-app

  Future<void> _switchRoute(String destination) async {
    print('[Navigation] ==========================================');
    print('[Navigation]  BUTTON CLICKED: Switching route to: $destination');
    print('[Navigation] Current state:');
    print(
      '[Navigation]   - CurrentLoc: ${_currentLocation?.latitude},${_currentLocation?.longitude} (null: ${_currentLocation == null})',
    );
    print(
      '[Navigation]   - Restaurant: ${_restaurantLocation?.latitude},${_restaurantLocation?.longitude} (null: ${_restaurantLocation == null})',
    );
    print(
      '[Navigation]   - Customer: ${_customerLocation?.latitude},${_customerLocation?.longitude} (null: ${_customerLocation == null})',
    );
    print(
      '[Navigation]   - MapController: ${_mapController != null ? "READY" : "NULL"}',
    );
    print('[Navigation]   - Current polylines: ${_polylines.length}');

    // Show immediate feedback
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Switching to {destination}...',
              values: {
                'destination': AppStrings.translate(
                  context,
                  destination == 'restaurant' ? 'Restaurant' : 'Customer',
                ),
              },
            ),
          ),
          duration: const Duration(seconds: 1),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }

    LatLng? targetLocationNullable;

    if (destination == 'restaurant') {
      targetLocationNullable = _restaurantLocation;
      if (targetLocationNullable == null) {
        print(
          '[Navigation] ERROR: Restaurant location is NULL - attempting to reload...',
        );
        // Try to reload restaurant location
        await _loadOrderDetails();
        targetLocationNullable = _restaurantLocation;

        if (targetLocationNullable == null) {
          print(
            '[Navigation] ERROR: Restaurant location still NULL after reload',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppStrings.translate(
                    context,
                    'Restaurant location not available. Please check the order details.',
                  ),
                ),
                backgroundColor: SnakoColors.harissa,
                duration: Duration(seconds: 5),
              ),
            );
          }
          return;
        }
      }
      print(
        '[Navigation]  Using restaurant location: ${targetLocationNullable.latitude}, ${targetLocationNullable.longitude}',
      );
      // Validate location
      if (!MapsConfig.isInAlgeria(
        targetLocationNullable.latitude,
        targetLocationNullable.longitude,
      )) {
        print(
          '[Navigation] WARNING: WARNING: Restaurant location appears to be outside Algeria!',
        );
        print(
          '[Navigation] This might be incorrect. Check Firestore restaurant document.',
        );
      }
    } else if (destination == 'customer') {
      targetLocationNullable = _customerLocation;
      if (targetLocationNullable == null) {
        print('[Navigation] Customer location is NULL - cannot show route');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(
                  context,
                  'Customer location not loaded yet',
                ),
              ),
              backgroundColor: SnakoColors.harissa,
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

    // Use current location or default Algiers
    final startLocation = _currentLocation ?? const LatLng(36.7538, 3.0588);

    print(
      '[Navigation] Drawing route from ${startLocation.latitude},${startLocation.longitude} to ${targetLocation.latitude},${targetLocation.longitude}',
    );

    // Update active destination AND draw route IMMEDIATELY
    if (mounted) {
      setState(() {
        _activeDestination = destination;
        // CRITICAL: Clear existing polylines first, then add new one
        _polylines.clear();
        _polylines.add(
          Polyline(
            polylineId: PolylineId(
              'route_${destination}_${DateTime.now().millisecondsSinceEpoch}',
            ),
            points: [startLocation, targetLocation],
            color:
                destination == 'customer'
                    ? SnakoColors.mintTea
                    : SnakoColors.harissa,
            width: 8, // Visible width
            geodesic: true,
            visible: true,
            zIndex: 1,
            patterns: [],
          ),
        );
      });

      print(
        '[Navigation]  POLYLINE ADDED TO STATE: ${_polylines.length} polylines',
      );
      print('[Navigation] Polyline points: ${_polylines.first.points.length}');
      print('[Navigation] Polyline color: ${_polylines.first.color}');
      print('[Navigation] Polyline width: ${_polylines.first.width}');
      print('[Navigation] Polyline visible: ${_polylines.first.visible}');
    }

    // Move camera to show route IMMEDIATELY - ensure route is visible
    if (_mapController != null) {
      print('[Navigation] Moving camera to show route...');
      // Use _fitBoundsToRoute which includes all route points
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && _mapController != null) {
          _fitBoundsToRoute();
          print('[Navigation]  Camera positioned to show route');
        }
      });
    } else {
      print('[Navigation] WARNING: MapController is NULL - cannot move camera');
    }

    // Fetch detailed route from Google Directions API in background
    // This will replace the simple straight line with actual road route
    _fetchRoute(startLocation, targetLocation);

    print('[Navigation]  Route polyline drawn and camera positioned');
    print('[Navigation] ==========================================');
  }

  Future<void> _pickupOrder(OrderProvider orderProvider) async {
    try {
      final confirmed = await HandoverScanScreen.open(
        context,
        orderId: widget.orderId,
        stage: HandoverStage.pickup,
      );
      if (!confirmed) return;
      await orderProvider.pickupOrder(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(
                context,
                'Order picked up! Navigating to customer...',
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
        // Route will automatically switch to customer after status update
        await Future.delayed(const Duration(seconds: 1));
        _refreshOrderStatus();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  Future<void> _deliverOrder(OrderProvider orderProvider) async {
    try {
      final confirmed = await HandoverScanScreen.open(
        context,
        orderId: widget.orderId,
        stage: HandoverStage.delivery,
      );
      if (!confirmed) return;
      await orderProvider.deliverOrder(widget.orderId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(context, 'Order delivered successfully!'),
            ),
            backgroundColor: SnakoColors.mintTea,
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
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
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
        appBar: AppBar(
          title: Text(AppStrings.translate(context, 'Navigation')),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 64, color: SnakoColors.harissa),
              const SizedBox(height: 16),
              Text(AppStrings.translate(context, _error!)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                  });
                  _initializeLocation();
                },
                child: Text(AppStrings.translate(context, 'Retry')),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _activeDestination == 'customer' ? 'To Customer' : 'To Restaurant',
        ),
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
            tooltip: AppStrings.translate(context, 'My Location'),
          ),
        ],
      ),
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Real Google Maps Widget (google_maps_flutter) - Full interactive map like Bolt/Uber
            // This uses the actual Google Maps SDK, not a simulation or placeholder
            // Users can pan, zoom, tilt, and rotate the map without leaving the app
            Positioned.fill(
              child: GoogleMap(
                key: const ValueKey('navigation_map'),
                onMapCreated: (GoogleMapController controller) {
                  print(
                    '[Navigation]  Real Google Maps SDK initialized - Full interactive map ready!',
                  );
                  _onMapCreated(controller);
                },
                initialCameraPosition: CameraPosition(
                  target:
                      _currentLocation ??
                      _restaurantLocation ??
                      _customerLocation ??
                      const LatLng(
                        36.7538,
                        3.0588,
                      ), // Default: Algiers, Algeria
                  zoom: 13,
                ),
                markers: _markers, // Real-time moving markers
                polylines: _polylines, // Real-time route polylines
                myLocationEnabled: true, // Shows blue dot for current location
                myLocationButtonEnabled: true,
                mapType: MapType.normal, // Real Google Maps tiles
                compassEnabled: true,
                zoomControlsEnabled: false, // Custom controls
                trafficEnabled: true, // Real-time traffic data
                zoomGesturesEnabled: true, // Pinch to zoom
                scrollGesturesEnabled: true, // Pan/drag map
                tiltGesturesEnabled: true, // Two-finger tilt
                rotateGesturesEnabled: true, // Two-finger rotate
                mapToolbarEnabled: false,
                liteModeEnabled:
                    false, // CRITICAL: Full interactive map, not lite mode
                onTap: (LatLng location) {
                  print(
                    '[Navigation] Map tapped at: ${location.latitude}, ${location.longitude}',
                  );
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
            ),
            // Loading overlay
            if (_isLoading)
              Container(
                color: Colors.black54,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 16),
                      Text(
                        AppStrings.translate(
                          context,
                          'Loading map and locations...',
                        ),
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            // Status Card - Modern Design
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              right: 16,
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors:
                          _activeDestination == 'customer'
                              ? [
                                SnakoColors.mintTea.withValues(alpha: 0.08),
                                SnakoColors.mintTea.withValues(alpha: 0.12),
                              ]
                              : [
                                SnakoColors.harissa.withValues(alpha: 0.08),
                                SnakoColors.harissa.withValues(alpha: 0.12),
                              ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color:
                                  _activeDestination == 'customer'
                                      ? SnakoColors.mintTea
                                      : SnakoColors.harissa,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _activeDestination == 'customer'
                                  ? Icons.local_shipping
                                  : Icons.restaurant,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _activeDestination == 'customer'
                                      ? 'Delivering to Customer'
                                      : 'Pickup from Restaurant',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                if (_currentOrder != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    AppStrings.format(
                                      context,
                                      'Order #{id}',
                                      values: {
                                        'id': _currentOrder!.id.substring(0, 8),
                                      },
                                    ),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[700],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_currentOrder != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color:
                                  _activeDestination == 'customer'
                                      ? SnakoColors.mintTea
                                      : SnakoColors.harissa,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16,
                                color:
                                    _activeDestination == 'customer'
                                        ? SnakoColors.mintTea
                                        : SnakoColors.harissa,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppStrings.format(
                                  context,
                                  'Status: {status}',
                                  values: {
                                    'status': AppStrings.translate(
                                      context,
                                      Formatters.formatOrderStatus(
                                        _currentOrder!.status.name,
                                      ),
                                    ),
                                  },
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      _activeDestination == 'customer'
                                          ? Theme.of(
                                            context,
                                          ).colorScheme.onSurface
                                          : Theme.of(
                                            context,
                                          ).colorScheme.primary,
                                ),
                              ),
                            ],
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
                  final isPickedUp =
                      orderStatus == OrderStatus.pickedup ||
                      orderStatus == OrderStatus.pickedUp;
                  final canPickup =
                      orderStatus == OrderStatus.ready ||
                      orderStatus == OrderStatus.confirmed;

                  return Card(
                    elevation: 8,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: Theme.of(context).colorScheme.surface,
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Route switching buttons - Side by side
                          Row(
                            children: [
                              Expanded(
                                child: _buildRouteButton(
                                  icon: Icons.restaurant,
                                  label: 'Restaurant',
                                  isActive: _activeDestination == 'restaurant',
                                  color: SnakoColors.harissa,
                                  onPressed: () {
                                    if (_locationSubscription == null) {
                                      _startLocationTracking();
                                    }
                                    _switchRoute('restaurant');
                                  },
                                  onNavigate:
                                      _restaurantLocation != null
                                          ? () {
                                            // In-app navigation - just switch route and center map
                                            if (_locationSubscription == null) {
                                              _startLocationTracking();
                                            }
                                            _switchRoute('restaurant');
                                            // Center map on restaurant
                                            if (_mapController != null &&
                                                _restaurantLocation != null) {
                                              _mapController!.animateCamera(
                                                CameraUpdate.newLatLngZoom(
                                                  _restaurantLocation!,
                                                  16,
                                                ),
                                              );
                                            }
                                          }
                                          : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildRouteButton(
                                  icon: Icons.person,
                                  label: 'Customer',
                                  isActive: _activeDestination == 'customer',
                                  color: SnakoColors.mintTea,
                                  onPressed: () {
                                    if (_locationSubscription == null) {
                                      _startLocationTracking();
                                    }
                                    _switchRoute('customer');
                                  },
                                  onNavigate:
                                      _customerLocation != null
                                          ? () {
                                            // In-app navigation - just switch route and center map
                                            if (_locationSubscription == null) {
                                              _startLocationTracking();
                                            }
                                            _switchRoute('customer');
                                            // Center map on customer
                                            if (_mapController != null &&
                                                _customerLocation != null) {
                                              _mapController!.animateCamera(
                                                CameraUpdate.newLatLngZoom(
                                                  _customerLocation!,
                                                  16,
                                                ),
                                              );
                                            }
                                          }
                                          : null,
                                ),
                              ),
                            ],
                          ),
                          // Action button
                          if (canPickup) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => _pickupOrder(orderProvider),
                                icon: const Icon(Icons.check_circle, size: 22),
                                label: Text(
                                  AppStrings.translate(
                                    context,
                                    'Mark as Picked Up',
                                  ),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: SnakoColors.harissa,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 4,
                                  shadowColor: SnakoColors.harissa.withOpacity(
                                    0.5,
                                  ),
                                ),
                              ),
                            ),
                          ] else if (isPickedUp) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => _deliverOrder(orderProvider),
                                icon: const Icon(Icons.done_all, size: 22),
                                label: Text(
                                  AppStrings.translate(
                                    context,
                                    'Mark as Delivered',
                                  ),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: SnakoColors.mintTea,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 4,
                                  shadowColor: SnakoColors.mintTea.withOpacity(
                                    0.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color color,
    required VoidCallback onPressed,
    VoidCallback? onNavigate,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isActive ? color : color.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? color : color.withOpacity(0.5),
          width: 2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: isActive ? Colors.white : color, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    AppStrings.translate(context, label),
                    style: TextStyle(
                      color: isActive ? Colors.white : color,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onNavigate != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onNavigate,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surface.withOpacity(0.3),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.navigation,
                        color: isActive ? Colors.white : color,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
