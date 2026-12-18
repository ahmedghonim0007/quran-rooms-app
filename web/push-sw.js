// إشعارات الشات على الويب.
//
// This is the app's own service worker, registered with the narrow scope
// /push/ so it never competes with Flutter's worker at the site root. A push
// arrives here as data from our server; it carries the sender's name, the
// sender's picture and the line itself, and two buttons: like, and reply.
self.addEventListener('install', (e) => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  let data = {};
  try {
    data = event.data ? event.data.json() : {};
  } catch (e) {
    data = { body: event.data ? event.data.text() : '' };
  }
  const name = data.name || 'سكون';
  const body = data.body || 'عندك رسالة جديدة';
  const icon = data.icon || '/icons/Icon-192.png';
  event.waitUntil(
    self.registration.showNotification(name, {
      body,
      icon,
      badge: '/icons/Icon-192.png',
      tag: data.tag || 'chat',
      renotify: true,
      dir: 'rtl',
      lang: 'ar',
      data: { from: data.from || '', url: data.url || '/?n=chat' },
      actions: [
        { action: 'like', title: 'إعجاب' },
        { action: 'reply', title: 'رد' },
      ],
    })
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const d = event.notification.data || {};
  const base = d.url || '/?n=chat';
  const action = event.action;
  const target =
    action === 'like'
      ? base + '&act=like'
      : action === 'reply'
      ? base + '&act=reply'
      : base;
  event.waitUntil(
    (async () => {
      const all = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      for (const c of all) {
        if (c.url.includes(self.registration.scope.replace('/push/', ''))) {
          c.postMessage({ type: 'push-click', action, from: d.from || '' });
          return c.focus();
        }
      }
      return self.clients.openWindow(target);
    })()
  );
});
