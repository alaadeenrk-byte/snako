import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_services/shared_services.dart';

import 'required_permissions_setup_screen.dart';

/// Snako only works with notifications and location allowed on this device.
/// Checks both every time the app opens or comes back to the foreground, and
/// shows the setup screen instead of [child] while either is off, including
/// for accounts that finished setup on another phone or browser.
const bool _emulatorBuild = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

class DevicePermissionGuard extends StatefulWidget {
  final String userId;
  final Widget child;

  const DevicePermissionGuard({
    super.key,
    required this.userId,
    required this.child,
  });

  @override
  State<DevicePermissionGuard> createState() => _DevicePermissionGuardState();
}

class _DevicePermissionGuardState extends State<DevicePermissionGuard>
    with WidgetsBindingObserver {
  bool? _allowed;
  Timer? _recheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AdminSession.admin.addListener(_onAdminSession);
    // Which device this account uses, for the admin panel's filters.
    DeviceProfile.recordForAccount();
    _check();
    // Permissions can be switched off in settings while the app is open.
    _recheck = Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    var allowed = false;
    try {
      final notifications = await DeviceNotificationService.permissionState();
      final location = await Geolocator.checkPermission();
      allowed =
          notifications == 'granted' &&
          (location == LocationPermission.whileInUse ||
              location == LocationPermission.always);
    } catch (_) {}
    if (mounted && allowed != _allowed) setState(() => _allowed = allowed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AdminSession.admin.removeListener(_onAdminSession);
    _recheck?.cancel();
    super.dispose();
  }

  void _onAdminSession() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // An admin setting up the store needs no permissions on this device, and
    // neither do local test builds against the Firebase emulators (production
    // builds never set USE_FIREBASE_EMULATOR).
    if (AdminSession.active || _emulatorBuild) return widget.child;
    final allowed = _allowed;
    if (allowed == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (allowed) return widget.child;
    return RequiredPermissionsSetupScreen(
      userId: widget.userId,
      onCompleted: _check,
      onSignOut: () async {
        await FirebaseAuth.instance.signOut();
        if (context.mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
        }
      },
    );
  }
}
