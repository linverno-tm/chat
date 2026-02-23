/* eslint-disable no-undef */
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyCwKCAGVY6CXZMaf6pWF2eek-AmPpD3siY',
  authDomain: 'chat-d72ac.firebaseapp.com',
  projectId: 'chat-d72ac',
  storageBucket: 'chat-d72ac.firebasestorage.app',
  messagingSenderId: '274489972275',
  appId: '1:274489972275:web:0da36d4d5115de93227546'
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title || 'New message';
  const options = {
    body: payload.notification?.body || '',
    icon: '/icons/Icon-192.png',
    data: payload.data || {},
  };

  self.registration.showNotification(title, options);
});
