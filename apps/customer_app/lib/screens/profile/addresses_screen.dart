import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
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
        title: Text(AppStrings.translate(context, 'Addresses')),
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
            return LoadingWidget(
              message: AppStrings.translate(context, 'Loading addresses...'),
            );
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
            return EmptyStateWidget(
              title: AppStrings.translate(context, 'No addresses saved'),
              message: AppStrings.translate(
                context,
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
                  color: SnakoColors.harissa,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: SnakoColors.mintTea.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      AppStrings.translate(context, 'Default'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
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
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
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
                    label: Text(AppStrings.translate(context, 'Edit')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _setAsDefault(address);
                    },
                    icon: const Icon(Icons.star, size: 16),
                    label: Text(AppStrings.translate(context, 'Set Default')),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () {
                    _deleteAddress(address);
                  },
                  icon: const Icon(Icons.delete, color: SnakoColors.harissa),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddAddressDialog() async {
    final picked = await AddressPickerScreen.open(context, askTitle: true);
    if (picked == null || !mounted) return;
    final addressesProvider = context.read<AddressesProvider>();
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user == null) return;

    final address = Address(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: picked.title,
      address: picked.address,
      latitude: picked.latitude,
      longitude: picked.longitude,
      isDefault: addressesProvider.addresses.isEmpty,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await addressesProvider.addAddress(authProvider.user!.id, address);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Address added successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
      ),
    );
  }

  Future<void> _editAddress(Address address) async {
    final picked = await AddressPickerScreen.open(
      context,
      askTitle: true,
      initialTitle: address.title,
      initialAddress: address.address,
      initialLatitude: address.latitude,
      initialLongitude: address.longitude,
    );
    if (picked == null || !mounted) return;
    final addressesProvider = context.read<AddressesProvider>();
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user == null) return;

    await addressesProvider.updateAddress(
      authProvider.user!.id,
      address.copyWith(
        title: picked.title,
        address: picked.address,
        latitude: picked.latitude,
        longitude: picked.longitude,
        updatedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.translate(context, 'Address updated successfully!'),
        ),
        backgroundColor: SnakoColors.mintTea,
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
          content: Text(
            AppStrings.format(
              context,
              '{title} set as default address',
              values: {'title': address.title},
            ),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );
    }
  }

  void _deleteAddress(Address address) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(AppStrings.translate(context, 'Delete Address')),
            content: Text(
              AppStrings.format(
                context,
                'Are you sure you want to delete "{title}"?',
                values: {'title': address.title},
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppStrings.translate(context, 'Cancel')),
              ),
              TextButton(
                onPressed: () {
                  final addressesProvider = context.read<AddressesProvider>();
                  final authProvider = context.read<AuthProvider>();

                  if (authProvider.user != null) {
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
                            values: {'title': address.title},
                          ),
                        ),
                        backgroundColor: SnakoColors.harissa,
                      ),
                    );
                  }
                },
                child: Text(AppStrings.translate(context, 'Delete')),
              ),
            ],
          ),
    );
  }
}
