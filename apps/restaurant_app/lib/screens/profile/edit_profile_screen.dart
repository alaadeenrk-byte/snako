import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  String? _imageUrl;
  bool _isOpen = true;
  bool _isLoading = false;

  /// Map position chosen with the Google Maps picker in this session.
  GeoPoint? _pickedLocation;

  Future<void> _pickAddressOnMap() async {
    final current = context.read<RestaurantProvider>().restaurant?.location;
    final picked = await AddressPickerScreen.open(
      context,
      initialAddress: _addressController.text,
      initialLatitude: _pickedLocation?.latitude ?? current?.latitude,
      initialLongitude: _pickedLocation?.longitude ?? current?.longitude,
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
    _loadRestaurantData();
  }

  void _loadRestaurantData() {
    final restaurantProvider = context.read<RestaurantProvider>();
    final restaurant = restaurantProvider.restaurant;

    if (restaurant != null) {
      _nameController.text = restaurant.name;
      _descriptionController.text = restaurant.description;
      _addressController.text = restaurant.address;
      _phoneController.text = restaurant.phone;
      _emailController.text = restaurant.email;
      _imageUrl = restaurant.imageUrl;
      _isOpen = restaurant.isOpen;
    }
  }

  Future<void> _pickImage() async {
    try {
      // First pick image, then upload
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (image != null) {
        final restaurantProvider = context.read<RestaurantProvider>();
        final restaurant = restaurantProvider.restaurant;
        if (restaurant != null) {
          final imageUrl = await StorageService().uploadRestaurantImage(
            imageFile: image,
            restaurantId: restaurant.id,
          );
          setState(() {
            _imageUrl = imageUrl;
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error picking image: {error}',
              values: {'error': '$e'},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final restaurantProvider = context.read<RestaurantProvider>();
      final authProvider = context.read<AuthProvider>();

      if (authProvider.user == null) {
        throw Exception('User not authenticated');
      }

      // Update restaurant information
      final currentRestaurant = restaurantProvider.restaurant;

      if (currentRestaurant != null) {
        // A pin chosen on Google Maps wins; a typed address is looked up.
        GeoPoint restaurantLocation =
            _pickedLocation ?? currentRestaurant.location;
        final newAddress = _addressController.text.trim();
        final addressChanged = newAddress != currentRestaurant.address;
        // Stores created by the original template sat on a placeholder
        // point far outside Algeria.
        final hasPlaceholderLocation =
            (restaurantLocation.latitude - 46.0725).abs() < 0.0001 &&
            (restaurantLocation.longitude - 18.2308).abs() < 0.0001;

        if (_pickedLocation == null &&
            (addressChanged || hasPlaceholderLocation)) {
          final place = await PlacesService.findAddress(
            newAddress,
          ).catchError((_) => null);
          if (place != null) {
            restaurantLocation = GeoPoint(place.latitude, place.longitude);
          } else if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppStrings.translate(
                    context,
                    'Saved, but we could not find this address on the map. Add the street and city so drivers can find you.',
                  ),
                ),
                backgroundColor: SnakoColors.harissa,
              ),
            );
          }
        }

        final updatedRestaurant = Restaurant(
          id: currentRestaurant.id,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          address: newAddress,
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
          imageUrl: _imageUrl,
          isOpen: currentRestaurant.isOpen,
          rating: currentRestaurant.rating,
          reviewCount: currentRestaurant.reviewCount,
          deliveryFee: currentRestaurant.deliveryFee,
          estimatedDeliveryTime: currentRestaurant.estimatedDeliveryTime,
          categories: currentRestaurant.categories,
          menuItems: currentRestaurant.menuItems,
          location: restaurantLocation,
          ownerId: currentRestaurant.ownerId,
          createdAt: currentRestaurant.createdAt,
          updatedAt: DateTime.now(),
        );

        await restaurantProvider.updateRestaurant(updatedRestaurant);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.translate(context, 'Profile updated successfully!'),
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Error updating profile: {error}',
              values: {'error': '$e'},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Edit Profile')),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveProfile,
            child:
                _isLoading
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : Text(AppStrings.translate(context, 'Save')),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Restaurant Image
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                          border: Border.all(color: Colors.grey, width: 2),
                        ),
                        child:
                            _imageUrl != null && _imageUrl!.isNotEmpty
                                ? ClipOval(
                                  child: Image.network(
                                    _imageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Icon(
                                        Icons.restaurant,
                                        size: 60,
                                        color: Colors.grey,
                                      );
                                    },
                                  ),
                                )
                                : const Icon(
                                  Icons.restaurant,
                                  size: 60,
                                  color: Colors.grey,
                                ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.camera_alt),
                      label: Text(
                        AppStrings.translate(context, 'Change Photo'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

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
                  labelText: AppStrings.translate(context, 'Phone'),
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

              // Email
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Email'),
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter email',
                    );
                  }
                  if (!value.contains('@')) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter a valid email',
                    );
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Open/closed is run by the opening hours and the emergency
              // button, so saving the profile never changes it.
              Card(
                child: ListTile(
                  leading: const Icon(Icons.schedule),
                  title: Text(AppStrings.translate(context, 'Opening hours')),
                  subtitle: Text(
                    AppStrings.translate(
                      context,
                      'Set the days and times your store opens',
                    ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios),
                  onTap:
                      () => Navigator.of(context).pushNamed('/opening-hours'),
                ),
              ),

              const SizedBox(height: 24),

              // Save Button
              SizedBox(
                width: double.infinity,
                child: CustomButton(
                  text: AppStrings.translate(context, 'Save Changes'),
                  onPressed: _isLoading ? null : _saveProfile,
                  icon: Icons.save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}
