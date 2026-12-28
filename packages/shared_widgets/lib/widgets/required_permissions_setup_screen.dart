import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

import 'web_push_help.dart';

/// Required first-run setup for newly registered Snako accounts.
class RequiredPermissionsSetupScreen extends StatefulWidget {
  final String userId;
  final VoidCallback onCompleted;
  final VoidCallback onSignOut;

  const RequiredPermissionsSetupScreen({
    super.key,
    required this.userId,
    required this.onCompleted,
    required this.onSignOut,
  });

  @override
  State<RequiredPermissionsSetupScreen> createState() =>
      _RequiredPermissionsSetupScreenState();
}

class _RequiredPermissionsSetupScreenState
    extends State<RequiredPermissionsSetupScreen> {
  final _location = LocationService();
  bool _notificationsAllowed = false;
  String _notificationState = 'default';
  bool _locationAllowed = false;
  bool _working = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refreshPermissions();
  }

  Future<void> _refreshPermissions() async {
    final notification = await DeviceNotificationService.statusForUser(
      widget.userId,
    );
    final location = await _location.checkPermission();
    if (!mounted) return;
    setState(() {
      _notificationState = notification;
      _notificationsAllowed = notification == 'granted';
      _locationAllowed =
          location == LocationPermission.whileInUse ||
          location == LocationPermission.always;
    });
  }

  Future<void> _allowNotifications() async {
    // Things only the user can fix outside Snako (iPhone Home Screen,
    // blocked in settings): show the steps instead of asking again.
    if (WebPushHelp.needsHelp(_notificationState) &&
        _notificationState != 'denied') {
      await WebPushHelp.show(
        context,
        _notificationState,
        onRetry: _refreshPermissions,
      );
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    final result = await DeviceNotificationService.requestPermissionAndRegister(
      widget.userId,
    );
    if (!mounted) return;
    setState(() {
      _notificationState = result;
      _notificationsAllowed = result == 'granted';
      _working = false;
      if (!_notificationsAllowed && WebPushHelp.needsHelp(result)) {
        _error = WebPushHelp.shortText(context, result);
      } else if (!_notificationsAllowed) {
        _error =
            result == 'denied'
                ? AppStrings.translate(
                  context,
                  'Notifications are blocked for Snako in your browser or device settings. Allow them there, then retry.',
                )
                : AppStrings.translate(
                  context,
                  'Snako could not enable notifications on this device. Check the app or browser settings and retry.',
                );
      }
    });
    if (WebPushHelp.needsHelp(result)) {
      await WebPushHelp.show(context, result, onRetry: _refreshPermissions);
    }
  }

  Future<void> _allowLocation() async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      // Ask only when not allowed yet: on iPhone, asking again while location
      // is already allowed can wait forever for an answer that never comes.
      var permission = await _location.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        permission = await _location.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw StateError('Location access was not granted.');
      }
      // Permission is all this step needs (coordinates are not stored here).
      // Warm up location in the background so later map screens get a fix
      // sooner, without making the user wait for GPS on this screen.
      unawaited(
        _location.getCurrentPosition().then((_) {}, onError: (_) {}),
      );
      if (!mounted) return;
      setState(() {
        _locationAllowed = true;
        _working = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locationAllowed = false;
        _working = false;
        _error = AppStrings.translate(
          context,
          'Location access is required. Allow it in your browser or device settings, then retry.',
        );
      });
      // On the web only the user can unblock it: show the steps.
      if (kIsWeb) {
        await WebPushHelp.show(
          context,
          'location-denied',
          onRetry: _refreshPermissions,
        );
      }
    }
  }

  Future<void> _continue() async {
    if (!_notificationsAllowed || !_locationAllowed || _working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await DeviceNotificationService.completePermissionSetup();
      if (!mounted) return;
      widget.onCompleted();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _working = false;
        _error = AppStrings.translate(
          context,
          'Snako could not save setup. Check your connection and retry.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _notificationsAllowed && _locationAllowed;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.translate(context, 'Set up Snako')),
        actions: [
          TextButton(
            onPressed: widget.onSignOut,
            child: Text(AppStrings.translate(context, 'Sign out')),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              const Icon(Icons.location_on_outlined, size: 54),
              const SizedBox(height: 16),
              Text(
                AppStrings.translate(
                  context,
                  'Allow Snako to work on this device',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.translate(
                  context,
                  'Snako needs notifications for your orders and location for delivery. The app works only after you allow both.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _permissionRow(
                icon: Icons.notifications_active_outlined,
                title: AppStrings.translate(context, 'Notifications'),
                allowed: _notificationsAllowed,
                onPressed: _allowNotifications,
                help:
                    WebPushHelp.needsHelp(_notificationState)
                        ? WebPushHelp.shortText(context, _notificationState)
                        : null,
              ),
              const SizedBox(height: 12),
              _permissionRow(
                icon: Icons.my_location,
                title: AppStrings.translate(context, 'Location'),
                allowed: _locationAllowed,
                onPressed: _allowLocation,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => playAlertSound(),
                icon: const Icon(Icons.volume_up_outlined),
                label: Text(
                  AppStrings.translate(context, 'Test the Snako order sound'),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: ready && !_working ? _continue : null,
                child: Text(
                  AppStrings.translate(
                    context,
                    _working ? 'Saving…' : 'Continue to Snako',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionRow({
    required IconData icon,
    required String title,
    required bool allowed,
    required VoidCallback onPressed,
    String? help,
  }) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          help ??
              AppStrings.translate(
                context,
                allowed ? 'Allowed on this device' : 'Required',
              ),
        ),
        trailing:
            allowed
                ? const Icon(Icons.check_circle, color: Colors.green)
                : TextButton(
                  onPressed: _working ? null : onPressed,
                  child: Text(
                    AppStrings.translate(
                      context,
                      _working
                          ? 'Please wait…'
                          : help != null
                          ? 'How?'
                          : 'Allow',
                    ),
                  ),
                ),
        onTap: allowed || _working ? null : onPressed,
      ),
    );
  }
}
