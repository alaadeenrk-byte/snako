import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

import '../theme/snako_theme.dart';
import 'custom_button.dart';

/// Details collected from accounts created with Google, matching the
/// fields of the email sign-up forms.
class ProfileCompletionData {
  final String name;
  final String phone;
  final String? vehicleType;
  final String? licenseNumber;

  const ProfileCompletionData({
    required this.name,
    required this.phone,
    this.vehicleType,
    this.licenseNumber,
  });
}

/// Shown after Google sign-up until the account has the same details the
/// email sign-up form asks for.
class CompleteProfileScreen extends StatefulWidget {
  final String nameLabel;
  final IconData nameIcon;
  final String initialName;
  final String initialPhone;
  final String initialVehicleType;
  final String initialLicenseNumber;
  final bool requireVehicleDetails;

  /// Saves the details; returns an error message, or null on success.
  final Future<String?> Function(ProfileCompletionData data) onSubmit;
  final VoidCallback onCompleted;
  final VoidCallback onSignOut;

  const CompleteProfileScreen({
    super.key,
    this.nameLabel = 'Full Name',
    this.nameIcon = Icons.person,
    this.initialName = '',
    this.initialPhone = '',
    this.initialVehicleType = '',
    this.initialLicenseNumber = '',
    this.requireVehicleDetails = false,
    required this.onSubmit,
    required this.onCompleted,
    required this.onSignOut,
  });

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _vehicleTypeController;
  late final TextEditingController _licenseNumberController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _vehicleTypeController = TextEditingController(
      text: widget.initialVehicleType,
    );
    _licenseNumberController = TextEditingController(
      text: widget.initialLicenseNumber,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _vehicleTypeController.dispose();
    _licenseNumberController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final error = await widget.onSubmit(
      ProfileCompletionData(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        vehicleType:
            widget.requireVehicleDetails
                ? _vehicleTypeController.text.trim()
                : null,
        licenseNumber:
            widget.requireVehicleDetails
                ? _licenseNumberController.text.trim()
                : null,
      ),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (error == null) {
      widget.onCompleted();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.translate(context, error)),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Complete Your Profile')),
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : widget.onSignOut,
            child: Text(AppStrings.translate(context, 'Sign Out')),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.translate(context, 'Almost done'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.translate(
                    context,
                    'We need a few more details before you continue.',
                  ),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: AppStrings.translate(context, widget.nameLabel),
                    prefixIcon: Icon(widget.nameIcon),
                  ),
                  validator:
                      (value) => AppStrings.translateValidation(
                        context,
                        Validators.validateName(value),
                      ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: AppStrings.translate(context, 'Phone Number'),
                    prefixIcon: Icon(Icons.phone),
                  ),
                  validator:
                      (value) => AppStrings.translateValidation(
                        context,
                        Validators.validatePhone(value),
                      ),
                ),
                if (widget.requireVehicleDetails) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _vehicleTypeController,
                    decoration: InputDecoration(
                      labelText: AppStrings.translate(
                        context,
                        'Vehicle Type (e.g., Car, Motorcycle, Bicycle)',
                      ),
                      prefixIcon: Icon(Icons.directions_car),
                    ),
                    validator:
                        (value) => AppStrings.translateValidation(
                          context,
                          Validators.validateRequired(value, 'Vehicle type'),
                        ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _licenseNumberController,
                    decoration: InputDecoration(
                      labelText: AppStrings.translate(
                        context,
                        'License Number',
                      ),
                      prefixIcon: Icon(Icons.card_membership),
                    ),
                    validator:
                        (value) => AppStrings.translateValidation(
                          context,
                          Validators.validateRequired(value, 'License number'),
                        ),
                  ),
                ],
                const SizedBox(height: 32),
                CustomButton(
                  text: AppStrings.translate(context, 'Continue'),
                  onPressed: _isSaving ? null : _handleSubmit,
                  isLoading: _isSaving,
                  isFullWidth: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
