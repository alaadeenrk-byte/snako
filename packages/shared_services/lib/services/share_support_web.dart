import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Whether this browser offers a share menu (most phones do, many desktop
/// browsers do not).
bool get canUseSystemShare {
  final navigator = globalContext['navigator'];
  return navigator != null &&
      navigator.isA<JSObject>() &&
      (navigator as JSObject).has('share');
}

/// Copies [text] through a hidden text area. Works in browsers that refuse
/// the clipboard API (for example inside some in-app browsers).
bool legacyCopy(String text) {
  try {
    final document = globalContext['document'] as JSObject;
    final body = document['body'] as JSObject;
    final area = document.callMethod<JSObject>(
      'createElement'.toJS,
      'textarea'.toJS,
    );
    area['value'] = text.toJS;
    area.callMethod('setAttribute'.toJS, 'readonly'.toJS, ''.toJS);
    final style = area['style'] as JSObject;
    style['position'] = 'fixed'.toJS;
    style['top'] = '0'.toJS;
    style['opacity'] = '0'.toJS;
    body.callMethod('appendChild'.toJS, area);
    area.callMethod('select'.toJS);
    final copied = document.callMethod<JSBoolean>(
      'execCommand'.toJS,
      'copy'.toJS,
    );
    body.callMethod('removeChild'.toJS, area);
    return copied.toDart;
  } catch (_) {
    return false;
  }
}
