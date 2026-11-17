import 'dart:async';
import 'dart:html' as html;
import 'dart:js_util' as js_util;

Future<String> getSystemNotificationPermission() async {
  if (!html.Notification.supported) return 'unsupported';
  return html.Notification.permission ?? 'default';
}

/// Asks the browser. Works with the promise form (Safari 16.4+, Chrome) and
/// the old callback form, whichever answers.
Future<String> requestSystemNotificationPermission() async {
  if (!js_util.hasProperty(html.window, 'Notification')) return 'unsupported';
  final notification = js_util.getProperty<Object>(html.window, 'Notification');
  final completer = Completer<String>();
  void finish(Object? value) {
    if (!completer.isCompleted) completer.complete('${value ?? 'default'}');
  }

  try {
    final result = js_util.callMethod<Object?>(notification, 'requestPermission', [
      js_util.allowInterop(finish),
    ]);
    if (result != null && js_util.hasProperty(result, 'then')) {
      js_util.promiseToFuture<Object?>(result).then(finish, onError: (_) {});
    }
  } catch (_) {
    finish('default');
  }
  return completer.future.timeout(
    const Duration(minutes: 2),
    onTimeout: () => '${js_util.getProperty<Object?>(notification, 'permission') ?? 'default'}',
  );
}

/// Shows a Snako alert while the page is on screen: a silent system
/// notification plus the Snako sound, so it never sounds like another app.
/// A hidden page leaves it to the push worker, which asks this page to play
/// the same sound.
Future<void> showSystemNotification(
  String title,
  String message, {
  String? notificationId,
  String? tag,
}) async {
  if (html.document.visibilityState == 'hidden') return;
  if (await getSystemNotificationPermission() == 'granted') {
    // iPhones have no `new Notification(...)`: only the push worker can
    // show one. The worker's click handler opens the notifications page.
    if (await _showThroughWorker(title, message, notificationId, tag)) {
      await playAlertSound();
      return;
    }
    try {
      final notification = js_util.callConstructor<Object>(
        js_util.getProperty<Object>(html.window, 'Notification'),
        [
          title,
          js_util.jsify({
            'body': message,
            'tag': tag ?? 'snako-${notificationId ?? 'system'}',
            'icon': '/icons/Icon-192.png',
            'silent': true,
            'renotify': true,
          }),
        ],
      );
      js_util.setProperty(
        notification,
        'onclick',
        js_util.allowInterop((Object _) {
          js_util.callMethod<void>(notification, 'close', const []);
          js_util.callMethod<void>(html.window, 'focus', const []);
          final id = notificationId;
          if (id != null) {
            html.window.location.hash =
                '/home?notificationId=${Uri.encodeComponent(id)}';
          }
        }),
      );
    } catch (_) {}
  }
  await playAlertSound();
}

/// Plays the Snako alert sound (web/snako-sound.js). False when the browser
/// blocked it because nobody has touched the page yet.
Future<bool> playAlertSound() async {
  if (!js_util.hasProperty(html.window, 'snakoPlayAlertSound')) return false;
  try {
    final promise = js_util.callMethod<Object>(
      html.window,
      'snakoPlayAlertSound',
      const [],
    );
    return await js_util.promiseToFuture<bool>(promise);
  } catch (_) {
    return false;
  }
}

/// Tells the push worker the in-app order alarm is already ringing, so push
/// reminders for orders don't ring a second time.
void setOrderAlarmActive(bool active) {
  js_util.setProperty(html.window, 'snakoAlarmActive', active);
}

/// True on an iPhone or iPad browser (iPadOS reports itself as a Mac).
bool isIosDevice() {
  final navigator = html.window.navigator;
  final agent = navigator.userAgent;
  if (RegExp(r'iPhone|iPad|iPod').hasMatch(agent)) return true;
  final touchPoints = js_util.getProperty<Object?>(navigator, 'maxTouchPoints');
  return navigator.platform == 'MacIntel' &&
      touchPoints is num &&
      touchPoints > 1;
}

/// Opened from the Home Screen icon rather than a browser tab.
bool _openedFromHomeScreen() {
  final navigator = html.window.navigator;
  if (js_util.getProperty<Object?>(navigator, 'standalone') == true) {
    return true;
  }
  return html.window.matchMedia('(display-mode: standalone)').matches;
}

/// iOS version from the browser, like 17.4; null when it is not shown.
double? _iosVersion() {
  final match = RegExp(
    r'OS (\d+)_(\d+)',
  ).firstMatch(html.window.navigator.userAgent);
  if (match == null) return null;
  return double.tryParse('${match.group(1)}.${match.group(2)!.padLeft(2, '0')}');
}

/// Whether this browser can receive Snako push notifications:
/// 'ok', 'ios-home-screen' (an iPhone only allows them for websites added
/// to the Home Screen and opened from there), 'ios-update' (iOS older than
/// 16.4) or 'unsupported'.
String webPushSupport() {
  final window = html.window;
  final hasPush =
      js_util.hasProperty(window, 'Notification') &&
      js_util.hasProperty(window, 'PushManager') &&
      js_util.hasProperty(window.navigator, 'serviceWorker');
  if (isIosDevice()) {
    final version = _iosVersion();
    if (version != null && version < 16.04) return 'ios-update';
    if (!_openedFromHomeScreen()) return 'ios-home-screen';
    return hasPush ? 'ok' : 'ios-update';
  }
  return hasPush ? 'ok' : 'unsupported';
}

Future<bool> _showThroughWorker(
  String title,
  String message,
  String? notificationId,
  String? tag,
) async {
  try {
    final container = js_util.getProperty<Object?>(
      html.window.navigator,
      'serviceWorker',
    );
    if (container == null) return false;
    final registration = await js_util
        .promiseToFuture<Object?>(
          js_util.callMethod<Object>(container, 'getRegistration', const []),
        )
        .timeout(const Duration(seconds: 2));
    if (registration == null) return false;
    await js_util.promiseToFuture<void>(
      js_util.callMethod<Object>(registration, 'showNotification', [
        title,
        js_util.jsify({
          'body': message,
          'tag': tag ?? 'snako-${notificationId ?? 'system'}',
          'icon': '/icons/Icon-192.png',
          'badge': '/icons/Icon-192.png',
          'silent': true,
          'renotify': true,
          'data': {
            if (notificationId != null) 'notificationId': notificationId,
            if (notificationId != null)
              'link':
                  '${html.window.location.origin}/#/home?notificationId=${Uri.encodeComponent(notificationId)}',
          },
        }),
      ]),
    );
    return true;
  } catch (_) {
    return false;
  }
}

/// The system, browser and Home Screen state of this browser.
Map<String, Object?> webDeviceDetails() {
  final agent = html.window.navigator.userAgent;
  final os =
      isIosDevice()
          ? 'ios'
          : RegExp('Android').hasMatch(agent)
          ? 'android'
          : RegExp('Windows').hasMatch(agent)
          ? 'windows'
          : RegExp('Macintosh|Mac OS X').hasMatch(agent)
          ? 'macos'
          : RegExp('Linux|X11|CrOS').hasMatch(agent)
          ? 'linux'
          : 'other';
  // Order matters: Edge, Opera and Samsung also say "Chrome"; Chrome on
  // iPhone says "CriOS"; every iPhone browser also says "Safari".
  final browser =
      RegExp('Edg/|EdgA/|EdgiOS/').hasMatch(agent)
          ? 'edge'
          : RegExp('OPR/|Opera').hasMatch(agent)
          ? 'opera'
          : RegExp('SamsungBrowser').hasMatch(agent)
          ? 'samsung'
          : RegExp('Firefox/|FxiOS/').hasMatch(agent)
          ? 'firefox'
          : RegExp('Chrome/|CriOS/').hasMatch(agent)
          ? 'chrome'
          : RegExp('Safari/').hasMatch(agent)
          ? 'safari'
          : 'other';
  return {'os': os, 'browser': browser, 'homeScreen': _openedFromHomeScreen()};
}

/// Replaces the address in the browser bar and history, so a one-time
/// sign-in link is not kept.
void replaceBrowserUrl(String url) {
  try {
    html.window.history.replaceState(null, '', url);
  } catch (_) {}
}
