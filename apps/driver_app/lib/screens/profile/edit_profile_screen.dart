import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_services/shared_services.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../providers/auth_provider.dart';
import '../../providers/driver_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _vehicleTypeController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes; // preview that also works on the web
  bool _isUploadingImage = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDriverData();
    });
  }

  void _loadDriverData() {
    final driver = context.read<DriverProvider>().driver;
    if (driver != null) {
      _nameController.text = driver.name;
      _phoneController.text = driver.phone ?? '';
      _vehicleTypeController.text = driver.vehicleType ?? '';
      _licenseNumberController.text = driver.licenseNumber ?? '';
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error picking image: {error}',
                values: {'error': e.toString()},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    }
  }

  Future<void> _uploadProfileImage() async {
    if (_selectedImage == null) return;

    setState(() {
      _isUploadingImage = true;
    });

    try {
      final driverProvider = context.read<DriverProvider>();
      final driver = driverProvider.driver;

      if (driver != null) {
        final storageService = StorageService();
        final imageUrl = await storageService.uploadProfileImage(
          imageFile: _selectedImage!,
          userId: driver.id,
        );

        // Update driver with new profile image URL
        final updatedDriver = driver.copyWith(
          profileImageUrl: imageUrl,
          updatedAt: DateTime.now(),
        );

        await driverProvider.updateDriver(updatedDriver);

        if (mounted) {
          setState(() {
            _selectedImage = null;
            _isUploadingImage = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(
                  context,
                  'Profile picture updated successfully!',
                ),
              ),
              backgroundColor: SnakoColors.mintTea,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Error uploading image: {error}',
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
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _vehicleTypeController.dispose();
    _licenseNumberController.dispose();
    super.dispose();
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile Picture Section
              Center(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 60,
                          backgroundImage:
                              _selectedImageBytes != null
                                  ? MemoryImage(_selectedImageBytes!)
                                  : (context
                                              .read<DriverProvider>()
                                              .driver
                                              ?.profileImageUrl !=
                                          null
                                      ? NetworkImage(
                                        context
                                            .read<DriverProvider>()
                                            .driver!
                                            .profileImageUrl!,
                                      )
                                      : null),
                          child:
                              _selectedImage == null &&
                                      context
                                              .read<DriverProvider>()
                                              .driver
                                              ?.profileImageUrl ==
                                          null
                                  ? const Icon(Icons.person, size: 60)
                                  : null,
                        ),
                        if (_isUploadingImage)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(60),
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed:
                          _isUploadingImage
                              ? null
                              : () {
                                _pickImage().then((_) {
                                  if (_selectedImage != null) {
                                    _uploadProfileImage();
                                  }
                                });
                              },
                      icon: const Icon(Icons.camera_alt),
                      label: Text(
                        AppStrings.translate(
                          context,
                          _isUploadingImage ? 'Uploading...' : 'Change Photo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Personal Information
              Text(
                AppStrings.translate(context, 'Personal Information'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Full Name'),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your name',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Phone Number'),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your phone number',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Vehicle Information
              Text(
                AppStrings.translate(context, 'Vehicle Information'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _vehicleTypeController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(
                    context,
                    'Vehicle Type (e.g., Car, Motorcycle, Bicycle)',
                  ),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your vehicle type',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _licenseNumberController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'License Number'),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your license number',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),

              // Save Button
              CustomButton(
                text: AppStrings.translate(context, 'Save Changes'),
                onPressed: _isLoading ? null : _saveProfile,
                isFullWidth: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final driverProvider = context.read<DriverProvider>();
      final driver = driverProvider.driver;

      if (driver != null) {
        final updatedDriver = driver.copyWith(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          vehicleType: _vehicleTypeController.text.trim(),
          licenseNumber: _licenseNumberController.text.trim(),
          updatedAt: DateTime.now(),
        );

        await driverProvider.updateDriver(updatedDriver);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(context, 'Profile updated successfully!'),
              ),
              backgroundColor: SnakoColors.mintTea,
            ),
          );
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Failed to update profile: {error}',
                values: {'error': '$e'},
              ),
            ),
            backgroundColor: SnakoColors.harissa,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
