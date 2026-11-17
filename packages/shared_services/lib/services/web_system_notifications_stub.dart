Future<String> getSystemNotificationPermission() async => 'unsupported';

Future<String> requestSystemNotificationPermission() async => 'unsupported';

Future<void> showSystemNotification(
  String title,
  String message, {
  String? notificationId,
  String? tag,
}) async {}

/// Native apps play the Snako sound through their notification channel.
Future<bool> playAlertSound() async => false;

void setOrderAlarmActive(bool active) {}

/// Whether this browser can receive Snako push notifications. Native apps
/// always can ('ok').
String webPushSupport() => 'ok';

/// True on an iPhone or iPad browser.
bool isIosDevice() => false;

/// Browser details; empty outside the web.
Map<String, Object?> webDeviceDetails() => const {};

/// Replaces the address shown in the browser (no effect outside the web).
void replaceBrowserUrl(String url) {}
