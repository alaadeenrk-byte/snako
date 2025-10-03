import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../providers/order_provider.dart';

class AssignDriverScreen extends StatefulWidget {
  final String orderId;
  
  const AssignDriverScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<AssignDriverScreen> createState() => _AssignDriverScreenState();
}

class _AssignDriverScreenState extends State<AssignDriverScreen> {
  List<Driver> _availableDrivers = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAvailableDrivers();
  }

  Future<void> _loadAvailableDrivers() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
      final drivers = await orderProvider.getAvailableDrivers();
      
      setState(() {
        _availableDrivers = drivers;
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
            content: Text('Driver ${driver.name} assigned to order'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to assign driver: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assign Driver'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Error loading drivers',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(color: Colors.red[600]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadAvailableDrivers,
                        child: const Text('Retry'),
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
                            'No drivers available',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'There are no available drivers at the moment.',
                            style: TextStyle(color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loadAvailableDrivers,
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _availableDrivers.length,
                      itemBuilder: (context, index) {
                        final driver = _availableDrivers[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context).primaryColor,
                              child: Text(
                                driver.name.isNotEmpty ? driver.name[0].toUpperCase() : 'D',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              driver.name,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Phone: ${driver.phone}'),
                                Text('Vehicle: ${driver.vehicleType}'),
                                if (driver.currentLocation != null)
                                  Text(
                                    'Distance: ${_calculateDistance(driver.currentLocation!)} km',
                                    style: TextStyle(
                                      color: Theme.of(context).primaryColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                              ],
                            ),
                            trailing: ElevatedButton(
                              onPressed: () => _assignDriver(driver),
                              child: const Text('Assign'),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }

  String _calculateDistance(GeoPoint driverLocation) {
    // Simple distance calculation using Haversine formula
    // Restaurant location (Budapest city center)
    const double restaurantLat = 47.4979;
    const double restaurantLng = 19.0402;
    
    const double earthRadius = 6371; // Earth's radius in kilometers
    
    double lat1Rad = restaurantLat * (3.14159265359 / 180);
    double lat2Rad = driverLocation.latitude * (3.14159265359 / 180);
    double deltaLat = (driverLocation.latitude - restaurantLat) * (3.14159265359 / 180);
    double deltaLng = (driverLocation.longitude - restaurantLng) * (3.14159265359 / 180);
    
    double a = sin(deltaLat / 2) * sin(deltaLat / 2) +
        cos(lat1Rad) * cos(lat2Rad) *
        sin(deltaLng / 2) * sin(deltaLng / 2);
    double c = 2 * asin(sqrt(a));
    
    double distance = earthRadius * c;
    
    return distance.toStringAsFixed(1);
  }
}
