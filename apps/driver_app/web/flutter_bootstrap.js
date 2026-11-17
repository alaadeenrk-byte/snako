{{flutter_js}}
{{flutter_build_config}}

// Remove the old offline service worker and caches left by older builds, so a
// returning visitor never runs an old copy of the app. The push worker
// (firebase-messaging-sw.js) must stay registered or alerts stop arriving.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then((registrations) => {
    registrations.forEach((registration) => {
      const worker = registration.active || registration.waiting || registration.installing;
      if (worker && worker.scriptURL.includes('firebase-messaging-sw.js')) return;
      registration.unregister();
    });
  });
}
if (window.caches) {
  caches.keys().then((keys) => keys.forEach((key) => caches.delete(key)));
}

_flutter.loader.load();
