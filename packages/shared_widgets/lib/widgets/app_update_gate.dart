import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/snako_theme.dart';

/// Android APKs installed from the Snako website do not update themselves.
/// On open, the app reads /download/version.json from the customer site and,
/// when it lists a newer build for [app] ('customer', 'driver' or 'partner'),
/// shows a banner whose button downloads the new APK. Web builds skip this.
class AppUpdateGate extends StatefulWidget {
  final String app;
  final Widget child;

  const AppUpdateGate({super.key, required this.app, required this.child});

  static const versionUrl =
      'https://food-delivery-mvp-2026-customer.web.app/download/version.json';

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate> {
  String? _downloadUrl;
  bool _dismissed = false;
  StreamSubscription<User?>? _auth;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _check();
      // Again after signing in: test builds depend on the account.
      _auth = FirebaseAuth.instance
          .authStateChanges()
          .skip(1)
          .listen((_) => _check());
    }
  }

  @override
  void dispose() {
    _auth?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final installed = int.tryParse(info.buildNumber) ?? 0;
      final response = await http
          .get(Uri.parse(AppUpdateGate.versionUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body);
      if (data is! Map) return;
      // Test builds: only the accounts listed under "testers" see them, e.g.
      // {"testers": {"emails": ["a@b.c"], "partner": {"build": 24, "url": …}}}.
      final email = FirebaseAuth.instance.currentUser?.email?.toLowerCase();
      final testers = data['testers'];
      final isTester =
          email != null &&
          testers is Map &&
          testers['emails'] is List &&
          (testers['emails'] as List).any(
            (e) => '$e'.toLowerCase().trim() == email,
          );
      for (final entry in [
        if (isTester) testers[widget.app],
        data[widget.app],
      ]) {
        if (entry is! Map) continue;
        final latest = (entry['build'] as num?)?.toInt() ?? 0;
        final url = entry['url'] as String?;
        if (latest > installed && url != null) {
          if (mounted) setState(() => _downloadUrl = url);
          return;
        }
      }
    } catch (_) {
      // No connection or no version file: try again next time the app opens.
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = _downloadUrl;
    if (url == null || _dismissed) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: SafeArea(
            child: Material(
              elevation: 8,
              color: SnakoColors.cafeNoir,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    const Icon(Icons.system_update, color: SnakoColors.semoule),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        AppStrings.translate(
                          context,
                          'A new version of Snako is available.',
                        ),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _dismissed = true),
                      child: Text(
                        AppStrings.translate(context, 'Later'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: SnakoColors.harissa,
                      ),
                      onPressed:
                          () => launchUrl(
                            Uri.parse(url),
                            mode: LaunchMode.externalApplication,
                          ),
                      child: Text(AppStrings.translate(context, 'Update')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
