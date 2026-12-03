importScripts(
  'https://www.gstatic.com/firebasejs/11.10.0/firebase-app-compat.js',
);
importScripts(
  'https://www.gstatic.com/firebasejs/11.10.0/firebase-messaging-compat.js',
);
importScripts('firebase-messaging-config.js');

if (!self.SMARTCOLLAR_FIREBASE_CONFIG) {
  throw new Error('Firebase web messaging configuration is missing.');
}

firebase.initializeApp(self.SMARTCOLLAR_FIREBASE_CONFIG);
const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const data = payload.data || {};
  self.registration.showNotification('SmartCollar alert', {
    body: 'A farm alert needs attention. Open SmartCollar to review.',
    icon: 'icons/Icon-192.png',
    tag: `smartresponse-${data.notificationId || 'alert'}`,
    data: {
      notificationId: data.notificationId,
      farmId: data.farmId,
      alertId: data.alertId,
    },
  });
});

self.addEventListener('notificationclick', (event) => {
  const data = event.notification.data || {};
  event.notification.close();
  if (!data.notificationId || !data.farmId || !data.alertId) {
    return;
  }

  const url = new URL('./', self.location.href);
  url.searchParams.set('pushNotificationId', data.notificationId);
  url.searchParams.set('pushFarmId', data.farmId);
  url.searchParams.set('pushAlertId', data.alertId);
  event.waitUntil(self.clients.openWindow(url.toString()));
});
