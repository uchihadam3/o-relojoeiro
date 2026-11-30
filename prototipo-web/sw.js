// Offline cache for the installed game. Bump VERSION to ship an update.
const VERSION = 'relojoeiro-1.1';
const CDN = 'https://cdn.jsdelivr.net/npm/three@0.147.0/';
const FILES = ['./', 'index.html', 'manifest.webmanifest', 'icons/icon-192.png', 'icons/icon-512.png', 'logo-uchihadam.webp',
  'js/audio.js', 'js/engine.js', 'js/world.js', 'js/actors.js', 'js/fx.js', 'js/game.js', 'js/installer.js',
  CDN + 'build/three.min.js', CDN + 'examples/js/shaders/CopyShader.js', CDN + 'examples/js/shaders/LuminosityHighPassShader.js',
  CDN + 'examples/js/postprocessing/EffectComposer.js', CDN + 'examples/js/postprocessing/RenderPass.js',
  CDN + 'examples/js/postprocessing/ShaderPass.js', CDN + 'examples/js/postprocessing/UnrealBloomPass.js'];
self.addEventListener('install', e => { e.waitUntil(caches.open(VERSION).then(c => c.addAll(FILES)).then(() => self.skipWaiting())); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== VERSION).map(k => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET') return;
  e.respondWith(caches.match(e.request, { ignoreSearch: true }).then(hit => hit || fetch(e.request).then(res => {
    if (res.ok && (e.request.url.startsWith(self.location.origin) || e.request.url.includes('fonts.g'))) { const cp = res.clone(); caches.open(VERSION).then(c => c.put(e.request, cp)); }
    return res;
  }).catch(() => caches.match('index.html'))));
});
