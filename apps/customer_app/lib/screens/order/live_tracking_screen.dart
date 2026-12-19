import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geocoding/geocoding.dart';
import '../../providers/order_provider.dart';
import '../../config/env_config.dart';
import '../../widgets/finished_order_view.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String orderId;

  const LiveTrackingScreen({super.key, required this.orderId});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

  GoogleMapController? _mapController;
  LatLng? _customerLocation;
  LatLng? _restaurantLocation;
  LatLng? _driverLocation;
  double? _driverHeading; // Driver's heading/bearing in degrees
  double? _driverSpeed; // Driver's speed in m/s
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  bool _isLoading = true;
  String? _error;
  Order? _order;
  StreamSubscription<Map<String, dynamic>?>? _locationSubscription;
  StreamSubscription<Order?>? _orderSubscription;
  Timer? _routeUpdateTimer;
  DateTime? _lastCameraUpdate;
  bool _autoFollowDriver = true; // Auto-follow driver location
  bool _is3DMode = true; // Enable 3D mode by default for classic map view
  static const _cameraUpdateThrottle = Duration(
    seconds: 2,
  ); // Update camera every 2 seconds for smoother movement

  @override
  void initState() {
    super.initState();
    // Initialize Google Maps Directions Service with API key
    // This enables real-time route calculation using Google Maps Directions API
    DirectionsService.setApiKey(EnvConfig.googleMapsApiKey);
    print(
      '[LiveTracking] Google Maps API key initialized for in-app live tracking',
    );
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
          final restaurantDoc =
              await FirebaseFirestore.instance
                  .collection('restaurants')
                  .doc(order.restaurantId)
                  .get();

          if (restaurantDoc.exists) {
            final restaurantData = restaurantDoc.data();
            final location = restaurantData?['location'] as GeoPoint?;
            final restaurantAddress = restaurantData?['address'] as String?;

            bool useLocation = false;

            if (location != null) {
              final lat = location.latitude;
              final lng = location.longitude;

              // A real store location is not (0, 0) and lies inside Algeria.
              final isInvalid = lat == 0.0 && lng == 0.0;
              final isOutsideAlgeria = !MapsConfig.isInAlgeria(lat, lng);

              if (!isInvalid && !isOutsideAlgeria) {
                // Location looks valid - use it
                setState(() {
                  _restaurantLocation = LatLng(lat, lng);
                });
                useLocation = true;
                print(
                  '[LiveTracking] Restaurant location from Firestore: $lat, $lng',
                );
              } else {
                print(
                  '[LiveTracking] WARNING: Restaurant location is invalid (outside Algeria or 0,0), will try geocoding address',
                );
              }
            }

            // If location is invalid or missing, try geocoding the address
            if (!useLocation &&
                restaurantAddress != null &&
                restaurantAddress.isNotEmpty) {
              try {
                // Make address more specific by adding city if not present
                String addressToGeocode = restaurantAddress;
                if (!addressToGeocode.toLowerCase().contains('alg')) {
                  addressToGeocode = '$restaurantAddress, Algeria';
                }

                print(
                  '[LiveTracking] Geocoding restaurant address: $addressToGeocode',
                );
                final locations = await locationFromAddress(addressToGeocode);

                if (locations.isNotEmpty) {
                  final geocodedLocation = locations.first;
                  final geocodedLat = geocodedLocation.latitude;
                  final geocodedLng = geocodedLocation.longitude;

                  // Validate geocoded result - reject points outside Algeria
                  final isInvalid = geocodedLat == 0.0 && geocodedLng == 0.0;
                  final isOutsideAlgeria =
                      !MapsConfig.isInAlgeria(geocodedLat, geocodedLng);

                  if (!isInvalid && !isOutsideAlgeria) {
                    setState(() {
                      _restaurantLocation = LatLng(geocodedLat, geocodedLng);
                    });
                    print(
                      '[LiveTracking] Restaurant location geocoded: $geocodedLat, $geocodedLng',
                    );
                    useLocation = true;
                  } else {
                    print(
                      '[LiveTracking] WARNING: Geocoded location is invalid (outside Algeria or 0,0), will try order restaurantAddress',
                    );
                  }
                } else {
                  print(
                    '[LiveTracking] ERROR: Could not geocode restaurant address',
                  );
                }
              } catch (e) {
                print(
                  '[LiveTracking] ERROR: Error geocoding restaurant address: $e',
                );
              }
            }

            // Final fallback: try geocoding order's restaurantAddress if still no location
            if (!useLocation &&
                order.restaurantAddress != null &&
                order.restaurantAddress!.isNotEmpty &&
                order.restaurantAddress != restaurantAddress) {
              try {
                String addressToGeocode = order.restaurantAddress!;
                if (!addressToGeocode.toLowerCase().contains('alg')) {
                  addressToGeocode = '${order.restaurantAddress}, Algeria';
                }

                print(
                  '[LiveTracking] Fallback: Geocoding order restaurantAddress: $addressToGeocode',
                );
                final locations = await locationFromAddress(addressToGeocode);

                if (locations.isNotEmpty) {
                  final geocodedLocation = locations.first;
                  final geocodedLat = geocodedLocation.latitude;
                  final geocodedLng = geocodedLocation.longitude;

                  // Validate geocoded result - reject points outside Algeria
                  final isInvalid = geocodedLat == 0.0 && geocodedLng == 0.0;
                  final isOutsideAlgeria =
                      !MapsConfig.isInAlgeria(geocodedLat, geocodedLng);

                  if (!isInvalid && !isOutsideAlgeria) {
                    setState(() {
                      _restaurantLocation = LatLng(geocodedLat, geocodedLng);
                    });
                    print(
                      '[LiveTracking] Restaurant location geocoded from order address: $geocodedLat, $geocodedLng',
                    );
                  } else {
                    print(
                      '[LiveTracking] ERROR: Order restaurantAddress also geocoded to invalid location (outside Algeria or 0,0)',
                    );
                  }
                }
              } catch (e) {
                print(
                  '[LiveTracking] ERROR: Error geocoding order restaurantAddress: $e',
                );
              }
            }
          }
        } catch (e) {
          print('[LiveTracking] Error fetching restaurant location: $e');
        }

        await _updateMarkersAndRoute();

        // Subscribe to order updates first (this will handle driver assignment)
        _subscribeToOrderUpdates(orderProvider);

        // Start tracking driver location if driver is already assigned
        if (order.driverId != null) {
          _startDriverLocationTracking(order.driverId!);
        }

        // Update camera after a short delay to ensure all locations are loaded
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted && _mapController != null) {
            _updateCameraPosition();
          }
        });

        setState(() {
          _isLoading = false;
        });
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

    // First, try to get current location immediately
    LocationTrackingService.getDriverLocation(driverId)
        .then((locationData) {
          if (locationData != null && mounted) {
            final lat = (locationData['latitude'] as num?)?.toDouble();
            final lng = (locationData['longitude'] as num?)?.toDouble();
            final heading = (locationData['heading'] as num?)?.toDouble();
            final speed = (locationData['speed'] as num?)?.toDouble();

            if (lat != null && lng != null) {
              setState(() {
                _driverLocation = LatLng(lat, lng);
                _driverHeading = heading;
                _driverSpeed = speed;
              });
              _updateMarkersAndRoute();

              // Update camera to show driver location immediately
              if (_mapController != null) {
                Future.delayed(const Duration(milliseconds: 400), () {
                  if (mounted && _mapController != null) {
                    _updateCameraPosition();
                  }
                });
              }
            }
          }
        })
        .catchError((error) {
          print('Error getting initial driver location: $error');
        });

    // Then listen for real-time updates
    _locationSubscription = LocationTrackingService.streamDriverLocation(
      driverId,
    ).listen(
      (locationData) {
        if (locationData != null && mounted) {
          final lat = (locationData['latitude'] as num?)?.toDouble();
          final lng = (locationData['longitude'] as num?)?.toDouble();
          final heading = (locationData['heading'] as num?)?.toDouble();
          final speed = (locationData['speed'] as num?)?.toDouble();

          if (lat != null && lng != null) {
            final wasFirstLocation = _driverLocation == null;

            setState(() {
              _driverLocation = LatLng(lat, lng);
              _driverHeading = heading;
              _driverSpeed = speed;
            });
            _updateMarkersAndRoute();

            // Always update camera when driver location first arrives
            if (_mapController != null) {
              if (wasFirstLocation) {
                // First location update - show all locations (driver, customer, restaurant)
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (mounted && _mapController != null) {
                    _updateCameraPosition();
                  }
                });
                _lastCameraUpdate = DateTime.now();
              } else if (_autoFollowDriver) {
                // Subsequent updates - use smooth 3D camera following (like Bolt/Uber)
                // Update more frequently for smooth movement
                final now = DateTime.now();
                if (_lastCameraUpdate == null ||
                    now.difference(_lastCameraUpdate!) >
                        const Duration(seconds: 2)) {
                  _lastCameraUpdate = now;

                  // Use 3D camera position with tilt and bearing for classic map view
                  if (_mapController != null && _driverLocation != null) {
                    if (_is3DMode &&
                        _driverSpeed != null &&
                        _driverSpeed! > 1.0 &&
                        _driverHeading != null) {
                      // Driver is moving - use 3D following with tilt and bearing (classic Bolt/Uber style)
                      _mapController!.animateCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(
                            target: _driverLocation!,
                            zoom: 17, // Closer zoom for better detail
                            bearing:
                                _driverHeading!, // Rotate map to match driver direction
                            tilt:
                                60, // 3D tilt for classic perspective view (0-90 degrees)
                          ),
                        ),
                      );
                    } else if (_is3DMode) {
                      // 3D mode but driver is slow/stopped - use moderate tilt
                      _mapController!.animateCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(
                            target: _driverLocation!,
                            zoom: 16,
                            tilt: 45, // Moderate 3D tilt
                          ),
                        ),
                      );
                    } else {
                      // 2D mode - use smooth moveCamera for instant updates
                      _mapController!.moveCamera(
                        CameraUpdate.newLatLng(_driverLocation!),
                      );
                    }
                  }
                }
              }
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

    // Collect all locations to show
    final locations = <LatLng>[];
    if (_customerLocation != null) locations.add(_customerLocation!);
    if (_restaurantLocation != null) locations.add(_restaurantLocation!);
    if (_driverLocation != null) locations.add(_driverLocation!);

    if (locations.isEmpty) {
      // If no locations yet, center on default location
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(const LatLng(36.7538, 3.0588), 13),
      );
      return;
    }

    if (locations.length > 1) {
      // Calculate bounds to show all locations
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

  /// Update camera to follow driver smoothly with 3D effects
  void _updateCameraToFollowDriver() {
    if (_mapController == null || _driverLocation == null) return;

    // Enhanced 3D camera following (like Bolt/Uber classic view)
    if (_is3DMode) {
      if (_driverSpeed != null && _driverSpeed! > 1.0) {
        // Driver is moving - use 3D perspective with tilt and bearing
        if (_driverHeading != null) {
          _mapController!.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: _driverLocation!,
                zoom: 17, // Closer zoom for better detail
                bearing:
                    _driverHeading!, // Rotate map to match driver direction
                tilt: 60, // 3D tilt for classic perspective (0-90 degrees)
              ),
            ),
          );
        } else {
          // No heading, but still use 3D tilt
          _mapController!.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: _driverLocation!,
                zoom: 16,
                tilt: 45, // Moderate 3D tilt
              ),
            ),
          );
        }
      } else {
        // Driver is stationary or slow - use top-down view with slight tilt
        _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: _driverLocation!,
              zoom: 15,
              tilt: 30, // Light 3D tilt even when stationary
            ),
          ),
        );
      }
    } else {
      // 2D mode - simple top-down view
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(_driverLocation!, 16),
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
                _order?.restaurantName ??
                AppStrings.translate(context, 'Pickup location'),
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }

    if (_driverLocation != null) {
      // Enhanced driver marker with heading and speed info
      BitmapDescriptor driverIcon = BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueBlue,
      );

      String driverInfo = _tr('Driver on the way');
      if (_driverSpeed != null && _driverSpeed! > 0) {
        final speedKmh = (_driverSpeed! * 3.6).toStringAsFixed(0);
        driverInfo = AppStrings.format(
          context,
          'Moving at {speed} km/h',
          values: {'speed': speedKmh},
        );
        if (_driverHeading != null) {
          final direction = _tr(_getDirectionFromHeading(_driverHeading!));
          driverInfo = AppStrings.format(
            context,
            '{direction} • {speed} km/h',
            values: {'direction': direction, 'speed': speedKmh},
          );
        }
      } else {
        driverInfo = _tr('Driver stopped');
      }

      markers.add(
        Marker(
          markerId: const MarkerId('driver'),
          position: _driverLocation!,
          rotation: _driverHeading ?? 0, // Rotate marker based on heading
          anchor: const Offset(0.5, 0.5), // Center the rotation
          infoWindow: InfoWindow(
            title: AppStrings.translate(context, 'Driver Location'),
            snippet: driverInfo,
          ),
          icon: driverIcon,
          flat:
              _driverHeading !=
              null, // Make marker flat (rotate with map) if heading available
          zIndex: 2, // Ensure driver marker is above other markers
        ),
      );
    }

    setState(() {
      _markers = markers;
    });

    // Update route if driver is available
    if (_driverLocation != null) {
      await _updateRoute();
    }

    // Ensure camera shows all markers, especially when driver location first appears
    if (_mapController != null && markers.isNotEmpty) {
      // If we have driver location and it's the first time, update camera to show everything
      if (_driverLocation != null && _lastCameraUpdate == null) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && _mapController != null) {
            _updateCameraPosition();
          }
        });
      }
    }
  }

  Future<void> _updateRoute() async {
    if (_driverLocation == null) return;

    final polylines = <Polyline>{};

    try {
      // Determine which route to show based on order status
      final orderStatus = _order?.status;

      if (orderStatus == OrderStatus.ready ||
          orderStatus == OrderStatus.preparing ||
          (orderStatus == OrderStatus.confirmed &&
              _restaurantLocation != null)) {
        // Driver is going to restaurant (or at restaurant)
        if (_restaurantLocation != null) {
          try {
            final points = await DirectionsService.getRoute(
              startLat: _driverLocation!.latitude,
              startLng: _driverLocation!.longitude,
              endLat: _restaurantLocation!.latitude,
              endLng: _restaurantLocation!.longitude,
              mode: 'driving',
            );

            if (points.isNotEmpty) {
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_restaurant'),
                  points: points,
                  color: SnakoColors.harissa,
                  width: 5,
                  geodesic: true,
                ),
              );
            } else {
              // Fallback: straight line
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_restaurant_fallback'),
                  points: [_driverLocation!, _restaurantLocation!],
                  color: SnakoColors.harissa,
                  width: 5,
                  patterns: [PatternItem.dash(30), PatternItem.gap(10)],
                ),
              );
            }
          } catch (e) {
            print('Error getting route to restaurant: $e');
            if (_restaurantLocation != null) {
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_restaurant_fallback'),
                  points: [_driverLocation!, _restaurantLocation!],
                  color: SnakoColors.harissa,
                  width: 5,
                  patterns: [PatternItem.dash(30), PatternItem.gap(10)],
                ),
              );
            }
          }
        }
      }

      // If order is picked up or being delivered, show route to customer
      if (orderStatus == OrderStatus.pickedUp ||
          orderStatus == OrderStatus.pickedup ||
          (orderStatus == OrderStatus.ready && _customerLocation != null)) {
        if (_customerLocation != null) {
          try {
            final points = await DirectionsService.getRoute(
              startLat: _driverLocation!.latitude,
              startLng: _driverLocation!.longitude,
              endLat: _customerLocation!.latitude,
              endLng: _customerLocation!.longitude,
              mode: 'driving',
            );

            if (points.isNotEmpty) {
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_customer'),
                  points: points,
                  color: SnakoColors.mintTea,
                  width: 5,
                  geodesic: true,
                ),
              );
            } else {
              // Fallback: straight line
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_customer_fallback'),
                  points: [_driverLocation!, _customerLocation!],
                  color: SnakoColors.mintTea,
                  width: 5,
                  patterns: [PatternItem.dash(30), PatternItem.gap(10)],
                ),
              );
            }
          } catch (e) {
            print('Error getting route to customer: $e');
            if (_customerLocation != null) {
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('route_to_customer_fallback'),
                  points: [_driverLocation!, _customerLocation!],
                  color: SnakoColors.mintTea,
                  width: 5,
                  patterns: [PatternItem.dash(30), PatternItem.gap(10)],
                ),
              );
            }
          }
        }
      }

      // Also show route from restaurant to customer for reference
      if (_restaurantLocation != null && _customerLocation != null) {
        try {
          final points = await DirectionsService.getRoute(
            startLat: _restaurantLocation!.latitude,
            startLng: _restaurantLocation!.longitude,
            endLat: _customerLocation!.latitude,
            endLng: _customerLocation!.longitude,
            mode: 'driving',
          );

          if (points.isNotEmpty) {
            polylines.add(
              Polyline(
                polylineId: const PolylineId('route_restaurant_to_customer'),
                points: points,
                color: Colors.grey.withOpacity(0.3),
                width: 3,
                geodesic: true,
                patterns: [PatternItem.dash(20), PatternItem.gap(10)],
              ),
            );
          }
        } catch (e) {
          print('Error getting route from restaurant to customer: $e');
        }
      }

      if (mounted) {
        setState(() {
          _polylines = polylines;
        });
      }
    } catch (e) {
      print('Error updating routes: $e');
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    print('[LiveTracking] Map controller created - 3D tracking ready!');

    // Initial camera positioning with 3D view - wait a bit for locations to load
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && _mapController != null) {
        // If driver location is available, use 3D following
        if (_driverLocation != null &&
            _driverSpeed != null &&
            _driverSpeed! > 1.0) {
          _updateCameraToFollowDriver();
        } else {
          _updateCameraPosition();
        }
        // Also update markers to ensure they're visible
        _updateMarkersAndRoute();
      }
    });
  }

  /// Get direction string from heading (0-360 degrees)
  String _getDirectionFromHeading(double heading) {
    // Convert heading to cardinal/ordinal direction
    final directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final index = ((heading + 22.5) / 45.0).floor() % 8;
    return directions[index];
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
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(_tr('Live Tracking'))),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 64, color: SnakoColors.harissa),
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
                child: Text(_tr('Retry')),
              ),
            ],
          ),
        ),
      );
    }

    // Delivered or cancelled (also while watching): its history, no map.
    if (_order != null && isOrderFinished(_order!)) {
      return Scaffold(
        appBar: AppBar(title: Text(_tr('Order details'))),
        body: FinishedOrderView(order: _order!),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_tr('Live Tracking')),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            // Go back naturally to previous screen
            Navigator.of(context).pop();
          },
        ),
        actions: [
          // Delivery code for the driver to scan on arrival.
          if (_order != null &&
              _order!.status != OrderStatus.delivered &&
              _order!.status != OrderStatus.cancelled)
            IconButton(
              icon: const Icon(Icons.qr_code_2),
              tooltip: _tr('Show my delivery code'),
              onPressed:
                  () => HandoverCodeSheet.show(
                    context,
                    orderId: _order!.id,
                    stage: HandoverStage.delivery,
                  ),
            ),
          // Toggle 3D mode
          IconButton(
            icon: Icon(
              _is3DMode ? Icons.view_in_ar : Icons.map,
              color: _is3DMode ? SnakoColors.harissa : Colors.grey,
            ),
            tooltip: _is3DMode ? '3D View ON' : '3D View OFF',
            onPressed: () {
              setState(() {
                _is3DMode = !_is3DMode;
              });
              if (_driverLocation != null) {
                _updateCameraToFollowDriver();
              }
            },
          ),
          // Toggle auto-follow driver
          IconButton(
            icon: Icon(
              _autoFollowDriver ? Icons.my_location : Icons.location_searching,
              color: _autoFollowDriver ? SnakoColors.harissa : Colors.grey,
            ),
            tooltip: _autoFollowDriver ? 'Auto-follow ON' : 'Auto-follow OFF',
            onPressed: () {
              setState(() {
                _autoFollowDriver = !_autoFollowDriver;
              });
              if (_autoFollowDriver && _driverLocation != null) {
                _updateCameraToFollowDriver();
              }
            },
          ),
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
          // Real Google Maps Widget (google_maps_flutter) - Full interactive map like Bolt/Uber
          // This uses the actual Google Maps SDK, streaming real-time driver location from Firestore
          // Users can pan, zoom, tilt, and rotate the map without leaving the app
          GoogleMap(
            key: ValueKey(
              'live_tracking_${_driverLocation?.latitude}_${_driverLocation?.longitude}',
            ),
            onMapCreated: _onMapCreated,
            onCameraMoveStarted: () {
              // User is manually moving the map - disable auto-follow temporarily
              if (_autoFollowDriver) {
                setState(() {
                  _autoFollowDriver = false;
                });
              }
            },
            initialCameraPosition: CameraPosition(
              // Use driver location if available, otherwise customer, otherwise default
              target:
                  _driverLocation ??
                  _customerLocation ??
                  _restaurantLocation ??
                  const LatLng(36.7538, 3.0588), // Default: Algiers, Algeria
              zoom:
                  _driverLocation != null
                      ? 16
                      : (_customerLocation != null ? 15 : 13),
            ),
            markers:
                _markers, // Real-time driver marker that moves as driver moves
            polylines: _polylines, // Real-time route polylines
            myLocationEnabled: true, // Shows blue dot for customer location
            myLocationButtonEnabled: true,
            mapType: MapType.normal, // Real Google Maps tiles
            compassEnabled: true,
            zoomControlsEnabled: true,
            trafficEnabled: true, // Real-time traffic data
            zoomGesturesEnabled: true, // Pinch to zoom
            scrollGesturesEnabled: true, // Pan/drag map
            tiltGesturesEnabled: true, // Two-finger tilt for 3D view
            rotateGesturesEnabled: true, // Two-finger rotate
            mapToolbarEnabled: false,
            liteModeEnabled:
                false, // CRITICAL: Full interactive map, not lite mode
            buildingsEnabled: true, // Enable 3D buildings (classic map feature)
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
                        Icon(Icons.local_shipping, color: _getStatusColor()),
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
                        AppStrings.format(
                          context,
                          'Order #{id}',
                          values: {'id': _order!.id.substring(0, 8)},
                        ),
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                      if (_order!.driverId != null &&
                          _driverLocation == null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_searching,
                              size: 16,
                              color: SnakoColors.harissa,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppStrings.translate(
                                context,
                                'Waiting for driver location...',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.primary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ] else if (_driverLocation != null &&
                          _customerLocation != null) ...[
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
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.drive_eta,
                                        size: 16,
                                        color: Colors.grey[600],
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${info['duration']} away',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Icon(
                                        Icons.straighten,
                                        size: 16,
                                        color: Colors.grey[600],
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        info['distance'] as String,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_driverSpeed != null &&
                                      _driverSpeed! > 0) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.speed,
                                          size: 14,
                                          color: SnakoColors.harissa,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          AppStrings.format(
                                            context,
                                            'Speed: {speed} km/h',
                                            values: {
                                              'speed': (_driverSpeed! * 3.6)
                                                  .toStringAsFixed(0),
                                            },
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color:
                                                Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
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
                    Text(
                      AppStrings.translate(context, 'Order Details'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_order != null) ...[
                      const SizedBox(height: 8),
                      _buildDetailRow('Items', '${_order!.items.length}'),
                      _buildDetailRow(
                        'Total',
                        Formatters.formatPrice(_order!.totalAmount),
                      ),
                      _buildDetailRow(
                        'Restaurant',
                        _order!.restaurantName ?? 'Unknown',
                      ),
                      if (_order!.deliveryAddress.isNotEmpty)
                        _buildDetailRow(
                          'Delivery Address',
                          _order!.deliveryAddress,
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
