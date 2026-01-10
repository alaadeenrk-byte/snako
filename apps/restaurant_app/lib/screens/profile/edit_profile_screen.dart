import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geocoding/geocoding.dart';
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
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        final File imageFile = File(image.path);
        final restaurantProvider = context.read<RestaurantProvider>();
        final restaurant = restaurantProvider.restaurant;
        if (restaurant != null) {
          final imageUrl = await StorageService().uploadRestaurantImage(
            imageFile: imageFile,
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
          content: Text('Error picking image: $e'),
          backgroundColor: Colors.red,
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
        // Check if address changed - if so, geocode it
        GeoPoint restaurantLocation = currentRestaurant.location;
        final newAddress = _addressController.text.trim();
        final addressChanged = newAddress != currentRestaurant.address;
        
        if (addressChanged) {
          try {
            print('[EditProfile] Address changed, geocoding new address: $newAddress');
            final locations = await locationFromAddress(newAddress);
            
            if (locations.isNotEmpty) {
              final location = locations.first;
              restaurantLocation = GeoPoint(location.latitude, location.longitude);
              print('[EditProfile]  Address geocoded successfully: ${location.latitude}, ${location.longitude}');
            } else {
              print('[EditProfile] WARNING: Could not geocode new address, keeping existing location');
              // Keep existing location if geocoding fails
            }
          } catch (e) {
            print('[EditProfile] ERROR: Error geocoding address: $e');
            // Keep existing location if geocoding fails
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
          isOpen: _isOpen,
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
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating profile: $e'),
          backgroundColor: Colors.red,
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
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveProfile,
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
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
                        child: _imageUrl != null && _imageUrl!.isNotEmpty
                            ? ClipOval(
                                child: Image.network(
                                  _imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.restaurant, size: 60, color: Colors.grey);
                                  },
                                ),
                              )
                            : const Icon(Icons.restaurant, size: 60, color: Colors.grey),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Change Photo'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Restaurant Name
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Restaurant Name',
                  prefixIcon: Icon(Icons.restaurant),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter restaurant name';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.description),
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter description';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Address
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  prefixIcon: Icon(Icons.location_on),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter address';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Phone
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter phone number';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Email
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter email';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Open/Closed Status
              Card(
                child: SwitchListTile(
                  title: const Text('Restaurant Status'),
                  subtitle: Text(_isOpen ? 'Open' : 'Closed'),
                  value: _isOpen,
                  onChanged: (value) {
                    setState(() {
                      _isOpen = value;
                    });
                  },
                  secondary: Icon(
                    _isOpen ? Icons.restaurant : Icons.restaurant_menu,
                    color: _isOpen ? Colors.green : Colors.red,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Save Button
              SizedBox(
                width: double.infinity,
                child: CustomButton(
                  text: 'Save Changes',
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
