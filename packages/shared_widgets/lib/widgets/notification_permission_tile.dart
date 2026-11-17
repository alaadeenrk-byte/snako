import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

import 'web_push_help.dart';

class NotificationPermissionTile extends StatefulWidget {
  const NotificationPermissionTile({super.key});

  @override
  State<NotificationPermissionTile> createState() =>
      _NotificationPermissionTileState();
}

class _NotificationPermissionTileState
    extends State<NotificationPermissionTile> {
  String _state = 'checking';
  bool _working = false;

  @override
  void initState() {
    super.initState();
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final check =
        userId == null
            ? DeviceNotificationService.permissionState()
            : DeviceNotificationService.statusForUser(userId);
    check.then((value) {
      if (mounted) setState(() => _state = value);
    });
  }

  Future<void> _enable() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || _working) return;
    setState(() => _working = true);
    final value = await DeviceNotificationService.requestPermissionAndRegister(
      userId,
    );
    if (mounted)
      setState(() {
        _state = value;
        _working = false;
      });
  }

  @override
  Widget build(BuildContext context) {
    // Not the admin's device during a store setup.
    if (AdminSession.active) return const SizedBox.shrink();
    final enabled = _state == 'granted';
    final blocked = _state == 'denied';
    final description = switch (_state) {
      'granted' => 'Enabled on this device',
      'denied' => 'Blocked in browser settings. Allow Snako, then tap Retry.',
      'unsupported' => 'Notifications are not supported here',
      'setup-required' => 'Push setup is incomplete for this web app',
      'error' => 'Could not register this device. Tap to retry.',
      'checking' => 'Checking this device…',
      _ => 'Get Snako updates in your notification tray',
    };
    final needsHelp = WebPushHelp.needsHelp(_state);
    return ListTile(
      leading: Icon(
        enabled ? Icons.notifications_active : Icons.notifications_outlined,
        color: enabled ? Colors.green : null,
      ),
      title: const Text('Device notifications'),
      subtitle: Text(
        needsHelp ? WebPushHelp.shortText(context, _state) : description,
      ),
      trailing:
          enabled
              ? const Icon(Icons.check_circle, color: Colors.green)
              : needsHelp && !blocked
              ? TextButton(
                onPressed: _showBlockedHelp,
                child: Text(AppStrings.translate(context, 'How?')),
              )
              : blocked
              ? TextButton(
                onPressed: _working ? null : _enable,
                child: Text(_working ? 'Checking…' : 'Retry'),
              )
              : _state == 'unsupported' || _state == 'setup-required'
              ? null
              : TextButton(
                onPressed: _working ? null : _enable,
                child: Text(_working ? 'Enabling…' : 'Enable'),
              ),
      onTap:
          blocked || needsHelp
              ? _showBlockedHelp
              : !enabled &&
                  _state != 'unsupported' &&
                  _state != 'setup-required'
              ? _enable
              : null,
    );
  }

  /// Steps to allow notifications outside Snako (iPhone Home Screen,
  /// iPhone Settings or the browser's site settings).
  void _showBlockedHelp() {
    WebPushHelp.show(context, _state, onRetry: _recheck);
  }

  Future<void> _recheck() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final value =
        userId == null
            ? await DeviceNotificationService.permissionState()
            : await DeviceNotificationService.requestPermissionAndRegister(
              userId,
            );
    if (mounted) setState(() => _state = value);
  }
}
