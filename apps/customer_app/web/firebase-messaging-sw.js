// Firebase Web Push worker: shows Snako alerts while the app is in the
// background or closed.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const data = event.notification.data || {};
  const target = data.link || `${self.location.origin}/#/notifications`;
  // Links to another Snako site (like the download page) open in a new tab.
  if (new URL(target, self.location.href).origin !== self.location.origin) {
    event.waitUntil(self.clients.openWindow(target));
    return;
  }
  event.waitUntil(self.clients.matchAll({type: 'window', includeUncontrolled: true})
    .then((clients) => {
      for (const client of clients) {
        if ('navigate' in client) client.navigate(target);
        return client.focus();
      }
      return self.clients.openWindow(target);
    }));
});

importScripts('https://www.gstatic.com/firebasejs/10.11.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.11.1/firebase-messaging-compat.js');
firebase.initializeApp({
  apiKey: 'AIzaSyD1t9bVi3GL3ym4HCxN-4awX9V2cP4i42Y',
  authDomain: 'food-delivery-mvp-2026.firebaseapp.com',
  projectId: 'food-delivery-mvp-2026',
  storageBucket: 'food-delivery-mvp-2026.firebasestorage.app',
  messagingSenderId: '841716196771',
  appId: '1:841716196771:web:5e428078f38504be47e616',
});
// Asks every open Snako page to play the Snako sound; true when one did.
function askPagesToPlay(isOrder) {
  return self.clients.matchAll({type: 'window', includeUncontrolled: true}).then((clients) => {
    if (clients.length === 0) return false;
    return Promise.all(clients.map((client) => new Promise((resolve) => {
      const channel = new MessageChannel();
      let settled = false;
      channel.port1.onmessage = (event) => {
        if (settled) return;
        settled = true;
        resolve(Boolean(event.data && event.data.played));
      };
      client.postMessage({type: 'snako-alert', isOrder}, [channel.port2]);
      setTimeout(() => { if (!settled) { settled = true; resolve(false); } }, 1500);
    }))).then((results) => results.some(Boolean));
  });
}

// Snako sends data-only pushes to browsers, so this worker decides how they
// sound: when an open page played the Snako sound, the notification is
// silent and the phone's own notification sound never plays.
firebase.messaging().onBackgroundMessage((payload) => {
  const unreadCount = Number(payload.data?.unreadCount || 0);
  if (unreadCount > 0 && self.navigator.setAppBadge) self.navigator.setAppBadge(unreadCount);
  else if (self.navigator.clearAppBadge) self.navigator.clearAppBadge();
  if (payload.notification) return;
  const data = payload.data || {};
  const isOrder = data.type === 'new_order' || data.isOrderReminder === 'true';
  const tag = isOrder && data.orderId
    ? `snako-order-${data.orderId}`
    : `snako-${data.notificationId || Date.now()}`;
  return askPagesToPlay(isOrder).then((played) =>
    self.registration.showNotification(data.title || 'Snako', {
      body: data.message || data.body || 'You have a new Snako notification.',
      icon: '/icons/Icon-192.png',
      badge: '/icons/Icon-192.png',
      tag,
      renotify: true,
      requireInteraction: isOrder,
      silent: played,
      vibrate: isOrder ? [400, 150, 400, 150, 400] : [200],
      data,
      ...(data.actionLabel ? {actions: [{action: 'open', title: data.actionLabel}]} : {}),
    }));
});
