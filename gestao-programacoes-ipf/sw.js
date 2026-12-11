// Service worker do app instalável (PWA).
// Estratégia: rede primeiro para os arquivos do site, com cópia em cache para abrir sem internet.
// Os dados (Supabase) nunca passam pelo cache: sempre vão direto ao banco.
const VERSAO = 'ipf-v7';
const ARQUIVOS_BASE = [
  './',
  'index.html',
  'config.js',
  'pwa.js',
  'pwa.css',
  'conselho.js',
  'conselho.css',
  'manifest.webmanifest',
  'icons/icon-192.png',
  'icons/icon-512.png',
  'icons/apple-touch-icon.png',
  'icons/icon.svg'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(VERSAO).then((cache) => cache.addAll(ARQUIVOS_BASE)).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((nomes) => Promise.all(nomes.filter((n) => n !== VERSAO).map((n) => caches.delete(n))))
      .then(() => self.clients.claim())
  );
});

const FONTES = ['fonts.googleapis.com', 'fonts.gstatic.com'];

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Fontes do Google: usa o cache e atualiza em segundo plano.
  if (FONTES.includes(url.hostname)) {
    event.respondWith(
      caches.open(VERSAO).then(async (cache) => {
        const guardada = await cache.match(req);
        const daRede = fetch(req).then((resp) => {
          if (resp && (resp.ok || resp.type === 'opaque')) cache.put(req, resp.clone());
          return resp;
        }).catch(() => guardada);
        return guardada || daRede;
      })
    );
    return;
  }

  // Qualquer outro endereço externo (banco de dados, APIs) segue direto, sem cache.
  if (url.origin !== self.location.origin) return;

  event.respondWith(
    fetch(req)
      .then((resp) => {
        if (resp && resp.ok && resp.type === 'basic') {
          const copia = resp.clone();
          caches.open(VERSAO).then((cache) => cache.put(req, copia));
        }
        return resp;
      })
      .catch(async () => {
        const guardada = await caches.match(req, { ignoreSearch: req.mode === 'navigate' });
        if (guardada) return guardada;
        if (req.mode === 'navigate') return caches.match('index.html');
        return Response.error();
      })
  );
});
