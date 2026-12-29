// Small helpers for the end-to-end tests (same file in all three apps).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Test-only password for accounts made in the local Auth emulator.
const e2ePassword = 'E2eTest#2026';

const _project = 'food-delivery-mvp-2026';
const _firestorePort = int.fromEnvironment(
  'FIRESTORE_EMULATOR_PORT',
  defaultValue: 8080,
);

/// Marks the account approved, as an admin does, in the Firestore emulator.
Future<void> approveInEmulator(String uid) async {
  await patchEmulatorDoc('users/$uid', {'isApproved': true});
}

/// Writes fields to a Firestore emulator document, bypassing the rules.
Future<void> patchEmulatorDoc(String path, Map<String, bool> fields) async {
  final mask = fields.keys.map((k) => 'updateMask.fieldPaths=$k').join('&');
  final uri = Uri.parse(
    'http://localhost:$_firestorePort/v1/projects/$_project/databases/(default)/documents/$path?$mask',
  );
  final client = HttpClient();
  try {
    final request = await client.openUrl('PATCH', uri);
    request.headers.set('Authorization', 'Bearer owner');
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'fields': {
          for (final f in fields.entries) f.key: {'booleanValue': f.value},
        },
      }),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw StateError('Emulator write failed ${response.statusCode}: $body');
    }
  } finally {
    client.close();
  }
}

class E2E {
  E2E(this.tester, this.app);

  final WidgetTester tester;
  final String app;
  int _shots = 0;
  static bool _surfaceConverted = false;

  Future<void> pumpFor(int seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  bool has(String text) =>
      find.textContaining(text, findRichText: true).evaluate().isNotEmpty;

  Future<void> waitFor(String text, {int seconds = 20}) =>
      waitForAny([text], seconds: seconds);

  Future<String> waitForAny(List<String> texts, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 4; i++) {
      for (final t in texts) {
        if (has(t)) return t;
      }
      await tester.pump(const Duration(milliseconds: 250));
    }
    dump('timeout waiting for $texts');
    fail('[$app] none of $texts appeared within $seconds s');
  }

  Finder _tappable(String text) {
    var matches = find.text(text);
    if (matches.evaluate().isEmpty) matches = find.textContaining(text);
    // Prefer a match inside a button, so a title with the same words is skipped.
    for (final type in [ButtonStyleButton, InkWell, ListTile]) {
      final button = find.ancestor(of: matches, matching: find.byType(type));
      if (button.evaluate().isNotEmpty) return button.last;
    }
    return matches.last;
  }

  Future<void> tap(String text) async {
    final f = _tappable(text);
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f, warnIfMissed: false);
    await pumpFor(2);
    dump('after tapping $text');
  }

  Future<void> enter(String label, String value) async {
    var field = find.widgetWithText(TextFormField, label);
    if (field.evaluate().isEmpty) field = find.widgetWithText(TextField, label);
    if (field.evaluate().isEmpty) {
      dump('no field $label');
      fail('[$app] no field labelled "$label"');
    }
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, value);
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Allows location (and notifications) on the "Set up Snako" screen.
  Future<void> passPermissionScreen() async {
    if (!has('Continue to Snako')) return;
    await shot('permissions');
    // Press every "Allow" and wait for each request to finish (on iPhone,
    // Apple's pop-up is answered by the test machine), up to 2 minutes.
    for (var i = 0; i < 120; i++) {
      if (has('Please wait')) {
        await pumpFor(1);
        continue;
      }
      final allow = find.text('Allow');
      if (allow.evaluate().isNotEmpty) {
        await tester.ensureVisible(allow.first);
        await tester.tap(allow.first, warnIfMissed: false);
        await pumpFor(4);
        continue;
      }
      if (has('Continue to Snako')) break;
      await pumpFor(1);
    }
    await shot('permissions_allowed');
    // Saving calls a cloud function. On a slow test machine the local
    // functions server can take a while the first time: wait while it says
    // "Saving…", and press Continue again if saving failed.
    for (var attempt = 1; attempt <= 3; attempt++) {
      await tap('Continue to Snako');
      await pumpFor(2);
      for (var i = 0; i < 150 && has('Saving…'); i++) {
        await pumpFor(1);
      }
      if (!has('Continue to Snako')) break;
      print('[$app] NOTE: setup not saved yet (attempt $attempt), pressing Continue again');
      await pumpFor(3);
    }
    await pumpFor(4);
  }

  void expectNone(List<String> texts) {
    for (final t in texts) {
      if (has(t)) {
        dump('unexpected "$t"');
        fail('[$app] unexpected "$t" on screen');
      }
    }
  }

  void dump(String label) {
    final texts = <String>{};
    for (final el in find.byType(Text).evaluate()) {
      final w = el.widget as Text;
      final s = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
      if (s.isNotEmpty) texts.add(s.replaceAll('\n', ' '));
    }
    print('[$app] SCREEN ($label): ${texts.take(40).join(' | ')}');
  }

  Future<void> shot(String name) async {
    dump(name);
    _shots++;
    final binding = IntegrationTestWidgetsFlutterBinding.instance;
    try {
      if (Platform.isAndroid && !_surfaceConverted) {
        await binding.convertFlutterSurfaceToImage();
        _surfaceConverted = true;
      }
      await tester.pump();
      await binding.takeScreenshot('${app}_${_shots.toString().padLeft(2, '0')}_$name');
    } catch (error) {
      print('[$app] screenshot $name skipped: $error');
    }
  }
}

const addressLabel = 'Address (add building, floor or landmark)';

/// After "Use my current location": reports whether the street address was
/// filled in automatically, and types one when it was not.
Future<void> fillAddressIfEmpty(E2E e, String fallback) async {
  final field = find.widgetWithText(TextField, addressLabel);
  if (field.evaluate().isEmpty) return;
  String current() =>
      e.tester.widget<TextField>(field.first).controller?.text.trim() ?? '';
  for (var i = 0; i < 45 && current().isEmpty; i++) {
    await e.pumpFor(1);
  }
  final text = current();
  if (text.isEmpty) {
    print('[${e.app}] NOTE: address not filled automatically; typing one');
    await e.enter(addressLabel, fallback);
  } else {
    print('[${e.app}] address filled automatically: $text');
  }
}

/// Taps "Use my current location" and waits until the pin is placed (the
/// address field fills) or the app reports a problem. A GPS fix can fail
/// once, as on a real phone indoors, so it tries up to three times.
Future<void> useCurrentLocation(E2E e) async {
  final field = find.widgetWithText(TextField, addressLabel);
  String current() => field.evaluate().isEmpty
      ? ''
      : e.tester.widget<TextField>(field.first).controller?.text.trim() ?? '';
  for (var attempt = 1; attempt <= 3; attempt++) {
    await e.tap('Use my current location');
    for (var i = 0; i < 60; i++) {
      if (current().isNotEmpty || e.has('Could not find your position')) break;
      await e.pumpFor(1);
    }
    if (!e.has('Could not find your position')) return;
    print('[${e.app}] NOTE: no GPS position on try $attempt; trying again');
  }
}
