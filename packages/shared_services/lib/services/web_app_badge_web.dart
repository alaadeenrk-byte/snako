import 'dart:html' as html;
import 'dart:js_util' as js_util;

Future<void> setWebAppBadge(int count) async {
  final navigator = html.window.navigator;
  try {
    if (count <= 0) {
      if (js_util.hasProperty(navigator, 'clearAppBadge')) {
        js_util.callMethod<dynamic>(navigator, 'clearAppBadge', const []);
      }
    } else if (js_util.hasProperty(navigator, 'setAppBadge')) {
      js_util.callMethod<dynamic>(navigator, 'setAppBadge', [count]);
    }
  } catch (_) {
    // The Badging API is optional and is unavailable in some browsers.
  }
}
