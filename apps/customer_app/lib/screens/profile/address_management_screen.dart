import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/addresses_provider.dart';
import '../../providers/auth_provider.dart';

class AddressManagementScreen extends StatefulWidget {
  const AddressManagementScreen({super.key});

  @override
  State<AddressManagementScreen> createState() => _AddressManagementScreenState();
}

class _AddressManagementScreenState extends State<AddressManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.user != null) {
        context.read<AddressesProvider>().loadAddresses(authProvider.user!.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Addresses'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              _showAddAddressDialog();
            },
          ),
        ],
      ),
      body: Consumer2<AuthProvider, AddressesProvider>(
        builder: (context, authProvider, addressesProvider, child) {
          if (addressesProvider.isLoading) {
            return const LoadingWidget(message: 'Loading addresses...');
          }

          if (addressesProvider.error != null) {
            return CustomErrorWidget(
              message: addressesProvider.error!,
              onRetry: () {
                if (authProvider.user != null) {
                  addressesProvider.loadAddresses(authProvider.user!.id);
                }
              },
            );
          }

          final addresses = addressesProvider.addresses;

          if (addresses.isEmpty) {
            return const EmptyStateWidget(
              title: 'No addresses saved',
              message: 'Add your first address to get started with food delivery',
              icon: Icons.location_on,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: addresses.length,
            itemBuilder: (context, index) {
              final address = addresses[index];
              return _buildAddressCard(address, addressesProvider, authProvider);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showAddAddressDialog();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildAddressCard(Address address, AddressesProvider addressesProvider, AuthProvider authProvider) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _getAddressIcon(address.title),
                  color: address.isDefault ? Colors.blue : Colors.grey,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            address.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (address.isDefault) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Default',
                                style: TextStyle(
                                  color: Colors.blue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address.address,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.my_location,
                            size: 14,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${address.latitude.toStringAsFixed(4)}, ${address.longitude.toStringAsFixed(4)}',
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    _handleAddressAction(value, address, addressesProvider, authProvider);
                  },
                  itemBuilder: (context) => [
                    if (!address.isDefault)
                      const PopupMenuItem(
                        value: 'set_default',
                        child: Row(
                          children: [
                            Icon(Icons.star, size: 16),
                            SizedBox(width: 8),
                            Text('Set as Default'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, size: 16),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 16, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getAddressIcon(String title) {
    switch (title.toLowerCase()) {
      case 'home':
        return Icons.home;
      case 'work':
        return Icons.work;
      case 'university':
        return Icons.school;
      default:
        return Icons.location_on;
    }
  }

  void _handleAddressAction(String action, Address address, AddressesProvider addressesProvider, AuthProvider authProvider) {
    if (authProvider.user == null) return;

    switch (action) {
      case 'set_default':
        addressesProvider.setDefaultAddress(authProvider.user!.id, address.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${address.title} set as default address'),
            backgroundColor: Colors.blue,
          ),
        );
        break;
      case 'edit':
        _showEditAddressDialog(address, addressesProvider, authProvider);
        break;
      case 'delete':
        _showDeleteConfirmation(address, addressesProvider, authProvider);
        break;
    }
  }

  void _showAddAddressDialog() {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController addressController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Address'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title (e.g., Home, Work)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(
                  labelText: 'Full Address',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              if (titleController.text.isNotEmpty && addressController.text.isNotEmpty) {
                final addressesProvider = context.read<AddressesProvider>();
                final authProvider = context.read<AuthProvider>();
                
                if (authProvider.user != null) {
                  // Get coordinates for the address
                  final coordinates = await _getCoordinatesForAddress(addressController.text);
                  
                  final address = Address(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    title: titleController.text,
                    address: addressController.text,
                    latitude: coordinates?.latitude ?? 0.0, // Use 0.0 if geocoding fails
                    longitude: coordinates?.longitude ?? 0.0,
                    isDefault: addressesProvider.addresses.isEmpty,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  );
                  
                  addressesProvider.addAddress(authProvider.user!.id, address);
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Address added successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showEditAddressDialog(Address address, AddressesProvider addressesProvider, AuthProvider authProvider) {
    final TextEditingController titleController = TextEditingController(text: address.title);
    final TextEditingController addressController = TextEditingController(text: address.address);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Address'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(
                  labelText: 'Full Address',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              if (titleController.text.isNotEmpty && addressController.text.isNotEmpty) {
                // Get coordinates for the updated address
                final coordinates = await _getCoordinatesForAddress(addressController.text);
                
                final updatedAddress = address.copyWith(
                  title: titleController.text,
                  address: addressController.text,
                  latitude: coordinates?.latitude ?? 0.0, // Use 0.0 if geocoding fails
                  longitude: coordinates?.longitude ?? 0.0,
                  updatedAt: DateTime.now(),
                );
                
                addressesProvider.updateAddress(authProvider.user!.id, updatedAddress);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Address updated successfully!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(Address address, AddressesProvider addressesProvider, AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Address'),
        content: Text('Are you sure you want to delete "${address.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              addressesProvider.deleteAddress(authProvider.user!.id, address.id);
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${address.title} deleted'),
                  backgroundColor: Colors.orange,
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // Get coordinates for an address using geocoding
  Future<Position?> _getCoordinatesForAddress(String address) async {
    try {
      final position = await NavigationService.getCoordinatesFromAddress(address);
      return position;
    } catch (e) {
      print('Error getting coordinates for address: $e');
      return null;
    }
  }
}
