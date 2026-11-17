import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_utils/shared_utils.dart';

/// Step-by-step help for turning on Snako notifications in a browser, above
/// all on iPhone: Safari only allows website notifications for a website
/// added to the Home Screen and opened from that icon (iOS 16.4+), and a
/// blocked one is switched back on in the iPhone Settings app.
class WebPushHelp {
  WebPushHelp._();

  /// Notification states that need the user to do something outside Snako.
  static bool needsHelp(String state) =>
      kIsWeb &&
      (state == 'ios-home-screen' ||
          state == 'ios-update' ||
          state == 'denied' ||
          state == 'unsupported');

  /// One line for a settings row.
  static String shortText(BuildContext context, String state) =>
      AppStrings.translate(context, switch (state) {
        'ios-home-screen' =>
          'On iPhone: add Snako to your Home Screen to get notifications',
        'ios-update' => 'Update your iPhone to iOS 16.4 or newer',
        'unsupported' => 'This browser cannot show notifications',
        _ =>
          isIosDevice()
              ? 'Blocked in iPhone Settings. Tap to see how to allow them.'
              : 'Blocked in browser settings. Tap to see how to allow them.',
      });

  /// Opens the steps for [state]. [onRetry] runs from the "check again"
  /// button.
  static Future<void> show(
    BuildContext context,
    String state, {
    VoidCallback? onRetry,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _HelpSheet(state: state, onRetry: onRetry),
    );
  }
}

class _Step {
  final IconData icon;
  final String text;
  const _Step(this.icon, this.text);
}

class _HelpSheet extends StatelessWidget {
  final String state;
  final VoidCallback? onRetry;

  const _HelpSheet({required this.state, this.onRetry});

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final appName = _appName();
    final ios = isIosDevice();
    final (String title, String intro, List<_Step> steps) = switch (state) {
      'ios-home-screen' => (
        tr('Add Snako to your Home Screen'),
        tr(
          'iPhone only allows notifications for websites added to the Home Screen. It takes 30 seconds:',
        ),
        [
          _Step(
            Icons.ios_share,
            tr(
              'In Safari, tap the Share button (the square with an arrow) at the bottom of the screen.',
            ),
          ),
          _Step(
            Icons.add_box_outlined,
            tr('Scroll down, tap "Add to Home Screen", then tap "Add".'),
          ),
          _Step(
            Icons.touch_app_outlined,
            AppStrings.format(
              context,
              'Close Safari and open {app} from the new icon on your Home Screen.',
              values: {'app': appName},
            ),
          ),
          _Step(
            Icons.login,
            tr('Sign in again (the Home Screen app has its own login).'),
          ),
          _Step(
            Icons.notifications_active_outlined,
            tr('Tap "Allow" for notifications, then "Allow" on the iPhone prompt.'),
          ),
        ],
      ),
      'ios-update' => (
        tr('Update your iPhone'),
        tr('Website notifications need iOS 16.4 or newer.'),
        [
          _Step(
            Icons.settings_outlined,
            tr('Open Settings > General > Software Update and install the update.'),
          ),
          _Step(
            Icons.add_box_outlined,
            tr(
              'Then, in Safari, add Snako to your Home Screen and open it from there.',
            ),
          ),
        ],
      ),
      'location-denied' when ios => (
        tr('Allow location on your iPhone'),
        tr('Snako needs your location for delivery. Location is blocked for this website.'),
        [
          _Step(
            Icons.settings_outlined,
            tr(
              'Open Settings > Privacy & Security > Location Services and make sure it is on.',
            ),
          ),
          _Step(
            Icons.public,
            tr(
              'In the same list, tap "Safari Websites" and choose "While Using the App".',
            ),
          ),
          _Step(
            Icons.text_fields,
            tr(
              'In Safari: tap "aA" in the address bar > Website Settings > Location > Allow.',
            ),
          ),
          _Step(
            Icons.replay,
            AppStrings.format(
              context,
              'Come back to {app} and tap "Check again".',
              values: {'app': appName},
            ),
          ),
        ],
      ),
      'location-denied' => (
        tr('Allow location in your browser'),
        tr('Snako needs your location for delivery. Location is blocked for this website.'),
        [
          _Step(
            Icons.lock_outline,
            tr(
              'Tap the lock or settings icon to the left of the website address.',
            ),
          ),
          _Step(
            Icons.my_location,
            tr('Open Permissions (or Site settings) > Location.'),
          ),
          _Step(Icons.check_circle_outline, tr('Choose "Allow".')),
          _Step(
            Icons.location_on_outlined,
            tr('Check that location (GPS) is turned on in your phone settings.'),
          ),
          _Step(Icons.replay, tr('Come back here and tap "Check again".')),
        ],
      ),
      'unsupported' => (
        tr('Notifications are not available here'),
        tr('This browser cannot show Snako notifications.'),
        [
          _Step(
            Icons.public,
            tr(
              'Open Snako in Chrome (Android, computer) or Safari (iPhone, Mac).',
            ),
          ),
          _Step(
            Icons.android,
            tr('On Android you can also install the Snako app.'),
          ),
        ],
      ),
      _ when ios => (
        tr('Allow notifications in iPhone Settings'),
        tr('Notifications for Snako were turned off on this iPhone.'),
        [
          _Step(Icons.settings_outlined, tr('Open the iPhone Settings app.')),
          _Step(
            Icons.notifications_outlined,
            AppStrings.format(
              context,
              'Tap Notifications, then {app} in the list.',
              values: {'app': appName},
            ),
          ),
          _Step(
            Icons.toggle_on_outlined,
            tr('Turn on "Allow Notifications" (and Sounds).'),
          ),
          _Step(
            Icons.replay,
            AppStrings.format(
              context,
              'Come back to {app} and tap "Check again".',
              values: {'app': appName},
            ),
          ),
        ],
      ),
      _ => (
        tr('Allow notifications in your browser'),
        tr('Notifications for this website are blocked.'),
        [
          _Step(
            Icons.lock_outline,
            tr(
              'Tap the lock or settings icon to the left of the website address.',
            ),
          ),
          _Step(
            Icons.notifications_outlined,
            tr('Open Permissions (or Site settings) > Notifications.'),
          ),
          _Step(Icons.check_circle_outline, tr('Choose "Allow".')),
          _Step(Icons.replay, tr('Come back here and tap "Check again".')),
        ],
      ),
    };
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(intro, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            for (final (index, step) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: scheme.primary,
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(step.icon, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        step.text,
                        style: const TextStyle(fontSize: 15, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (onRetry != null && state != 'ios-home-screen')
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onRetry!();
                },
                icon: const Icon(Icons.refresh),
                label: Text(tr('Check again')),
              )
            else
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('Got it')),
              ),
          ],
        ),
      ),
    );
  }

  /// The name the Home Screen icon and iPhone Settings show for this app.
  static String _appName() {
    final host = Uri.base.host;
    if (host.contains('restaurant')) return 'Snako Partner';
    if (host.contains('driver')) return 'Snako Driver';
    return 'Snako';
  }
}
