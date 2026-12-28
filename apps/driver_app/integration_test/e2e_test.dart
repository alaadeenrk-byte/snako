// Full new-driver journey inside the real app, against the local Firebase
// emulators (never production): sign up, permissions, approval, go online
// with live GPS. See restaurant_app/integration_test/e2e_test.dart for flags.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:driver_app/main.dart' as app;

import 'e2e_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new driver: sign up, permissions, approval, go online', (
    tester,
  ) async {
    final e = E2E(tester, 'driver');
    final email =
        'e2e.driver.${DateTime.now().millisecondsSinceEpoch}@snako.test';

    app.main();
    await e.waitFor('English', seconds: 40);
    await e.tap('English');

    await e.waitFor('Sign Up', seconds: 30);
    await e.shot('login');
    await e.tap('Sign Up');

    await e.waitFor('Create Driver Account');
    await e.enter('Full Name', 'E2E Test Driver');
    await e.enter('Email', email);
    await e.enter('Phone Number', '0661234567');
    // Vehicle type dropdown.
    await e.tap('Vehicle Type');
    await e.pumpFor(1);
    await e.tap('Motorcycle');
    await e.enter('License Number', 'E2E-123456');
    await e.enter('Password', e2ePassword);
    await e.enter('Confirm Password', e2ePassword);
    await e.shot('register_filled');
    await e.tap('Create Driver Account');

    await e.waitForAny([
      'Continue to Snako',
      'Account approval',
      'Driver Dashboard',
    ], seconds: 40);
    await e.passPermissionScreen();

    await e.waitForAny(['Account approval', 'Driver Dashboard'], seconds: 40);
    if (e.has('Account approval')) {
      await e.shot('pending_approval');
      await approveInEmulator(FirebaseAuth.instance.currentUser!.uid);
      await e.tap('Check approval status');
    }

    await e.waitFor('Driver Dashboard', seconds: 40);
    await e.pumpFor(4);

    // A new driver starts online (manual mode) and must be available.
    await e.waitFor('Available for orders', seconds: 30);
    await e.shot('dashboard_online');
    final toggle = find.byType(Switch);
    expect(toggle, findsWidgets);

    // Switch off, then back on.
    await tester.tap(toggle.first);
    await e.pumpFor(6);
    await e.waitFor('Offline');
    e.dump('after going offline');
    await e.shot('dashboard_offline');
    await tester.tap(find.byType(Switch).first);
    await e.pumpFor(10);
    await e.waitFor('Available for orders');
    e.expectNone(['Could not save', 'Something went wrong']);
    e.dump('after going online again');

    // Every tab opens.
    for (final tab in ['Available', 'My Orders', 'Profile', 'Dashboard']) {
      await e.tap(tab);
      await e.pumpFor(3);
      e.expectNone(['Something went wrong']);
      await e.shot('tab_$tab');
    }
  });
}
