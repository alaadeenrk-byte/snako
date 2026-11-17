import 'package:flutter/material.dart';
import 'package:shared_widgets/shared_widgets.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart' as models;
import '../../providers/driver_provider.dart';

class VehicleSettingsScreen extends StatefulWidget {
  const VehicleSettingsScreen({super.key});

  @override
  State<VehicleSettingsScreen> createState() => _VehicleSettingsScreenState();
}

class _VehicleSettingsScreenState extends State<VehicleSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleTypeController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final _vehicleModelController = TextEditingController();
  final _vehicleColorController = TextEditingController();

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadVehicleData();
    });
  }

  void _loadVehicleData() {
    final driver = context.read<DriverProvider>().driver;
    if (driver != null) {
      _vehicleTypeController.text = driver.vehicleType ?? '';
      _licenseNumberController.text = driver.licenseNumber ?? '';
      _vehicleModelController.text = '';
      _vehicleColorController.text = '';
    }
  }

  @override
  void dispose() {
    _vehicleTypeController.dispose();
    _licenseNumberController.dispose();
    _vehicleModelController.dispose();
    _vehicleColorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Vehicle Settings')),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveVehicleSettings,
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
                  labelText: AppStrings.translate(context, 'Vehicle Type'),
                  hintText: AppStrings.translate(
                    context,
                    'e.g., Car, Motorcycle, Bicycle',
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
                controller: _vehicleModelController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Vehicle Model'),
                  hintText: AppStrings.translate(
                    context,
                    'e.g., Toyota Corolla, Honda CBR',
                  ),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your vehicle model',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _vehicleColorController,
                decoration: InputDecoration(
                  labelText: AppStrings.translate(context, 'Vehicle Color'),
                  hintText: AppStrings.translate(
                    context,
                    'e.g., Red, Blue, White',
                  ),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppStrings.translateValidation(
                      context,
                      'Please enter your vehicle color',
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
                  hintText: AppStrings.translate(
                    context,
                    'Your driving license number',
                  ),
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

              // Vehicle Status
              Text(
                AppStrings.translate(context, 'Vehicle Status'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.directions_car,
                            color: SnakoColors.harissa,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppStrings.translate(context, 'Vehicle Status'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Consumer<DriverProvider>(
                            builder: (context, driverProvider, child) {
                              final driver = driverProvider.driver;
                              if (driver == null)
                                return const SizedBox.shrink();

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      driver.status ==
                                              models.DriverStatus.available
                                          ? SnakoColors.mintTea
                                          : SnakoColors.harissa,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  driver.status == models.DriverStatus.available
                                      ? AppStrings.translate(
                                        context,
                                        'Available',
                                      )
                                      : AppStrings.translate(
                                        context,
                                        'Offline',
                                      ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.translate(
                          context,
                          'Your vehicle is currently available for delivery orders. You can toggle this status from the main dashboard.',
                        ),
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Save Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveVehicleSettings,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child:
                      _isLoading
                          ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                          : Text(
                            AppStrings.translate(
                              context,
                              'Save Vehicle Settings',
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveVehicleSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final driverProvider = context.read<DriverProvider>();
      final driver = driverProvider.driver;

      if (driver != null) {
        final updatedDriver = driver.copyWith(
          vehicleType: _vehicleTypeController.text.trim(),
          licenseNumber: _licenseNumberController.text.trim(),
          updatedAt: DateTime.now(),
        );

        await driverProvider.updateDriver(updatedDriver);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.translate(
                  context,
                  'Vehicle settings updated successfully!',
                ),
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
                'Failed to update vehicle settings: {error}',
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
