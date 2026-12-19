import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/order_provider.dart';
import '../../widgets/delivery_info.dart';
import '../../widgets/nearby_drivers_button.dart';

class AssignDriverScreen extends StatefulWidget {
  final String orderId;

  const AssignDriverScreen({super.key, required this.orderId});

  @override
  State<AssignDriverScreen> createState() => _AssignDriverScreenState();
}

class _AssignDriverScreenState extends State<AssignDriverScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

  List<Driver> _availableDrivers = [];
  List<double> _driverDistances = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// A multi-store order that is not the first store's is only accepted.
  Future<void> _start() async {
    if (await acceptGroupFollower(context, widget.orderId)) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    await _loadAvailableDrivers();
  }

  Future<void> _loadAvailableDrivers() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      // Get order to find restaurant location
      GeoPoint? restaurantLocation;
      try {
        final orderDoc =
            await FirebaseFirestore.instance
                .collection('orders')
                .doc(widget.orderId)
                .get();

        if (orderDoc.exists) {
          final orderData = orderDoc.data();
          final restaurantId = orderData?['restaurantId'] as String?;

          if (restaurantId != null) {
            final restaurantDoc =
                await FirebaseFirestore.instance
                    .collection('restaurants')
                    .doc(restaurantId)
                    .get();

            if (restaurantDoc.exists) {
              final restaurantData = restaurantDoc.data();
              restaurantLocation = restaurantData?['location'] as GeoPoint?;
            }
          }
        }
      } catch (e) {
        print('Error fetching restaurant location: $e');
      }

      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
      final drivers = await orderProvider.getAvailableDrivers();

      // Calculate distances and sort drivers by distance (closest first)
      final driversWithDistance = <MapEntry<Driver, double>>[];

      print(
        '[AssignDriverScreen] Restaurant location: ${restaurantLocation?.latitude}, ${restaurantLocation?.longitude}',
      );

      for (final driver in drivers) {
        if (driver.currentLocation != null && restaurantLocation != null) {
          final driverLat = driver.currentLocation!.latitude;
          final driverLng = driver.currentLocation!.longitude;

          // A driver outside Algeria has a wrong or test location.
          final isOutsideAlgeria =
              !MapsConfig.isInAlgeria(driverLat, driverLng);

          if (isOutsideAlgeria) {
            print(
              '[AssignDriverScreen] ERROR: REJECTING: Driver ${driver.name} location is outside Algeria ($driverLat, $driverLng)',
            );
            driversWithDistance.add(MapEntry(driver, 999999.0));
            continue;
          }

          print(
            '[AssignDriverScreen] Driver ${driver.name}: $driverLat, $driverLng',
          );

          final distance =
              Geolocator.distanceBetween(
                restaurantLocation.latitude,
                restaurantLocation.longitude,
                driverLat,
                driverLng,
              ) /
              1000; // Convert to kilometers

          print(
            '[AssignDriverScreen] Distance: ${distance.toStringAsFixed(2)} km',
          );

          // CRITICAL: If distance is more than 30km, reject it
          if (distance > 30) {
            print(
              '[AssignDriverScreen] ERROR: REJECTING: Distance ${distance.toStringAsFixed(2)} km is too large!',
            );
            driversWithDistance.add(MapEntry(driver, 999999.0));
            continue;
          }

          driversWithDistance.add(MapEntry(driver, distance));
        } else {
          print('[AssignDriverScreen] Driver ${driver.name}: No location data');
          // If no location data, assign a very large distance so they appear last
          driversWithDistance.add(MapEntry(driver, 999999.0));
        }
      }

      // Sort by distance (closest first)
      driversWithDistance.sort((a, b) => a.value.compareTo(b.value));

      // Extract sorted drivers and distances
      final sortedDrivers = driversWithDistance.map((e) => e.key).toList();
      final sortedDistances = driversWithDistance.map((e) => e.value).toList();

      setState(() {
        _availableDrivers = sortedDrivers;
        _driverDistances = sortedDistances;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _assignDriver(Driver driver) async {
    try {
      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
      await orderProvider.assignDriverToOrder(widget.orderId, driver.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Driver {name} assigned to order',
                values: {'name': driver.name},
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to assign driver: {error}',
                values: {'error': e.toString()},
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
    return Scaffold(
      appBar: AppBar(title: Text(_tr('Assign Driver')), centerTitle: true),
      body: Column(
        children: [
          // No favourite driver: offer the order to everyone nearby.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _tr(
                        'No favourite driver? Send it to everyone nearby: the first to accept takes it.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    NearbyDriversButton(
                      orderId: widget.orderId,
                      filled: true,
                      onSent: (_) {
                        if (mounted) Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: _driversBody()),
        ],
      ),
    );
  }

  Widget _driversBody() {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: SnakoColors.harissa),
              const SizedBox(height: 16),
              Text(
                _tr('Error loading drivers'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadAvailableDrivers,
                child: Text(_tr('Retry')),
              ),
            ],
          ),
        )
        : _availableDrivers.isEmpty
        ? Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.directions_car_outlined,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                _tr('No drivers available'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                _tr('There are no available drivers at the moment.'),
                style: TextStyle(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadAvailableDrivers,
                child: Text(_tr('Refresh')),
              ),
            ],
          ),
        )
        : ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _availableDrivers.length,
          itemBuilder: (context, index) {
            final driver = _availableDrivers[index];
            final distance =
                index < _driverDistances.length
                    ? _driverDistances[index]
                    : null;
            final isClosest =
                index == 0 && distance != null && distance < 999999.0;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: isClosest ? SnakoColors.mintTea.withOpacity(0.05) : null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side:
                    isClosest
                        ? const BorderSide(color: SnakoColors.mintTea, width: 2)
                        : BorderSide.none,
              ),
              elevation: isClosest ? 4 : 2,
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Stack(
                  children: [
                    CircleAvatar(
                      backgroundColor: Theme.of(context).primaryColor,
                      radius: 24,
                      child: Text(
                        driver.name.isNotEmpty
                            ? driver.name[0].toUpperCase()
                            : _tr('D'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    if (isClosest)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: SnakoColors.mintTea,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.star,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                  ],
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        driver.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (isClosest)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SnakoColors.mintTea,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _tr('CLOSEST'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      AppStrings.format(
                        context,
                        'Phone: {phone}',
                        values: {'phone': driver.phone},
                      ),
                    ),
                    Text(
                      AppStrings.format(
                        context,
                        'Vehicle: {vehicle}',
                        values: {'vehicle': driver.vehicleType},
                      ),
                    ),
                  ],
                ),
                trailing: ElevatedButton(
                  onPressed: () => _assignDriver(driver),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isClosest
                            ? SnakoColors.mintTea
                            : Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(_tr(isClosest ? 'ASSIGN' : 'Select')),
                ),
              ),
            );
          },
        );
  }
}
