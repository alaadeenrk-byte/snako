import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart'
    show
        HandoverCodeSheet,
        HandoverStage,
        LocationTrackingService,
        RateOrderButton,
        RatingBadge,
        RatingRole,
        RatingTarget;
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/auth_provider.dart';

/// "My orders" tab: the customer follows each order from the moment it is
/// placed until it is delivered: progress, details, the driver, and a live
/// map with the driver moving on it.
class MyOrdersTab extends StatelessWidget {
  const MyOrdersTab({super.key});

  static bool isActive(Order order) =>
      order.status != OrderStatus.delivered &&
      order.status != OrderStatus.cancelled;

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(
        // A main tab: nothing to go back to.
        automaticallyImplyLeading: false,
        title: Text(tr('My orders')),
        centerTitle: true,
      ),
      body:
          user == null
              ? EmptyStateWidget(
                title: tr('Sign in to follow your orders'),
                message: tr('Your orders and their delivery appear here.'),
                icon: Icons.receipt_long,
              )
              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream:
                    FirebaseFirestore.instance
                        .collection('orders')
                        .where('customerId', isEqualTo: user.id)
                        .orderBy('createdAt', descending: true)
                        .limit(30)
                        .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('Could not load your orders. Pull to try again.'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final orders = <Order>[];
                  for (final doc in snapshot.data!.docs) {
                    try {
                      final order = Order.fromFirestore(doc);
                      if (order.specialInstructions?.contains(
                            '[DELETED BY CUSTOMER]',
                          ) ??
                          false) {
                        continue;
                      }
                      orders.add(order);
                    } catch (_) {}
                  }
                  final active = orders.where(isActive).toList();
                  final past = orders.where((o) => !isActive(o)).toList();
                  if (orders.isEmpty) {
                    return EmptyStateWidget(
                      title: tr('No orders yet'),
                      message: tr(
                        'Your orders and their delivery appear here.',
                      ),
                      icon: Icons.receipt_long,
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (active.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            tr('No order on the way right now.'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final order in active)
                        _ActiveOrderCard(key: ValueKey(order.id), order: order),
                      if (past.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                          child: Text(
                            tr('Past orders'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        for (final order in past.take(10))
                          Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                ListTile(
                              leading: Icon(
                                order.status == OrderStatus.delivered
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color:
                                    order.status == OrderStatus.delivered
                                        ? SnakoColors.mintTea
                                        : SnakoColors.harissa,
                              ),
                              title: Text(order.restaurantName ?? ''),
                              subtitle: Text(
                                '${AppStrings.relativeTime(context, order.createdAt)} · '
                                '${Formatters.formatPrice(order.totalAmount)}',
                              ),
                              trailing: Text(
                                tr(_statusLabel(order.status)),
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap:
                                  () => Navigator.of(context).pushNamed(
                                    '/order-tracking',
                                    arguments: {'orderId': order.id},
                                  ),
                                ),
                                // Rate the store (food) and the driver.
                                if (order.status == OrderStatus.delivered)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      0,
                                      12,
                                      10,
                                    ),
                                    child: RateOrderButton(
                                      order: order,
                                      from: RatingRole.customer,
                                      targets: [
                                        RatingTarget(
                                          RatingRole.store,
                                          order.restaurantName ?? '',
                                        ),
                                        if (order.driverId != null)
                                          RatingTarget(
                                            RatingRole.driver,
                                            tr('Your driver'),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
    );
  }
}

String _statusLabel(OrderStatus status) => switch (status) {
  OrderStatus.pending => 'Waiting for the store',
  OrderStatus.confirmed => 'Accepted by the store',
  OrderStatus.preparing => 'Being prepared',
  OrderStatus.ready => 'Ready, waiting for the driver',
  OrderStatus.pickedUp || OrderStatus.pickedup => 'On the way to you',
  OrderStatus.delivered => 'Delivered',
  OrderStatus.cancelled => 'Cancelled',
};

/// 0 placed, 1 accepted, 2 preparing/ready, 3 on the way, 4 delivered.
int _step(OrderStatus status) => switch (status) {
  OrderStatus.pending => 0,
  OrderStatus.confirmed => 1,
  OrderStatus.preparing || OrderStatus.ready => 2,
  OrderStatus.pickedUp || OrderStatus.pickedup => 3,
  OrderStatus.delivered => 4,
  OrderStatus.cancelled => 0,
};

class _ActiveOrderCard extends StatefulWidget {
  const _ActiveOrderCard({super.key, required this.order});

  final Order order;

  @override
  State<_ActiveOrderCard> createState() => _ActiveOrderCardState();
}

class _ActiveOrderCardState extends State<_ActiveOrderCard> {
  String _tr(String text) => AppStrings.translate(context, text);

  StreamSubscription<Map<String, dynamic>?>? _driverSub;
  String? _trackedDriver;
  LatLng? _driver;
  LatLng? _store;
  String? _driverName;
  String? _driverPhone;
  String? _vehicle;
  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    _loadStore();
    _follow();
  }

  @override
  void didUpdateWidget(covariant _ActiveOrderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  @override
  void dispose() {
    _driverSub?.cancel();
    super.dispose();
  }

  Future<void> _loadStore() async {
    try {
      final store =
          await FirebaseFirestore.instance
              .collection('restaurants')
              .doc(widget.order.restaurantId)
              .get();
      final location = store.data()?['location'];
      if (location is GeoPoint && mounted) {
        setState(() => _store = LatLng(location.latitude, location.longitude));
        _fit();
      }
    } catch (_) {}
  }

  /// Starts following the driver once one has the order.
  void _follow() {
    final driverId = widget.order.driverId;
    if (driverId == null || driverId == _trackedDriver) return;
    _trackedDriver = driverId;
    _driverSub?.cancel();
    FirebaseFirestore.instance.collection('drivers').doc(driverId).get().then((
      doc,
    ) {
      final data = doc.data();
      if (data == null || !mounted) return;
      setState(() {
        _driverName = data['name'] as String?;
        _driverPhone = data['phone'] as String?;
        _vehicle = data['vehicleType'] as String?;
      });
    }, onError: (_) {});
    _driverSub = LocationTrackingService.streamDriverLocation(driverId).listen((
      data,
    ) {
      final lat = (data?['latitude'] as num?)?.toDouble();
      final lng = (data?['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null || !mounted) return;
      setState(() => _driver = LatLng(lat, lng));
      _fit();
    }, onError: (_) {});
  }

  LatLng get _home => LatLng(
    widget.order.deliveryLocation.latitude,
    widget.order.deliveryLocation.longitude,
  );

  bool get _onTheWay =>
      widget.order.status == OrderStatus.pickedUp ||
      widget.order.status == OrderStatus.pickedup;

  /// Keeps the driver and where they are heading on screen.
  void _fit() {
    final map = _map;
    if (map == null) return;
    final points = [
      if (_driver != null) _driver!,
      if (_onTheWay || _store == null) _home else _store!,
      if (_driver == null) _home,
    ];
    final south = points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b);
    final north = points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b);
    final west = points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b);
    final east = points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b);
    map.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south - .002, west - .002),
          northeast: LatLng(north + .002, east + .002),
        ),
        40,
      ),
    );
  }

  String? _distanceText() {
    final driver = _driver;
    if (driver == null) return null;
    final target = _onTheWay ? _home : _store;
    if (target == null) return null;
    final meters = LocationTrackingService.calculateDistance(
      driver.latitude,
      driver.longitude,
      target.latitude,
      target.longitude,
    );
    // City riding, about 25 km/h.
    final minutes = (meters / 1000 / 25 * 60).ceil().clamp(1, 999);
    final distance =
        meters < 1000
            ? '${meters.round()} m'
            : '${(meters / 1000).toStringAsFixed(1)} km';
    return AppStrings.format(
      context,
      _onTheWay
          ? 'Driver: {min} min away · {distance}'
          : 'Driver to the store: {min} min · {distance}',
      values: {'min': '$minutes', 'distance': distance},
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final theme = Theme.of(context);
    final step = _step(order.status);
    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('home'),
        position: _home,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(title: _tr('You')),
      ),
      if (_store != null)
        Marker(
          markerId: const MarkerId('store'),
          position: _store!,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          infoWindow: InfoWindow(title: order.restaurantName),
        ),
      if (_driver != null)
        Marker(
          markerId: const MarkerId('driver'),
          position: _driver!,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(title: _driverName ?? _tr('Driver')),
        ),
    };
    final distance = _distanceText();
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    order.restaurantName ?? _tr('Your order'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '#${order.id.substring(0, 8)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              _tr(_statusLabel(order.status)),
              style: theme.textTheme.titleSmall?.copyWith(
                color: SnakoColors.mintTea,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // Time left, from the road and the driver's position (Snako
          // server, refreshed every minute); the same in all three apps.
          if (order.etaMinutesNow != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Text(
                [
                  AppStrings.format(
                    context,
                    'Arrives in about {minutes} min',
                    values: {'minutes': '${order.etaMinutesNow}'},
                  ),
                  if (order.distanceKm != null)
                    '${order.distanceKm!.toStringAsFixed(1)} ${_tr('km by road')}',
                  if (order.isGroupDelivery)
                    _tr('one driver for all your stores'),
                ].join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          // Progress: placed, accepted, preparing, on the way, delivered.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                for (var i = 0; i < 5; i++) ...[
                  Icon(
                    const [
                      Icons.receipt_long,
                      Icons.thumb_up_alt,
                      Icons.restaurant,
                      Icons.delivery_dining,
                      Icons.home,
                    ][i],
                    size: 22,
                    color: i <= step ? SnakoColors.mintTea : Colors.grey,
                  ),
                  if (i < 4)
                    Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        color: i < step ? SnakoColors.mintTea : Colors.grey,
                      ),
                    ),
                ],
              ],
            ),
          ),
          // Live map: the driver moves on it as soon as one has the order.
          SizedBox(
            height: 220,
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _home,
                    zoom: 14,
                  ),
                  markers: markers,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  mapToolbarEnabled: false,
                  onMapCreated: (controller) {
                    _map = controller;
                    _fit();
                  },
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: _MapNote(
                    order.driverId == null
                        ? _tr(
                          'The map shows your driver as soon as one takes the order.',
                        )
                        : distance ?? _tr('Waiting for the driver location...'),
                  ),
                ),
              ],
            ),
          ),
          if (order.driverId != null)
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.delivery_dining)),
              title: Row(
                children: [
                  Flexible(child: Text(_driverName ?? _tr('Your driver'))),
                  const SizedBox(width: 8),
                  RatingBadge(
                    role: RatingRole.driver,
                    targetId: order.driverId!,
                  ),
                ],
              ),
              subtitle: Text(
                [
                  if (_vehicle != null) _tr(vehicleTypeLabel(_vehicle!)),
                  if (_driverPhone != null) _driverPhone!,
                ].join(' · '),
              ),
              trailing:
                  _driverPhone == null
                      ? null
                      : IconButton.filled(
                        tooltip: _tr('Call the driver'),
                        icon: const Icon(Icons.call),
                        onPressed:
                            () => launchUrl(
                              Uri(scheme: 'tel', path: _driverPhone),
                              mode: LaunchMode.externalApplication,
                            ),
                      ),
            ),
          // Details: what was ordered and where it goes.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.quantity} × ${item.name}'
                            '${item.customizations.isEmpty ? '' : ' (${item.customizations.join(', ')})'}',
                          ),
                        ),
                        Text(
                          Formatters.formatPrice(item.price * item.quantity),
                        ),
                      ],
                    ),
                  ),
                const Divider(),
                Row(
                  children: [
                    Expanded(child: Text(_tr('Delivery Fee'))),
                    Text(Formatters.formatPrice(order.deliveryFee)),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _tr('Total'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      Formatters.formatPrice(order.totalAmount),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(order.deliveryAddress)),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                if (_onTheWay) ...[
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.qr_code_2),
                      label: Text(_tr('Delivery code')),
                      onPressed:
                          () => HandoverCodeSheet.show(
                            context,
                            orderId: order.id,
                            stage: HandoverStage.delivery,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.fullscreen),
                    label: Text(_tr('Full map')),
                    onPressed:
                        () => Navigator.of(
                          context,
                        ).pushNamed('/live-tracking', arguments: order.id),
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

class _MapNote extends StatelessWidget {
  const _MapNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
