// Full new-partner journey inside the real app, against the local Firebase
// emulators (never production). Run on a device or simulator with:
//   flutter test integration_test/e2e_test.dart -d <device> \
//     --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=AUTH_EMULATOR_PORT=9199 \
//     --dart-define=FIRESTORE_EMULATOR_PORT=8186 --dart-define=FUNCTIONS_EMULATOR_PORT=5011
// The device's location must be allowed for the app and set to Algiers.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:restaurant_app/main.dart' as app;

import 'e2e_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new partner: sign up, permissions, approval, store location', (
    tester,
  ) async {
    final e = E2E(tester, 'partner');
    final email =
        'e2e.partner.${DateTime.now().millisecondsSinceEpoch}@snako.test';

    app.main();
    await e.waitFor('English', seconds: 40);
    await e.tap('English');

    await e.waitFor('Sign Up', seconds: 30);
    await e.shot('login');
    await e.tap('Sign Up');

    await e.waitFor('Create Restaurant Account');
    await e.enter('Restaurant Name', 'E2E Test Pizza');
    await e.enter('Email', email);
    await e.enter('Phone Number', '0551234567');
    await e.enter('Password', e2ePassword);
    await e.enter('Confirm Password', e2ePassword);
    await e.shot('register_filled');
    await e.tap('Create Restaurant Account');

    // Permission setup (notifications + location), then approval.
    await e.waitForAny([
      'Continue to Snako',
      'Account approval',
      'Complete Setup',
    ], seconds: 40);
    await e.passPermissionScreen();

    await e.waitForAny(['Account approval', 'Complete Setup'], seconds: 40);
    if (e.has('Account approval')) {
      await e.shot('pending_approval');
      await approveInEmulator(FirebaseAuth.instance.currentUser!.uid);
      await e.tap('Check approval status');
    }

    // Store setup with the Google map picker and the phone's location.
    await e.waitFor('Complete Setup', seconds: 40);
    await e.shot('setup');
    await e.enter('Description', 'Wood-fired pizza for the e2e test.');
    await e.tap('Tap to choose on Google Maps');
    await e.waitFor('Use my current location', seconds: 20);
    expect(find.byType(GoogleMap), findsOneWidget);
    await e.pumpFor(4);
    await e.shot('map_picker');
    await e.tap('Use my current location');
    await e.pumpFor(15);
    e.expectNone([
      'not allowed to use your location',
      'Location (GPS) is off',
      'Could not find your position',
    ]);
    await fillAddressIfEmpty(e, '12 Rue Larbi Ben M\'hidi, Algiers');
    await e.shot('map_located');
    await e.tap('Confirm address');
    await e.waitFor('Complete Setup');
    await e.tap('Complete Setup');

    // The partner reaches the main app.
    await e.pumpFor(10);
    e.dump('after setup');
    e.expectNone([
      'Complete Setup',
      'Registration failed',
      'Something went wrong',
    ]);
    await e.shot('home');
  });
}
