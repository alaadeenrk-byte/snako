/// Native platforms always have a system share sheet.
bool get canUseSystemShare => true;

/// Only browsers need the text-area fallback.
bool legacyCopy(String text) => false;
