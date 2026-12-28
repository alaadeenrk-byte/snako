// Full new-customer journey inside the real app, against the local Firebase
// emulators (never production): sign up, permissions, every tab, add a
// delivery address with the Google map and the phone's location.
// See restaurant_app/integration_test/e2e_test.dart for flags.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:customer_app/main.dart' as app;

import 'e2e_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new customer: sign up, permissions, address with location', (
    tester,
  ) async {
    final e = E2E(tester, 'customer');
    final email =
        'e2e.customer.${DateTime.now().millisecondsSinceEpoch}@snako.test';

    app.main();
    // First open: a language choice, or straight to the guest home page.
    await e.waitForAny(['English', 'What do you want to eat?', 'Sign Up'],
        seconds: 40);
    if (e.has('English')) await e.tap('English');
    await e.waitForAny(['What do you want to eat?', 'Sign Up'], seconds: 30);
    await e.shot('guest_home');
    if (!e.has('Sign Up')) {
      await tester.tap(find.text('Sign in').first);
      await e.pumpFor(3);
    }
    await e.waitFor('Sign Up');
    await e.tap('Sign Up');

    await e.waitFor('Create Your Account');
    await e.enter('Full Name', 'E2E Test Customer');
    await e.enter('Email', email);
    await e.enter('Phone Number', '0771234567');
    await e.enter('Password', e2ePassword);
    await e.enter('Confirm Password', e2ePassword);
    await e.shot('register_filled');
    await e.tap('Create Account');

    await e.waitForAny(['Continue to Snako', 'My orders'], seconds: 40);
    await e.passPermissionScreen();

    await e.waitFor('My orders', seconds: 40);
    await e.pumpFor(4);
    await e.shot('home');

    for (final tab in ['Restaurants', 'Cart', 'My orders', 'Profile']) {
      await e.tap(tab);
      await e.pumpFor(3);
      e.expectNone(['Something went wrong']);
      await e.shot('tab_$tab');
    }

    // Profile > Addresses > add with the map and current location.
    await e.tap('Addresses');
    await e.waitForAny(['No addresses saved', 'Addresses']);
    await tester.tap(find.byType(FloatingActionButton));
    await e.pumpFor(4);
    await e.waitFor('Use my current location', seconds: 20);
    expect(find.byType(GoogleMap), findsOneWidget);
    await e.enter('Address Title (e.g., Home, Work)', 'Home');
    await e.shot('map_picker');
    await e.tap('Use my current location');
    await e.pumpFor(15);
    e.expectNone([
      'not allowed to use your location',
      'Location (GPS) is off',
      'Could not find your position',
    ]);
    await fillAddressIfEmpty(e, 'Rue Didouche Mourad, Algiers');
    await e.shot('map_located');
    await e.tap('Confirm address');
    await e.waitForAny(['Address added successfully!', 'Default'], seconds: 20);
    await e.shot('address_saved');
  });
}
