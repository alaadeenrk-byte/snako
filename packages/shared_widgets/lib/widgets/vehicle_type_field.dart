import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

/// The vehicles a Snako driver can choose. The English name is what is
/// saved; the app shows it in the driver's language.
const List<({String value, IconData icon})> vehicleTypes = [
  (value: 'Motorcycle', icon: Icons.two_wheeler),
  (value: 'Scooter', icon: Icons.moped),
  (value: 'Car', icon: Icons.directions_car),
  (value: 'Bicycle', icon: Icons.pedal_bike),
  (value: 'Electric scooter', icon: Icons.electric_scooter),
  (value: 'Van', icon: Icons.airport_shuttle),
  (value: 'Truck', icon: Icons.local_shipping),
  (value: 'Tricycle', icon: Icons.electric_rickshaw),
  (value: 'On foot', icon: Icons.directions_walk),
  (value: 'Other', icon: Icons.more_horiz),
];

/// Vehicle type as a dropdown instead of free text. It reads and writes
/// [controller], so the screens that save the form do not change. A value
/// typed before the dropdown existed (for example "moto") is matched to the
/// list when possible, otherwise it stays selectable as it was.
class VehicleTypeField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration? decoration;

  const VehicleTypeField({
    super.key,
    required this.controller,
    this.decoration,
  });

  @override
  State<VehicleTypeField> createState() => _VehicleTypeFieldState();
}

/// The known vehicle for a typed value ("moto" -> "Motorcycle"), or null.
String? normalizeVehicleType(String text) {
  final t = text.trim().toLowerCase();
  if (t.isEmpty) return null;
  for (final v in vehicleTypes) {
    if (v.value.toLowerCase() == t) return v.value;
  }
  const aliases = {
    'moto': 'Motorcycle',
    'motorbike': 'Motorcycle',
    'motocycle': 'Motorcycle',
    'دراجة نارية': 'Motorcycle',
    'موتو': 'Motorcycle',
    'voiture': 'Car',
    'سيارة': 'Car',
    'velo': 'Bicycle',
    'vélo': 'Bicycle',
    'bike': 'Bicycle',
    'bycle': 'Bicycle',
    'دراجة': 'Bicycle',
    'سكوتر': 'Scooter',
  };
  return aliases[t];
}

/// A vehicle to show to people: the known name, or the text as typed.
String vehicleTypeLabel(String text) => normalizeVehicleType(text) ?? text;

class _VehicleTypeFieldState extends State<VehicleTypeField> {
  static String? _known(String text) => normalizeVehicleType(text);

  @override
  void initState() {
    super.initState();
    _normalize();
    // Screens often fill the controller after the first frame (saved
    // profile loaded later): follow it so the saved vehicle shows.
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _normalize() {
    final known = _known(widget.controller.text);
    if (known != null && known != widget.controller.text) {
      widget.controller.text = known;
    }
  }

  void _onText() {
    if (!mounted) return;
    _normalize();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final current = widget.controller.text.trim();
    final legacy =
        current.isNotEmpty && !vehicleTypes.any((v) => v.value == current);
    return DropdownButtonFormField<String>(
      // Rebuilt with the new value when the controller changes from outside.
      key: ValueKey(current),
      initialValue: current.isEmpty ? null : current,
      isExpanded: true,
      decoration:
          widget.decoration ??
          InputDecoration(
            labelText: tr('Vehicle Type'),
            prefixIcon: const Icon(Icons.directions_car),
          ),
      hint: Text(tr('Choose your vehicle')),
      items: [
        for (final v in vehicleTypes)
          DropdownMenuItem(
            value: v.value,
            child: Row(
              children: [
                Icon(v.icon, size: 20),
                const SizedBox(width: 10),
                Text(tr(v.value)),
              ],
            ),
          ),
        if (legacy) DropdownMenuItem(value: current, child: Text(current)),
      ],
      onChanged: (value) {
        if (value == null) return;
        widget.controller.text = value;
      },
      validator:
          (value) =>
              value == null || value.trim().isEmpty
                  ? tr('Please choose your vehicle')
                  : null,
    );
  }
}
