import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/addresses_provider.dart';
import '../../providers/auth_provider.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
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
        title: const Text('Addresses'),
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
      body: Consumer<AddressesProvider>(
        builder: (context, addressesProvider, child) {
          if (addressesProvider.isLoading) {
            return const LoadingWidget(message: 'Loading addresses...');
          }

          if (addressesProvider.error != null) {
            return CustomErrorWidget(
              message: addressesProvider.error!,
              onRetry: () {
                final authProvider = context.read<AuthProvider>();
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
              return _buildAddressCard(address);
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

  Widget _buildAddressCard(Address address) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  address.title == 'Home' ? Icons.home : Icons.work,
                  color: Colors.blue,
                ),
                const SizedBox(width: 8),
                Text(
                  address.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (address.isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Default',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              address.address,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _editAddress(address);
                    },
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _setAsDefault(address);
                    },
                    icon: const Icon(Icons.star, size: 16),
                    label: const Text('Set Default'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () {
                    _deleteAddress(address);
                  },
                  icon: const Icon(Icons.delete, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddAddressDialog() {
    final titleController = TextEditingController();
    final addressController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Address'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Address Title (e.g., Home, Work)',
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

  void _editAddress(Address address) {
    final titleController = TextEditingController(text: address.title);
    final addressController = TextEditingController(text: address.address);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Address'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Address Title',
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
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final addressesProvider = context.read<AddressesProvider>();
              final authProvider = context.read<AuthProvider>();
              
              if (authProvider.user != null) {
                final updatedAddress = address.copyWith(
                  title: titleController.text,
                  address: addressController.text,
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

  void _setAsDefault(Address address) {
    final addressesProvider = context.read<AddressesProvider>();
    final authProvider = context.read<AuthProvider>();
    
    if (authProvider.user != null) {
      addressesProvider.setDefaultAddress(authProvider.user!.id, address.id);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${address.title} set as default address'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _deleteAddress(Address address) {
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
              final addressesProvider = context.read<AddressesProvider>();
              final authProvider = context.read<AuthProvider>();
              
              if (authProvider.user != null) {
                addressesProvider.deleteAddress(authProvider.user!.id, address.id);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${address.title} deleted'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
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
