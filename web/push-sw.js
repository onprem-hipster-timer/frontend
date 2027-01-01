// 푸시 알림만 맡는 서비스 워커. 캐시와 fetch는 다루지 않는다.
// 등록과 구독은 앱이 한다(lib/core/push/push_browser_web.dart).
// 테스트: site/src/lib/push-sw.test.ts

// 새로 받은 워커가 열려 있는 창에도 바로 쓰이게 한다. 알림을 눌렀을 때 이 워커가 맡은 창만 옮길 수 있다
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

// 본문은 선언형 웹 푸시 JSON이다: {"web_push":8030,"notification":{"title","body","navigate","tag"}}
self.addEventListener('push', (event) => {
  let notification;
  try {
    notification = event.data.json().notification;
  } catch {
    return;
  }
  if (!notification?.title) return;
  const { title, body, tag, navigate = '/' } = notification;
  event.waitUntil(self.registration.showNotification(title, { body, tag, data: { navigate } }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(open(event.notification.data.navigate));
});

// 앱은 '/'에서 해시 주소로 돈다. 약관·계정 화면 같은 다른 페이지의 창은 그대로 둔다
async function open(url) {
  const windows = await self.clients.matchAll({ type: 'window' });
  const app = windows.find((client) => new URL(client.url).pathname === '/');
  if (!app) return self.clients.openWindow(url);
  await app.focus();
  return app.navigate(url);
}
