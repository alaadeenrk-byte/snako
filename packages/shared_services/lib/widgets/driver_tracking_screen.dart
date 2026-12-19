import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_utils/shared_utils.dart';

import '../services/directions_service.dart';

/// Live map of an order's driver, for the store (and anyone else on the
/// order): driver, store and customer pins, the road route to the driver's
/// next stop, and the time to get there.
class DriverTrackingScreen extends StatefulWidget {
  final String orderId;

  const DriverTrackingScreen({super.key, required this.orderId});

  static Future<void> open(BuildContext context, String orderId) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DriverTrackingScreen(orderId: orderId)),
    );
  }

  @override
  State<DriverTrackingScreen> createState() => _DriverTrackingScreenState();
}

class _DriverTrackingScreenState extends State<DriverTrackingScreen> {
  final _firestore = FirebaseFirestore.instance;
  StreamSubscription? _orderSubscription;
  StreamSubscription? _driverSubscription;
  GoogleMapController? _map;

  String? _driverId;
  String _status = '';
  LatLng? _driver;
  LatLng? _store;
  LatLng? _customer;
  DateTime? _lastSeen;
  List<LatLng> _route = const [];
  String? _eta;
  String? _error;
  DateTime _lastRouteAt = DateTime(2000);

  bool get _headingToCustomer => _status == 'pickedUp';

  @override
  void initState() {
    super.initState();
    _orderSubscription = _firestore
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .listen(_onOrder, onError: (_) => _fail());
  }

  void _fail() {
    if (!mounted) return;
    setState(
      () =>
          _error = AppStrings.translate(
            context,
            'Live location is not available for this order.',
          ),
    );
  }

  Future<void> _onOrder(DocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data();
    if (data == null) return;
    final delivery = data['deliveryLocation'];
    final driverId = data['driverId'] as String?;
    setState(() {
      _status = data['status'] as String? ?? '';
      if (delivery is GeoPoint) {
        _customer = LatLng(delivery.latitude, delivery.longitude);
      }
    });

    if (_store == null) {
      final restaurant =
          await _firestore
              .collection('restaurants')
              .doc(data['restaurantId'] as String?)
              .get();
      final location = restaurant.data()?['location'];
      // A placeholder position outside Algeria would send the route abroad.
      if (location is GeoPoint &&
          MapsConfig.isInAlgeria(location.latitude, location.longitude) &&
          mounted) {
        setState(() => _store = LatLng(location.latitude, location.longitude));
      }
    }

    if (driverId != _driverId) {
      _driverId = driverId;
      await _driverSubscription?.cancel();
      if (driverId != null) {
        _driverSubscription = _firestore
            .collection('driver_locations')
            .doc(driverId)
            .snapshots()
            .listen(_onDriver, onError: (_) => _fail());
      }
    }
    _updateRoute(force: true);
  }

  void _onDriver(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final lat = (data?['latitude'] as num?)?.toDouble();
    final lng = (data?['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return;
    setState(() {
      _driver = LatLng(lat, lng);
      _lastSeen = (data?['timestamp'] as Timestamp?)?.toDate();
      _error = null;
    });
    _map?.animateCamera(CameraUpdate.newLatLng(_driver!));
    _updateRoute();
  }

  /// Re-draws the route at most every 30 seconds to limit Google calls.
  Future<void> _updateRoute({bool force = false}) async {
    final from = _driver;
    final to = _headingToCustomer ? _customer : _store;
    if (from == null || to == null) return;
    if (!force &&
        DateTime.now().difference(_lastRouteAt) < const Duration(seconds: 30)) {
      return;
    }
    _lastRouteAt = DateTime.now();
    final points = await DirectionsService.getRoute(
      startLat: from.latitude,
      startLng: from.longitude,
      endLat: to.latitude,
      endLng: to.longitude,
    );
    final info = await DirectionsService.getRouteInfo(
      startLat: from.latitude,
      startLng: from.longitude,
      endLat: to.latitude,
      endLng: to.longitude,
    );
    if (!mounted) return;
    setState(() {
      _route = points.isEmpty ? [from, to] : points;
      _eta = info == null ? null : '${info['duration']} · ${info['distance']}';
    });
  }

  @override
  void dispose() {
    _orderSubscription?.cancel();
    _driverSubscription?.cancel();
    super.dispose();
  }

  String _statusText(BuildContext context) {
    final text = switch (_status) {
      'pickedUp' => 'On the way to the customer',
      'delivered' => 'Delivered',
      'cancelled' => 'Cancelled',
      _ => 'On the way to the store',
    };
    return AppStrings.translate(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final center =
        _driver ??
        _store ??
        _customer ??
        const LatLng(MapsConfig.defaultLatitude, MapsConfig.defaultLongitude);
    final seconds =
        _lastSeen == null
            ? null
            : DateTime.now().difference(_lastSeen!).inSeconds;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Track driver')),
      ),
      body: Column(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: center, zoom: 14),
              onMapCreated: (controller) => _map = controller,
              markers: {
                if (_driver != null)
                  Marker(
                    markerId: const MarkerId('driver'),
                    position: _driver!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueAzure,
                    ),
                    infoWindow: InfoWindow(
                      title: AppStrings.translate(context, 'Driver'),
                    ),
                  ),
                if (_store != null)
                  Marker(
                    markerId: const MarkerId('store'),
                    position: _store!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueOrange,
                    ),
                    infoWindow: InfoWindow(
                      title: AppStrings.translate(context, 'Store'),
                    ),
                  ),
                if (_customer != null)
                  Marker(
                    markerId: const MarkerId('customer'),
                    position: _customer!,
                    infoWindow: InfoWindow(
                      title: AppStrings.translate(context, 'Customer'),
                    ),
                  ),
              },
              polylines: {
                if (_route.length > 1)
                  Polyline(
                    polylineId: const PolylineId('route'),
                    points: _route,
                    color: const Color(0xFFD9341C),
                    width: 5,
                  ),
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _statusText(context),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    )
                  else if (_driver == null)
                    Text(
                      AppStrings.translate(
                        context,
                        'Waiting for the driver\'s location...',
                      ),
                    )
                  else ...[
                    if (_eta != null &&
                        _status != 'delivered' &&
                        _status != 'cancelled')
                      Text(
                        AppStrings.format(
                          context,
                          'Arrives in {eta}',
                          values: {'eta': _eta!},
                        ),
                      ),
                    if (seconds != null)
                      Text(
                        seconds < 60
                            ? AppStrings.translate(context, 'Updated just now')
                            : AppStrings.format(
                              context,
                              'Updated {minutes} min ago',
                              values: {'minutes': '${seconds ~/ 60}'},
                            ),
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
