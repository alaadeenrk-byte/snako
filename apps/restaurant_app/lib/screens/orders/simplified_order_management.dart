import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';

class SimplifiedOrderManagement extends StatefulWidget {
  const SimplifiedOrderManagement({super.key});

  @override
  State<SimplifiedOrderManagement> createState() => _SimplifiedOrderManagementState();
}

class _SimplifiedOrderManagementState extends State<SimplifiedOrderManagement> {
  bool _isSelectionMode = false;
  Set<String> _selectedOrders = {};

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _loadOrders() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user != null) {
      context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isSelectionMode ? '${_selectedOrders.length} selected' : 'Customer Orders'),
        centerTitle: true,
        actions: [
          if (_isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _selectedOrders.isNotEmpty ? _showBulkDeleteDialog : null,
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _exitSelectionMode,
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _enterSelectionMode,
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadOrders,
            ),
          ],
        ],
      ),
      body: Consumer2<OrderProvider, AuthProvider>(
        builder: (context, orderProvider, authProvider, child) {
          if (orderProvider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (orderProvider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading orders',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    orderProvider.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    text: 'Retry',
                    onPressed: _loadOrders,
                  ),
                ],
              ),
            );
          }

          // Show ALL orders - unassigned (rejected) orders first, then active assigned orders
          final allOrders = orderProvider.orders;
          print('📋 UI: Total orders in provider: ${allOrders.length}');
          
          final unassignedOrders = allOrders.where((o) => o.driverId == null).toList();
          print('📋 UI: Unassigned orders: ${unassignedOrders.length}');
          
          final assignedActiveOrders = allOrders.where((o) => 
            o.driverId != null && 
            o.status != OrderStatus.pickedUp &&
            o.status != OrderStatus.delivered &&
            o.status != OrderStatus.cancelled
          ).toList();
          
          // Combine: unassigned first (rejected orders), then assigned active orders
          final activeOrders = <Order>[...unassignedOrders, ...assignedActiveOrders];
          print('📋 UI: Active orders to display: ${activeOrders.length}');

          if (activeOrders.isEmpty) {
            return const Center(
              child: EmptyStateWidget(
                title: 'No Active Orders',
                message: 'Active orders (pending, confirmed, preparing, ready) will appear here',
                icon: Icons.shopping_bag_outlined,
              ),
            );
          }
          
          
          // Sort orders by latest first
          final sortedOrders = List<Order>.from(activeOrders)
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return RefreshIndicator(
            onRefresh: () async {
              final authProvider = context.read<AuthProvider>();
              if (authProvider.user != null) {
                // Force refresh by calling loadRestaurantOrders again
                context.read<OrderProvider>().loadRestaurantOrders(authProvider.user!.id);
                await Future.delayed(const Duration(milliseconds: 1000));
              }
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sortedOrders.length,
              itemBuilder: (context, index) {
                final order = sortedOrders[index];
                return _buildOrderCard(order);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    final isSelected = _selectedOrders.contains(order.id);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isSelected ? Colors.blue.withOpacity(0.1) : null,
      child: InkWell(
        onTap: _isSelectionMode ? () => _toggleOrderSelection(order.id) : () => _showOrderDetails(order),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Selection indicator and delete button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_isSelectionMode)
                    Checkbox(
                      value: isSelected,
                      onChanged: (value) => _toggleOrderSelection(order.id),
                    )
                  else
                    const SizedBox(width: 24), // Spacer for alignment
                  
                  if (!_isSelectionMode)
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'delete') {
                          _showDeleteOrderDialog(order);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Delete Order'),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              // Order Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order #${order.id.substring(0, 8)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildStatusChip(order.status),
                ],
              ),
              const SizedBox(height: 12),
              
              // Customer Info
              Row(
                children: [
                  const Icon(Icons.person, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    order.customerName ?? 'Unknown',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.phone, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(order.customerPhone ?? 'N/A'),
                ],
              ),
              const SizedBox(height: 8),
              
              // Order Summary
              Text(
                '${order.items.length} item(s) - ${Formatters.formatHungarianForint(order.total)}',
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 8),
              
              // Delivery Address
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.deliveryAddress,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Show warning if order is unassigned and needs a driver
              if (order.driverId == null && 
                  (order.status == OrderStatus.confirmed || 
                   order.status == OrderStatus.preparing || 
                   order.status == OrderStatus.ready))
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning, color: Colors.orange, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No driver assigned - needs reassignment',
                          style: TextStyle(
                            color: Colors.orange[900],
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              
              // Action Button
              if (order.status == OrderStatus.pending)
                CustomButton(
                  text: 'Assign to Driver',
                  onPressed: () => _assignDriverToOrder(order),
                  backgroundColor: Colors.green,
                  isFullWidth: true,
                )
              else if (order.driverId == null && 
                       (order.status == OrderStatus.confirmed || 
                        order.status == OrderStatus.preparing || 
                        order.status == OrderStatus.ready))
                CustomButton(
                  text: 'Assign Driver (Reassign)',
                  onPressed: () => _assignDriverToOrder(order),
                  backgroundColor: Colors.orange,
                  isFullWidth: true,
                )
              else if (order.status == OrderStatus.ready)
                CustomButton(
                  text: 'Mark as Picked Up',
                  onPressed: () => _markOrderPickedUp(order),
                  backgroundColor: Colors.orange,
                  isFullWidth: true,
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Status: ${order.status.toString().split('.').last.toUpperCase()}',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(OrderStatus status) {
    Color color;
    String label;
    
    switch (status) {
      case OrderStatus.pending:
        color = Colors.orange;
        label = 'NEW';
        break;
      case OrderStatus.confirmed:
        color = Colors.blue;
        label = 'CONFIRMED';
        break;
      case OrderStatus.preparing:
        color = Colors.purple;
        label = 'PREPARING';
        break;
      case OrderStatus.ready:
        color = Colors.green;
        label = 'READY';
        break;
      case OrderStatus.pickedUp:
        color = Colors.indigo;
        label = 'PICKED UP';
        break;
      case OrderStatus.delivered:
        color = Colors.green;
        label = 'DELIVERED';
        break;
      case OrderStatus.cancelled:
        color = Colors.red;
        label = 'CANCELLED';
        break;
      default:
        color = Colors.grey;
        label = status.toString().split('.').last.toUpperCase();
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showOrderDetails(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Order #${order.id.substring(0, 8)}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Customer', order.customerName ?? 'Unknown'),
              _buildDetailRow('Phone', order.customerPhone ?? 'N/A'),
              _buildDetailRow('Email', order.customerEmail ?? 'N/A'),
              _buildDetailRow('Address', order.deliveryAddress),
              _buildDetailRow('Status', order.status.toString().split('.').last),
              if (order.driverId != null) _buildDetailRow('Driver Assigned', 'Yes'),
              _buildDetailRow('Total', Formatters.formatHungarianForint(order.total)),
              const SizedBox(height: 16),
              const Text(
                'Order Items:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...order.items.map((item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('• ${item.name} x${item.quantity} - ${Formatters.formatHungarianForint(item.price)}'),
              )),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (order.status == OrderStatus.pending)
            CustomButton(
              text: 'Find & Assign Driver',
              onPressed: () {
                Navigator.of(context).pop();
                _assignDriverToOrder(order);
              },
              backgroundColor: Colors.green,
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  void _assignDriverToOrder(Order order) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Finding nearest available driver...'),
          ],
        ),
      ),
    );

    try {
      // Get restaurant location
      GeoPoint? restaurantLocation;
      try {
        final restaurantDoc = await FirebaseFirestore.instance
            .collection('restaurants')
            .doc(order.restaurantId)
            .get();
        
        if (restaurantDoc.exists) {
          final restaurantData = restaurantDoc.data();
          restaurantLocation = restaurantData?['location'] as GeoPoint?;
          print('[AssignDriver] Restaurant location: ${restaurantLocation?.latitude}, ${restaurantLocation?.longitude}');
        } else {
          print('[AssignDriver] WARNING: Restaurant document not found: ${order.restaurantId}');
        }
      } catch (e) {
        print('[AssignDriver] Error fetching restaurant location: $e');
      }
      
      if (restaurantLocation == null) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: Restaurant location not found. Please check restaurant settings.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      
      print('[AssignDriver] Fetching available drivers with location sharing enabled...');
      
      // Find available drivers (only those with location sharing enabled)
      final orderProvider = context.read<OrderProvider>();
      final drivers = await orderProvider.getAvailableDrivers();
      
      print('[AssignDriver] Found ${drivers.length} drivers with location sharing enabled');
      
      Navigator.of(context).pop(); // Close loading dialog
      
      if (drivers.isEmpty) {
        _showNoDriversDialog();
        return;
      }
      
      // Calculate distances and sort drivers by distance (closest first)
      // ONLY use drivers with valid recent real-time locations
      final driversWithDistance = <MapEntry<Driver, double>>[];
      
      print('[DistanceCalc] Restaurant location: ${restaurantLocation?.latitude}, ${restaurantLocation?.longitude}');
      
      if (restaurantLocation == null) {
        print('[DistanceCalc] WARNING: ERROR: Restaurant location is NULL! Cannot calculate distances.');
        // Show all drivers without distance
        for (final driver in drivers) {
          driversWithDistance.add(MapEntry(driver, 999999.0));
        }
      } else {
        for (final driver in drivers) {
          // CRITICAL: Only calculate distance if driver has a currentLocation
          // This means they have a recent real-time location from driver_locations
          if (driver.currentLocation != null) {
            final driverLat = driver.currentLocation!.latitude;
            final driverLng = driver.currentLocation!.longitude;
            
            // Validate coordinates are in Hungary/Pécs area
            final isValidHungaryLocation = driverLat >= 45.0 && driverLat <= 49.0 &&
                driverLng >= 16.0 && driverLng <= 23.0 &&
                !(driverLat == 0.0 && driverLng == 0.0);
            
            // Check if location is in Budapest area (common incorrect location)
            // Budapest is around 47.4979, 19.0402
            final isBudapest = driverLat >= 47.0 && driverLat <= 48.0 &&
                driverLng >= 19.0 && driverLng <= 20.0;
            
            if (!isValidHungaryLocation) {
              print('[DistanceCalc] WARNING: Driver ${driver.name}: Invalid location coordinates ($driverLat, $driverLng) - outside Hungary');
              driversWithDistance.add(MapEntry(driver, 999999.0));
              continue;
            }
            
            if (isBudapest) {
              print('[DistanceCalc] ERROR: REJECTING: Driver ${driver.name} location is in Budapest area ($driverLat, $driverLng)');
              print('[DistanceCalc]   This is likely incorrect for a Pécs-based delivery service.');
              print('[DistanceCalc]   Driver needs to be in Pécs area or update their location.');
              driversWithDistance.add(MapEntry(driver, 999999.0));
              continue;
            }
            
            print('[DistanceCalc] Driver ${driver.name} (${driver.id.substring(0, 8)}): $driverLat, $driverLng');
            
            final distance = Geolocator.distanceBetween(
              restaurantLocation.latitude,
              restaurantLocation.longitude,
              driverLat,
              driverLng,
            ) / 1000; // Convert to kilometers
            
            print('[DistanceCalc] Distance: ${distance.toStringAsFixed(2)} km');
            
            // CRITICAL: If distance is more than 30km, reject it for local delivery
            // Pécs is a small city, drivers should be within 30km
            if (distance > 30) {
              print('[DistanceCalc] ERROR: REJECTING: Distance ${distance.toStringAsFixed(2)} km is too large for local delivery!');
              print('[DistanceCalc]   Restaurant: ${restaurantLocation.latitude}, ${restaurantLocation.longitude}');
              print('[DistanceCalc]   Driver: $driverLat, $driverLng');
              print('[DistanceCalc]   For Pécs delivery, drivers should be within 30km.');
              print('[DistanceCalc]   This location is likely incorrect or driver is too far away.');
              // Don't add this driver with distance - mark as unavailable
              driversWithDistance.add(MapEntry(driver, 999999.0));
              continue;
            }
            
            print('[DistanceCalc]  Valid distance: ${distance.toStringAsFixed(2)} km');
            driversWithDistance.add(MapEntry(driver, distance));
          } else {
            print('[DistanceCalc] Driver ${driver.name}: No real-time location available (driver needs to enable location tracking)');
            // If no location data, assign a very large distance so they appear last
            driversWithDistance.add(MapEntry(driver, 999999.0));
          }
        }
      }
      
      // Sort by distance (closest first)
      driversWithDistance.sort((a, b) => a.value.compareTo(b.value));
      
      // Extract sorted drivers
      final sortedDrivers = driversWithDistance.map((e) => e.key).toList();
      final distances = driversWithDistance.map((e) => e.value).toList();
      
      // Show driver selection dialog with sorted drivers and distances
      _showDriverSelectionDialog(order, sortedDrivers, distances, restaurantLocation);
      
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error finding drivers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showNoDriversDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('No Available Drivers'),
        content: const Text('There are currently no active drivers available. Please try again later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showDriverSelectionDialog(Order order, List<Driver> drivers, List<double> distances, GeoPoint? restaurantLocation) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
          children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.local_shipping, color: Colors.blue, size: 28),
                    const SizedBox(width: 12),
                    const Text(
                      'Available Drivers',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Driver list with proper constraints
              Flexible(
                child: drivers.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_off, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'No drivers available',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'All drivers are currently busy or offline',
                              style: TextStyle(color: Colors.grey),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
            itemCount: drivers.length,
            itemBuilder: (context, index) {
              final driver = drivers[index];
              final distance = index < distances.length ? distances[index] : null;
              final isClosest = index == 0 && distance != null && distance < 999999.0;
              
              return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: isClosest ? Colors.green.withOpacity(0.05) : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: isClosest ? Border.all(color: Colors.green, width: 2) : null,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.grey.withOpacity(0.1),
                                  spreadRadius: 1,
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                  leading: Stack(
                    children: [
                      CircleAvatar(
                                radius: 24,
                    backgroundColor: Colors.green.withOpacity(0.1),
                    child: driver.profileImageUrl != null
                        ? ClipOval(
                            child: Image.network(
                              driver.profileImageUrl!,
                                          width: 48,
                                          height: 48,
                              fit: BoxFit.cover,
                            ),
                          )
                                    : const Icon(Icons.person, color: Colors.green, size: 24),
                      ),
                      if (isClosest)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.green,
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                        ),
                      ),
                      if (isClosest)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'CLOSEST',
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
                                    driver.phone,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Vehicle: ${driver.vehicleType}',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 13,
                                    ),
                                  ),
                    ],
                  ),
                  trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                                  color: isClosest ? Colors.green : Colors.blue,
                                  borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isClosest ? 'ASSIGN' : 'SELECT',
                      style: const TextStyle(
                                    color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    _confirmDriverAssignment(order, driver);
                  },
                ),
              );
            },
          ),
          ),
        ],
          ),
        ),
      ),
    );
  }

  void _confirmDriverAssignment(Order order, Driver driver) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assign Driver'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Assign ${driver.name} to this order?'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  const Text(
                    'Driver will receive:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text('• Order details'),
                  const Text('• Restaurant address'),
                  const Text('• Customer address'),
                  const Text('• Navigation instructions'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CustomButton(
            text: 'Assign Driver',
            onPressed: () {
              Navigator.of(context).pop();
              _executeDriverAssignment(order, driver);
            },
            backgroundColor: Colors.green,
          ),
        ],
      ),
    );
  }

  void _executeDriverAssignment(Order order, Driver driver) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final authProvider = context.read<AuthProvider>();
      
      print('=== DRIVER ASSIGNMENT DEBUG ===');
      print('Order ID: ${order.id}');
      print('Driver ID: ${driver.id}');
      print('Driver Name: ${driver.name}');
      print('Order Status Before: ${order.status.name}');
      print('Order DriverId Before: ${order.driverId}');
      
      // Assign driver to order (this also updates the status to confirmed)
      await orderProvider.assignDriverToOrder(order.id, driver.id);
      
      print('Driver assignment completed successfully');
      
      // Wait a moment and then verify the order was actually updated
      await Future.delayed(Duration(seconds: 1));
      // Find the updated order from the local list
      final updatedOrder = orderProvider.orders.firstWhere(
        (o) => o.id == order.id,
        orElse: () => order,
      );
      print('VERIFICATION: Order ${order.id} after assignment:');
      print('  - Driver ID: ${updatedOrder.driverId}');
      print('  - Status: ${updatedOrder.status.name}');
      print('  - Updated At: ${updatedOrder.updatedAt}');
      print('===============================');
      
      // Record money distribution (500 HUF to driver, rest to restaurant)
      final moneyDistributionService = MoneyDistributionService();
      await moneyDistributionService.recordDistribution(
        orderId: order.id,
        driverId: driver.id,
        restaurantId: authProvider.user!.id, // Restaurant owner ID
        orderTotal: order.total,
        customerId: order.customerId,
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Driver ${driver.name} assigned to order\nMoney distribution recorded'),
          backgroundColor: Colors.green,
        ),
      );
      
      // Refresh orders
      _loadOrders();
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error assigning driver: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _markOrderPickedUp(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark Order Picked Up'),
        content: Text('Confirm that Order #${order.id.substring(0, 8)} has been picked up by the driver?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CustomButton(
            text: 'Mark Picked Up',
            onPressed: () {
              Navigator.of(context).pop();
              _executeMarkPickedUp(order);
            },
            backgroundColor: Colors.orange,
          ),
        ],
      ),
    );
  }

  void _executeMarkPickedUp(Order order) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      await orderProvider.updateOrderStatus(order.id, OrderStatus.pickedUp);
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(' Order marked as picked up'),
          backgroundColor: Colors.green,
        ),
      );
      
      // Refresh orders
      _loadOrders();
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating order: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _enterSelectionMode() {
    setState(() {
      _isSelectionMode = true;
      _selectedOrders.clear();
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedOrders.clear();
    });
  }

  void _toggleOrderSelection(String orderId) {
    setState(() {
      if (_selectedOrders.contains(orderId)) {
        _selectedOrders.remove(orderId);
      } else {
        _selectedOrders.add(orderId);
      }
    });
  }

  void _showDeleteOrderDialog(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to delete this order?'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order #${order.id.substring(0, 8)}'),
                  Text('Customer: ${order.customerName ?? 'Unknown'}'),
                  Text('Total: ${Formatters.formatHungarianForint(order.total)}'),
                  Text('Status: ${order.status.toString().split('.').last.toUpperCase()}'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'This action cannot be undone.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteOrder(order);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showBulkDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Selected Orders'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Are you sure you want to delete ${_selectedOrders.length} selected orders?'),
            const SizedBox(height: 12),
            const Text(
              'This action cannot be undone.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteSelectedOrders();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }

  void _deleteOrder(Order order) async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final success = await orderProvider.deleteOrder(order.id);
      
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order #${order.id.substring(0, 8)} deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete order: ${orderProvider.error}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting order: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _deleteSelectedOrders() async {
    try {
      final orderProvider = context.read<OrderProvider>();
      final success = await orderProvider.deleteMultipleOrders(_selectedOrders.toList());
      
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_selectedOrders.length} orders deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _exitSelectionMode();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete orders: ${orderProvider.error}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting orders: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
