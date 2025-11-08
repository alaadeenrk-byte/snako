import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Simple test screen to verify Google Maps is working
class NavigationScreenTest extends StatefulWidget {
  const NavigationScreenTest({super.key});

  @override
  State<NavigationScreenTest> createState() => _NavigationScreenTestState();
}

class _NavigationScreenTestState extends State<NavigationScreenTest> {
  GoogleMapController? _mapController;
  bool _mapReady = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Map Test'),
      ),
      body: Stack(
        children: [
          // Simple Google Map test
          GoogleMap(
            onMapCreated: (GoogleMapController controller) {
              print('✅ TEST: GoogleMap created successfully!');
              setState(() {
                _mapController = controller;
                _mapReady = true;
              });
            },
            initialCameraPosition: const CameraPosition(
              target: LatLng(46.0725, 18.2308), // Pécs, Hungary
              zoom: 13,
            ),
            markers: {
              const Marker(
                markerId: MarkerId('test_marker'),
                position: LatLng(46.0725, 18.2308),
                infoWindow: InfoWindow(title: 'Test Location'),
              ),
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            mapType: MapType.normal,
            compassEnabled: true,
            zoomControlsEnabled: true,
          ),
          // Status indicator
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _mapReady ? '✅ Map is Ready!' : '⏳ Loading map...',
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}









