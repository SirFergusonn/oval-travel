/* global self, caches */

const CACHE = 'oval-travel-offline-v1'
const OFFLINE = '/offline.html'

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) =>
      cache.addAll([OFFLINE, '/pwa/icon-192.png'])
    )
  )
})

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((key) =>
            key.startsWith('oval-travel-offline-') && key !== CACHE
          )
          .map((key) => caches.delete(key))
      )
    )
  )
})

self.addEventListener('fetch', (event) => {
  const request = event.request
  const url = new URL(request.url)

  if (request.method !== 'GET') return
  if (url.origin !== self.location.origin) return

  if (request.mode === 'navigate') {
    event.respondWith(
      fetch(request).catch(async () => {
        const cache = await caches.open(CACHE)
        return (await cache.match(OFFLINE)) || Response.error()
      })
    )
    return
  }

  if (url.pathname === '/pwa/icon-192.png') {
    event.respondWith(
      caches.open(CACHE).then(async (cache) =>
        (await cache.match('/pwa/icon-192.png')) || fetch(request)
      )
    )
  }
})
