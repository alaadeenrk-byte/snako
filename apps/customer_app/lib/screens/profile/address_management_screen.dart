import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:geolocator/geolocator.dart';
import '../../providers/addresses_provider.dart';
import '../../providers/auth_provider.dart';

class AddressManagementScreen extends StatefulWidget {
  const AddressManagementScreen({super.key});

  @override
  State<AddressManagementScreen> createState() =>
      _AddressManagementScreenState();
}

class _AddressManagementScreenState extends State<AddressManagementScreen> {
  String _tr(String text) => AppStrings.translate(context, text);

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
        title: Text(_tr('Manage Addresses')),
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
            return LoadingWidget(message: _tr('Loading addresses...'));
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
            return EmptyStateWidget(
              title: _tr('No addresses saved'),
              message: _tr(
                'Add your first address to get started with food delivery',
              ),
              icon: Icons.location_on,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: addresses.length,
            itemBuilder: (context, index) {
              final address = addresses[index];
              return _buildAddressCard(
                address,
                addressesProvider,
                authProvider,
              );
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

  Widget _buildAddressCard(
    Address address,
    AddressesProvider addressesProvider,
    AuthProvider authProvider,
  ) {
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
                  color: address.isDefault ? SnakoColors.harissa : Colors.grey,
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: SnakoColors.harissa.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _tr('Default'),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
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
                    _handleAddressAction(
                      value,
                      address,
                      addressesProvider,
                      authProvider,
                    );
                  },
                  itemBuilder:
                      (context) => [
                        if (!address.isDefault)
                          PopupMenuItem(
                            value: 'set_default',
                            child: Row(
                              children: [
                                Icon(Icons.star, size: 16),
                                SizedBox(width: 8),
                                Text(_tr('Set as Default')),
                              ],
                            ),
                          ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 16),
                              SizedBox(width: 8),
                              Text(_tr('Edit')),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete,
                                size: 16,
                                color: SnakoColors.harissa,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Delete',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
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

  void _handleAddressAction(
    String action,
    Address address,
    AddressesProvider addressesProvider,
    AuthProvider authProvider,
  ) {
    if (authProvider.user == null) return;

    switch (action) {
      case 'set_default':
        addressesProvider.setDefaultAddress(authProvider.user!.id, address.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                '{title} set as default address',
                values: {'title': _tr(address.title)},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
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
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Add New Address')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: _tr('Address Title (e.g., Home, Work)'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: addressController,
                    decoration: InputDecoration(
                      labelText: _tr('Full Address'),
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
                child: Text(_tr('Cancel')),
              ),
              TextButton(
                onPressed: () async {
                  if (titleController.text.isNotEmpty &&
                      addressController.text.isNotEmpty) {
                    final addressesProvider = context.read<AddressesProvider>();
                    final authProvider = context.read<AuthProvider>();

                    if (authProvider.user != null) {
                      // Get coordinates for the address
                      final coordinates = await _getCoordinatesForAddress(
                        addressController.text,
                      );

                      final address = Address(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        title: titleController.text,
                        address: addressController.text,
                        latitude:
                            coordinates?.latitude ??
                            0.0, // Use 0.0 if geocoding fails
                        longitude: coordinates?.longitude ?? 0.0,
                        isDefault: addressesProvider.addresses.isEmpty,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      );

                      addressesProvider.addAddress(
                        authProvider.user!.id,
                        address,
                      );
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_tr('Address added successfully!')),
                          backgroundColor: SnakoColors.mintTea,
                        ),
                      );
                    }
                  }
                },
                child: Text(_tr('Add')),
              ),
            ],
          ),
    );
  }

  void _showEditAddressDialog(
    Address address,
    AddressesProvider addressesProvider,
    AuthProvider authProvider,
  ) {
    final TextEditingController titleController = TextEditingController(
      text: address.title,
    );
    final TextEditingController addressController = TextEditingController(
      text: address.address,
    );

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Edit Address')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: _tr('Address Title'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: addressController,
                    decoration: InputDecoration(
                      labelText: _tr('Full Address'),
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
                child: Text(_tr('Cancel')),
              ),
              TextButton(
                onPressed: () async {
                  if (titleController.text.isNotEmpty &&
                      addressController.text.isNotEmpty) {
                    // Get coordinates for the updated address
                    final coordinates = await _getCoordinatesForAddress(
                      addressController.text,
                    );

                    final updatedAddress = address.copyWith(
                      title: titleController.text,
                      address: addressController.text,
                      latitude:
                          coordinates?.latitude ??
                          0.0, // Use 0.0 if geocoding fails
                      longitude: coordinates?.longitude ?? 0.0,
                      updatedAt: DateTime.now(),
                    );

                    addressesProvider.updateAddress(
                      authProvider.user!.id,
                      updatedAddress,
                    );
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(_tr('Address updated successfully!')),
                        backgroundColor: SnakoColors.mintTea,
                      ),
                    );
                  }
                },
                child: Text(_tr('Save')),
              ),
            ],
          ),
    );
  }

  void _showDeleteConfirmation(
    Address address,
    AddressesProvider addressesProvider,
    AuthProvider authProvider,
  ) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(_tr('Delete Address')),
            content: Text(
              AppStrings.format(
                context,
                'Are you sure you want to delete "{title}"?',
                values: {'title': _tr(address.title)},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(_tr('Cancel')),
              ),
              TextButton(
                onPressed: () {
                  addressesProvider.deleteAddress(
                    authProvider.user!.id,
                    address.id,
                  );
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppStrings.format(
                          context,
                          '{title} deleted',
                          values: {'title': _tr(address.title)},
                        ),
                      ),
                      backgroundColor: SnakoColors.harissa,
                    ),
                  );
                },
                child: Text(_tr('Delete')),
              ),
            ],
          ),
    );
  }

  // Get coordinates for an address using geocoding
  Future<Position?> _getCoordinatesForAddress(String address) async {
    try {
      final position = await NavigationService.getCoordinatesFromAddress(
        address,
      );
      return position;
    } catch (e) {
      print('Error getting coordinates for address: $e');
      return null;
    }
  }
}
