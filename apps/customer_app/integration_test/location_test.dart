// Runs inside the real iOS app on the simulator (see ios-testflight.yml).
// Opens the Google Maps address picker, taps "Use my current location" and
// reads the GPS directly, the steps that crashed Snako Partner on iPhone.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_services/shared_services.dart';

// The simulator's location is set to this point before the test.
const _lat = 36.7538;
const _lng = 3.0588;

Future<void> _wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GPS works and reports the simulator position', (tester) async {
    expect(await Geolocator.isLocationServiceEnabled(), isTrue);
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    expect(
      permission,
      anyOf(LocationPermission.whileInUse, LocationPermission.always),
    );
    final position = await Geolocator.getCurrentPosition(
      timeLimit: const Duration(seconds: 30),
    );
    expect(position.latitude, closeTo(_lat, 0.05));
    expect(position.longitude, closeTo(_lng, 0.05));
  });

  testWidgets('map address picker opens and finds the current location', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => AddressPickerScreen.open(context),
                    child: const Text('open picker'),
                  ),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open picker'));
    await _wait(tester, 6);

    // The native Google map is on screen and the app is still alive.
    expect(find.byType(AddressPickerScreen), findsOneWidget);
    expect(find.byType(GoogleMap), findsOneWidget);

    await tester.tap(find.text('Use my current location'));
    await _wait(tester, 15);

    expect(find.byType(AddressPickerScreen), findsOneWidget);
    expect(
      find.textContaining('not allowed to use your location'),
      findsNothing,
    );
    expect(find.textContaining('Location (GPS) is off'), findsNothing);
    expect(find.textContaining('Could not find your position'), findsNothing);
  });
}
