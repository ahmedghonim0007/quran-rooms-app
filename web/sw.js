// غرف التلاوة — web app shell cache.
// Goal: open fast on a weak connection, and open at all when offline.
// Honest about what it cannot do: nothing here fakes a network.
const CACHE = 'quran-rooms-web-v2';
const PRECACHE = [
  '/',
  '/index.html',
  '/manifest.json',
  '/flutter.js',
  '/flutter_bootstrap.js',
  '/main.dart.js',
  '/favicon.png',
  '/icons/Icon-180.png',
  '/icons/Icon-192.png',
  '/icons/Icon-512.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((c) => Promise.allSettled(PRECACHE.map((u) => c.add(u)))).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  let url;
  try { url = new URL(req.url); } catch (e) { return; }
  if (url.origin !== self.location.origin) return;

  // Pages: try the network, fall back to the cached shell so the app still opens.
  if (req.mode === 'navigate') {
    event.respondWith((async () => {
      try {
        const res = await fetch(req);
        if (res && res.status === 200) {
          const c = await caches.open(CACHE);
          c.put('/index.html', res.clone());
        }
        return res;
      } catch (e) {
        const c = await caches.open(CACHE);
        const shell = (await c.match('/index.html')) || (await c.match('/')) || (await caches.match('/index.html'));
        if (shell) return shell;
        return new Response('<!doctype html><html lang="ar" dir="rtl"><meta name="viewport" content="width=device-width,initial-scale=1"><body style="background:#0d382a;color:#fff;font:600 16px system-ui;padding:40px;text-align:center">لا يوجد اتصال بالإنترنت<div style="font-weight:400;font-size:14px;margin-top:12px">افتح التطبيق مرة واحدة وأنت متصل، وسيعمل بعدها بدون اتصال.</div></body></html>',
          { status: 200, headers: { 'Content-Type': 'text/html; charset=utf-8' } });
      }
    })());
    return;
  }

  // Assets: answer from cache immediately, refresh in the background.
  event.respondWith(
    caches.match(req).then((hit) => {
      const network = fetch(req).then((res) => {
        if (res && res.status === 200 && res.type === 'basic') {
          const copy = res.clone();
          caches.open(CACHE).then((c) => c.put(req, copy));
        }
        return res;
      }).catch(() => hit);
      return hit || network;
    })
  );
});
