// Keeps Level Up working offline. Bump VERSION when you upload new files.
const VERSION = 'levelup-v114';
const FILES = ['./', './index.html', './config.js', './supabase.js', './manifest.webmanifest', './icon3-192.png', './icon3-512.png', './apple-touch-icon3.png', './camp/stages.jpg', './camp/kingdom.jpg', './boss/sprout.jpg', './boss/stag.jpg', './boss/serpent.jpg', './boss/ashgolem.jpg', './boss/frostwyrm.jpg', './boss/slump.jpg', './boss/frostking.jpg', './boss/drake.jpg'];
self.addEventListener('install', e => { e.waitUntil(caches.open(VERSION).then(c => c.addAll(FILES))); self.skipWaiting(); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== VERSION).map(k => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  // Films are large and are streamed in pieces, so the browser fetches them itself.
  if (/\/film\/.*\.mp4$/.test(url.pathname)) return;
  // Network first so updates show up straight away; fall back to the saved copy when offline.
  e.respondWith(fetch(e.request, { cache: 'no-cache' }).then(r => { const copy = r.clone(); caches.open(VERSION).then(c => c.put(e.request, copy)); return r; })
    .catch(() => caches.match(e.request).then(r => r || caches.match('./index.html'))));
});
