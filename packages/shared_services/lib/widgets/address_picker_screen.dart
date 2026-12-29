import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_utils/shared_utils.dart';

import '../services/google_maps_service.dart';
import '../services/places_service.dart';

/// What the address picker returns.
class PickedAddress {
  final String title;
  final String address;
  final double latitude;
  final double longitude;

  const PickedAddress({
    required this.title,
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

/// Full-screen address picker backed by Google Maps: search with Google's
/// suggestions, use the current location, or tap the map to move the pin.
class AddressPickerScreen extends StatefulWidget {
  final String? initialTitle;
  final String? initialAddress;
  final double? initialLatitude;
  final double? initialLongitude;

  /// Shows a name field (Home, Work...) for saved customer addresses.
  final bool askTitle;

  const AddressPickerScreen({
    super.key,
    this.initialTitle,
    this.initialAddress,
    this.initialLatitude,
    this.initialLongitude,
    this.askTitle = false,
  });

  static Future<PickedAddress?> open(
    BuildContext context, {
    String? initialTitle,
    String? initialAddress,
    double? initialLatitude,
    double? initialLongitude,
    bool askTitle = false,
  }) {
    return Navigator.of(context).push<PickedAddress>(
      MaterialPageRoute(
        builder:
            (_) => AddressPickerScreen(
              initialTitle: initialTitle,
              initialAddress: initialAddress,
              initialLatitude: initialLatitude,
              initialLongitude: initialLongitude,
              askTitle: askTitle,
            ),
      ),
    );
  }

  @override
  State<AddressPickerScreen> createState() => _AddressPickerScreenState();
}

class _AddressPickerScreenState extends State<AddressPickerScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _searchController;
  late final TextEditingController _addressController;
  final _searchFocus = FocusNode();

  GoogleMapController? _mapController;
  LatLng? _pin;
  String _sessionToken = PlacesService.newSessionToken();
  List<PlaceSuggestion> _suggestions = const [];
  Timer? _debounce;
  bool _searching = false;
  bool _locating = false;
  String? _error;
  LocationProblem? _locationProblem;
  // The message [_locationProblem] belongs to; another error replaces it.
  String? _locationError;
  // Only the latest search may change the list or the spinner.
  int _searchRun = 0;

  String get _language =>
      Localizations.localeOf(context).languageCode == 'ar' ? 'ar' : 'fr';

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _searchController = TextEditingController();
    _addressController = TextEditingController(
      text: widget.initialAddress ?? '',
    );
    final lat = widget.initialLatitude;
    final lng = widget.initialLongitude;
    if (lat != null && lng != null && (lat != 0 || lng != 0)) {
      _pin = LatLng(lat, lng);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleController.dispose();
    _searchController.dispose();
    _addressController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    final run = ++_searchRun;
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted || run != _searchRun) return;
      if (text.trim().length < 2) {
        setState(() {
          _suggestions = const [];
          _searching = false;
        });
        return;
      }
      setState(() => _searching = true);
      try {
        final results = await PlacesService.autocomplete(
          text,
          sessionToken: _sessionToken,
          languageCode: _language,
          nearLatitude: _pin?.latitude,
          nearLongitude: _pin?.longitude,
        );
        if (!mounted || run != _searchRun) return;
        setState(() {
          _suggestions = results;
          _error = null;
        });
      } catch (_) {
        if (!mounted || run != _searchRun) return;
        setState(
          () =>
              _error = AppStrings.translate(
                context,
                'Address search is unavailable. Check your connection.',
              ),
        );
      } finally {
        if (mounted && run == _searchRun) setState(() => _searching = false);
      }
    });
  }

  Future<void> _pickSuggestion(PlaceSuggestion suggestion) async {
    _searchFocus.unfocus();
    _searchRun++;
    _debounce?.cancel();
    setState(() {
      _searching = false;
      _suggestions = const [];
      _searchController.text = suggestion.fullText;
    });
    try {
      final place = await PlacesService.details(
        suggestion.placeId,
        sessionToken: _sessionToken,
        languageCode: _language,
      );
      _sessionToken = PlacesService.newSessionToken();
      if (!mounted) return;
      _movePin(LatLng(place.latitude, place.longitude), address: place.address);
    } catch (_) {
      if (!mounted) return;
      setState(
        () =>
            _error = AppStrings.translate(
              context,
              'Could not load this address. Try another one.',
            ),
      );
    }
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _error = null;
      _locationProblem = null;
    });
    try {
      final lookup = await GoogleMapsService.locate();
      if (!mounted) return;
      final position = lookup.position;
      if (position == null) {
        final problem = lookup.problem ?? LocationProblem.notFound;
        setState(() {
          _locationProblem = problem;
          _error =
              _locationError = AppStrings.translate(context, switch (problem) {
                LocationProblem.serviceOff =>
                  'Location (GPS) is off on this phone. Turn it on, then try again.',
                LocationProblem.denied =>
                  kIsWeb
                      ? 'Location is blocked for this website. Allow it in your browser settings, then try again.'
                      : 'Snako is not allowed to use your location. Tap Allow, then try again.',
                LocationProblem.deniedForever =>
                  'Location is blocked for Snako. Open settings > Permissions > Location > Allow.',
                LocationProblem.notFound =>
                  'Could not find your position. Go near a window or search your address above.',
              });
        });
        return;
      }
      await _movePin(LatLng(position.latitude, position.longitude));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// The button under a location problem: the settings page that fixes it.
  Widget? _locationFixButton() {
    final (
      String label,
      Future<void> Function() action,
    ) = switch (_locationProblem) {
      LocationProblem.serviceOff when !kIsWeb => (
        'Turn on location',
        () async => GoogleMapsService.openLocationSettings(),
      ),
      LocationProblem.deniedForever when !kIsWeb => (
        'Open settings',
        () async => GoogleMapsService.openAppSettings(),
      ),
      LocationProblem.denied when !kIsWeb => ('Allow', _useMyLocation),
      LocationProblem.notFound => ('Try again', _useMyLocation),
      _ => ('', () async {}),
    };
    if (label.isEmpty) return null;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: _locating ? null : action,
        icon: const Icon(Icons.my_location, size: 18),
        label: Text(AppStrings.translate(context, label)),
      ),
    );
  }

  /// Moves the pin; without [address], looks up the nearest one.
  Future<void> _movePin(LatLng point, {String? address}) async {
    setState(() {
      _pin = point;
      _error = null;
      if (address != null) _addressController.text = address;
    });
    // Not awaited: when the map cannot load, the animation never finishes
    // and the button would spin forever.
    _mapController
        ?.animateCamera(CameraUpdate.newLatLngZoom(point, 17))
        .catchError((_) {});
    if (address != null) return;
    try {
      final near = await PlacesService.addressNear(
        point.latitude,
        point.longitude,
        languageCode: _language,
      );
      if (near != null && mounted && _pin == point) {
        setState(() => _addressController.text = near);
      }
    } catch (_) {}
  }

  void _confirm() {
    final pin = _pin;
    final address = _addressController.text.trim();
    if (pin == null || address.isEmpty) {
      setState(
        () =>
            _error = AppStrings.translate(
              context,
              'Search for your address or tap the map to place the pin.',
            ),
      );
      return;
    }
    if (widget.askTitle && _titleController.text.trim().isEmpty) {
      setState(
        () =>
            _error = AppStrings.translate(
              context,
              'Give this address a name, like Home or Work.',
            ),
      );
      return;
    }
    Navigator.of(context).pop(
      PickedAddress(
        title: _titleController.text.trim(),
        address: address,
        latitude: pin.latitude,
        longitude: pin.longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start =
        _pin ??
        const LatLng(MapsConfig.defaultLatitude, MapsConfig.defaultLongitude);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Choose address')),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder:
              (context, box) => _fitHeight(
                box,
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Column(
                        children: [
                          if (widget.askTitle) ...[
                            TextField(
                              controller: _titleController,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: AppStrings.translate(
                                  context,
                                  'Address Title (e.g., Home, Work)',
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            onChanged: _onSearchChanged,
                            decoration: InputDecoration(
                              hintText: AppStrings.translate(
                                context,
                                'Search on Google Maps',
                              ),
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon:
                                  _searching
                                      ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                      : null,
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: _locating ? null : _useMyLocation,
                              icon:
                                  _locating
                                      ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                      : const Icon(Icons.my_location),
                              label: Text(
                                AppStrings.translate(
                                  context,
                                  'Use my current location',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: start,
                              zoom: _pin == null ? 12 : 17,
                            ),
                            onMapCreated:
                                (controller) => _mapController = controller,
                            onTap: (point) {
                              _searchFocus.unfocus();
                              _movePin(point);
                            },
                            markers: {
                              if (_pin != null)
                                Marker(
                                  markerId: const MarkerId('picked'),
                                  position: _pin!,
                                  draggable: true,
                                  onDragEnd: _movePin,
                                ),
                            },
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: true,
                          ),
                          if (_suggestions.isNotEmpty)
                            Positioned(
                              left: 16,
                              right: 16,
                              top: 0,
                              child: Material(
                                elevation: 6,
                                borderRadius: BorderRadius.circular(12),
                                color: theme.colorScheme.surface,
                                child: ListView(
                                  shrinkWrap: true,
                                  padding: EdgeInsets.zero,
                                  children: [
                                    for (final suggestion in _suggestions)
                                      ListTile(
                                        leading: const Icon(
                                          Icons.place_outlined,
                                        ),
                                        title: Text(suggestion.mainText),
                                        subtitle:
                                            suggestion.secondaryText.isEmpty
                                                ? null
                                                : Text(
                                                  suggestion.secondaryText,
                                                ),
                                        onTap:
                                            () => _pickSuggestion(suggestion),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Text(
                                        'Google',
                                        textAlign: TextAlign.end,
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _addressController,
                            maxLines: 2,
                            minLines: 1,
                            decoration: InputDecoration(
                              labelText: AppStrings.translate(
                                context,
                                'Address (add building, floor or landmark)',
                              ),
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _error!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                            if (_error == _locationError)
                              if (_locationFixButton() case final button?)
                                button,
                          ],
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _confirm,
                            icon: const Icon(Icons.check),
                            label: Text(
                              AppStrings.translate(context, 'Confirm address'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ),
      ),
    );
  }

  /// On a short screen (or with the keyboard open) the form, map and Confirm
  /// button do not fit: scroll instead of hiding the Confirm button.
  Widget _fitHeight(BoxConstraints box, Widget content) {
    const minHeight = 640.0;
    if (!box.hasBoundedHeight || box.maxHeight >= minHeight) return content;
    return SingleChildScrollView(
      child: SizedBox(height: minHeight, child: content),
    );
  }
}
