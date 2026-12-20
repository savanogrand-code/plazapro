// Firebase Cloud Messaging service worker for Plaza web push.
// The config below is Plaza's public Firebase web config (not a secret).
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyDPROGtFYES5Vhv_3oADB2ciB2_HCDWcBI',
  authDomain: 'plazapro-5d0fc.firebaseapp.com',
  projectId: 'plazapro-5d0fc',
  storageBucket: 'plazapro-5d0fc.firebasestorage.app',
  messagingSenderId: '1071611715615',
  appId: '1:1071611715615:web:a433aeac8493a580b1f52a',
});

const messaging = firebase.messaging();

// Background messages that carry a `notification` block are shown by the SDK.
// Clicking opens the deep link set by send-push (webpush.fcm_options.link).
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const route = event.notification?.data?.FCM_MSG?.data?.route || '/';
  event.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
    for (const c of list) {
      if ('focus' in c) { c.navigate(route); return c.focus(); }
    }
    return clients.openWindow(route);
  }));
});
