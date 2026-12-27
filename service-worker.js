const CACHE_PREFIX = 'culinary-academy-shell-';
const CACHE = CACHE_PREFIX + 'v3';
const SHELL = ['./', './index.html', './cloud_portal.html', './supabase-client.js', './manifest.webmanifest', './icon-192.png', './icon-512.png'];
const shellPaths = new Map(SHELL.map(path => {
  const url = new URL(path, self.registration.scope);
  return [url.pathname, url.href];
}));

self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(SHELL)));
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter(key => key.startsWith(CACHE_PREFIX) && key !== CACHE)
      .map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  const url = new URL(request.url);
  const cachedUrl = shellPaths.get(url.pathname);
  if (request.method !== 'GET' || url.origin !== self.location.origin || !cachedUrl) return;
  event.respondWith(fetch(request).catch(async () => {
    const cache = await caches.open(CACHE);
    return (await cache.match(cachedUrl)) || Response.error();
  }));
});
