import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_session.dart';
import 'web_system_notifications.dart';

/// What device this is, for the admin panel's device filters:
/// `kind` app or web, `os` android / ios / windows / macos / linux / other,
/// and for the web the `browser` and whether it was opened from the Home
/// Screen.
abstract final class DeviceProfile {
  static Map<String, Object?> current() {
    if (kIsWeb) return {'kind': 'web', ...webDeviceDetails()};
    final os = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      _ => 'other',
    };
    return {'kind': 'app', 'os': os};
  }

  static bool _recorded = false;

  /// Saves this device on the signed-in account, once per app start.
  static Future<void> recordForAccount() async {
    if (_recorded || AdminSession.active) return;
    _recorded = true;
    try {
      await FirebaseFunctions.instanceFor(
        region: 'europe-west1',
      ).httpsCallable('recordDevice').call({
        'device': current(),
        'deviceKey': await _deviceKey(),
      });
    } catch (error) {
      _recorded = false;
      debugPrint('Could not record this device: $error');
    }
  }

  /// A random name for this phone or browser, kept on the device.
  static Future<String> _deviceKey() async {
    const key = 'snako.deviceKey';
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(key);
    if (saved != null && saved.length >= 8) return saved;
    final random = Random.secure();
    const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final value =
        List.generate(20, (_) => letters[random.nextInt(letters.length)]).join();
    await prefs.setString(key, value);
    return value;
  }
}
