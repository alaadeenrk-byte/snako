import 'package:flutter/foundation.dart' show kIsWeb;

/// The page a visitor asked for when the web app was opened, for example
/// `/register?ref=abc` or `/share-view?type=dish&...`.
///
/// The apps route with the part after `#`, so a link such as
/// `https://host/register?ref=abc` would otherwise land on the splash screen
/// and lose its referral code.
abstract final class StartLink {
  static Uri? _pending = kIsWeb ? _fromBrowser(Uri.base) : null;

  /// Returns the requested page once; later calls return null.
  static Uri? consume() {
    final link = _pending;
    _pending = null;
    return link;
  }

  static Uri? _fromBrowser(Uri base) {
    if (base.path.length > 1) {
      return Uri(path: base.path, query: base.hasQuery ? base.query : null);
    }
    final fragment = base.fragment;
    if (fragment.length > 1 && fragment.startsWith('/')) {
      return Uri.tryParse(fragment);
    }
    return null;
  }
}
