import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_services/shared_services.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';

class RestaurantSetupScreen extends StatefulWidget {
  const RestaurantSetupScreen({super.key});

  @override
  State<RestaurantSetupScreen> createState() => _RestaurantSetupScreenState();
}

class _RestaurantSetupScreenState extends State<RestaurantSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  /// Map position chosen with the Google Maps picker.
  GeoPoint? _pickedLocation;

  Future<void> _pickAddressOnMap() async {
    final picked = await AddressPickerScreen.open(
      context,
      initialAddress: _addressController.text,
      initialLatitude: _pickedLocation?.latitude,
      initialLongitude: _pickedLocation?.longitude,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _addressController.text = picked.address;
      _pickedLocation = GeoPoint(picked.latitude, picked.longitude);
    });
  }

  @override
  void initState() {
    super.initState();
    // Name and phone were already given at sign-up. The restaurant may
    // still be loading when this screen opens: fill them in when it arrives.
    _provider = context.read<RestaurantProvider>();
    _provider.addListener(_prefill);
    _prefill();
    if (_provider.restaurant == null) {
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _provider.loadRestaurant(user.id);
        });
      }
    }
  }

  late final RestaurantProvider _provider;

  void _prefill() {
    if (!mounted) return;
    final restaurant = _provider.restaurant;
    if (restaurant == null) return;
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = restaurant.name;
    }
    if (_phoneController.text.trim().isEmpty) {
      _phoneController.text = restaurant.phone;
    }
    if (!_profileChecked &&
        (_nameController.text.trim().isEmpty ||
            _phoneController.text.trim().isEmpty)) {
      _profileChecked = true;
      _prefillFromProfile(restaurant.id);
    }
  }

  bool _profileChecked = false;

  /// Accounts made before sign-up saved the name on the store: use the
  /// name and phone from the sign-up profile.
  Future<void> _prefillFromProfile(String uid) async {
    try {
      final profile =
          (await FirebaseFirestore.instance.collection('users').doc(uid).get())
              .data();
      if (!mounted || profile == null) return;
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = (profile['name'] as String?) ?? '';
      }
      if (_phoneController.text.trim().isEmpty) {
        _phoneController.text = (profile['phone'] as String?) ?? '';
      }
    } catch (_) {
      // The partner can still type them.
    }
  }

  @override
  void dispose() {
    _provider.removeListener(_prefill);
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSetup() async {
    if (!_formKey.currentState!.validate()) return;

    final restaurantProvider = Provider.of<RestaurantProvider>(
      context,
      listen: false,
    );

    try {
      // Geocode the address to get coordinates
      GeoPoint restaurantLocation;
      final address = _addressController.text.trim();

      final picked = _pickedLocation;
      final position =
          picked != null
              ? PlaceLocation(
                address: address,
                latitude: picked.latitude,
                longitude: picked.longitude,
              )
              : await PlacesService.findAddress(
                address,
              ).catchError((_) => null);
      if (position == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(
                context,
                'We could not find this address on the map. Add the street and city, e.g. "12 Rue Larbi Ben M\'hidi, Algiers".',
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
        return;
      }
      restaurantLocation = GeoPoint(position.latitude, position.longitude);

      final restaurant = Restaurant(
        id: restaurantProvider.restaurant?.id ?? '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        address: address,
        phone: _phoneController.text.trim(),
        email: restaurantProvider.restaurant?.email ?? '',
        isOpen: true,
        location: restaurantLocation,
        ownerId: restaurantProvider.restaurant?.ownerId ?? '',
        createdAt: restaurantProvider.restaurant?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await restaurantProvider.updateRestaurant(restaurant);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.translate(
                context,
                'Restaurant setup completed successfully!',
              ),
            ),
            backgroundColor: SnakoColors.mintTea,
          ),
        );
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error: {error}',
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
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Restaurant Setup')),
        centerTitle: true,
        automaticallyImplyLeading: false, // Prevent going back
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              const Icon(
                Icons.restaurant,
                size: 80,
                color: SnakoColors.harissa,
              ),
              const SizedBox(height: 16),
              Text(
                AppStrings.translate(context, 'Complete Your Restaurant Setup'),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.translate(
                  context,
                  'Please provide your restaurant information to start accepting orders',
                ),
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Restaurant Name
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Restaurant Name'),
                  prefixIcon: Icon(Icons.restaurant),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter restaurant name',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Description'),
                  prefixIcon: Icon(Icons.description),
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter description',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Address
              TextFormField(
                controller: _addressController,
                readOnly: true,
                onTap: _pickAddressOnMap,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Address'),
                  helperText: AppStrings.translate(
                    context,
                    'Tap to choose on Google Maps',
                  ),
                  prefixIcon: Icon(Icons.location_on),
                  suffixIcon: const Icon(Icons.map_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter address',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Phone Number'),
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter phone number',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Delivery fee and time are set by Snako from the road distance.
              Card(
                child: ListTile(
                  leading: const Icon(Icons.route),
                  title: Text(
                    AppStrings.translate(
                      context,
                      'Delivery fee and time are automatic',
                    ),
                  ),
                  subtitle: Text(
                    AppStrings.translate(
                      context,
                      'Snako calculates them from the road distance, and learns your preparation time from your orders.',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Setup Button
              Consumer<RestaurantProvider>(
                builder: (context, restaurantProvider, child) {
                  return CustomButton(
                    text: AppStrings.translate(context, 'Complete Setup'),
                    onPressed:
                        restaurantProvider.isLoading ? null : _handleSetup,
                    isLoading: restaurantProvider.isLoading,
                    isFullWidth: true,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
