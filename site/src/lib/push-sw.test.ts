import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { beforeEach, describe, expect, it, vi } from 'vitest';

// 앱이 그대로 내보내는 web/push-sw.js를 서비스 워커 대신 흉내 낸 self에서 돌린다
const source = readFileSync(new URL('../../../web/push-sw.js', import.meta.url), 'utf8');

const origin = 'https://app.example.com';

function makeWindow(path: string) {
  const calls: string[] = [];

  return {
    url: origin + path,
    calls,
    focus: async () => void calls.push('focus'),
    navigate: async (url: string) => void calls.push(`navigate ${url}`)
  };
}

type Payload = { notification?: Record<string, string> | null } | string | null;

type PushMessage = { data: { json: () => Payload } | null };

type NotificationClick = { notification: { close: () => void; data: { navigate: string } } };

type WorkerEvent = (PushMessage | NotificationClick) & {
  waitUntil: (work: Promise<unknown>) => void;
};

function startWorker() {
  const listeners = new Map<string, (event: WorkerEvent) => void>();
  const windows: ReturnType<typeof makeWindow>[] = [];
  const opened: string[] = [];
  const showNotification = vi.fn(async () => {});

  const self = {
    addEventListener: (type: string, listener: (event: WorkerEvent) => void) =>
      listeners.set(type, listener),
    registration: { showNotification },
    clients: {
      matchAll: async () => windows,
      openWindow: async (url: string) => void opened.push(url)
    }
  };

  runInNewContext(source, { self, URL });

  async function dispatch(type: string, event: PushMessage | NotificationClick) {
    const waiting: Promise<unknown>[] = [];

    listeners.get(type)!({ ...event, waitUntil: (work: Promise<unknown>) => waiting.push(work) });
    await Promise.all(waiting);
  }

  return {
    listeners,
    windows,
    opened,
    showNotification,
    push: (text: string | null) =>
      dispatch('push', { data: text === null ? null : { json: () => JSON.parse(text) } }),
    async click(navigate: string) {
      const close = vi.fn();

      await dispatch('notificationclick', { notification: { close, data: { navigate } } });

      return close;
    }
  };
}

describe('web/push-sw.js', () => {
  let worker: ReturnType<typeof startWorker>;

  beforeEach(() => {
    worker = startWorker();
  });

  const timerEnded = {
    title: '타이머가 끝났어요',
    body: '알고리즘 공부 · 25분',
    navigate: `${origin}/#/timer`,
    tag: 'timer-1'
  };

  it('푸시를 받으면 앱이 열려 있어도 제목·내용·tag와 열 주소를 담은 알림을 띄운다', async () => {
    worker.windows.push(makeWindow('/#/timer'));

    await worker.push(JSON.stringify({ web_push: 8030, notification: timerEnded }));

    expect(worker.showNotification).toHaveBeenCalledExactlyOnceWith('타이머가 끝났어요', {
      body: '알고리즘 공부 · 25분',
      tag: 'timer-1',
      data: { navigate: `${origin}/#/timer` }
    });
  });

  it('같은 푸시를 두 번 받으면 두 번 다 같은 tag로 띄워 화면의 알림을 바꾼다', async () => {
    const text = JSON.stringify({ web_push: 8030, notification: timerEnded });

    await worker.push(text);
    await worker.push(text);

    expect(worker.showNotification).toHaveBeenCalledTimes(2);
    expect(worker.showNotification.mock.calls[0]).toEqual(worker.showNotification.mock.calls[1]);
  });

  it('열 주소가 없는 푸시는 누르면 첫 화면을 여는 알림으로 띄운다', async () => {
    await worker.push(JSON.stringify({ notification: { title: '제목만' } }));

    expect(worker.showNotification).toHaveBeenCalledExactlyOnceWith('제목만', {
      body: undefined,
      tag: undefined,
      data: { navigate: '/' }
    });
  });

  it.each([
    ['본문이 없는', null],
    ['JSON이 아닌', '안녕'],
    ['null인', 'null'],
    ['알림이 없는', '{"web_push":8030}'],
    ['알림이 null인', '{"notification":null}'],
    ['제목이 없는', '{"notification":{"body":"내용"}}']
  ])('%s 푸시는 오류 없이 넘기고, 다음 푸시는 그대로 띄운다', async (_, text) => {
    await worker.push(text);
    expect(worker.showNotification).not.toHaveBeenCalled();

    await worker.push(JSON.stringify({ notification: timerEnded }));
    expect(worker.showNotification).toHaveBeenCalledOnce();
  });

  it('알림을 누르면 닫고, 열린 앱 창이 있으면 새 창 없이 그 창을 앞으로 가져와 주소를 연다', async () => {
    const app = makeWindow('/#/todo');

    worker.windows.push(app);

    const close = await worker.click(`${origin}/#/timer`);

    expect(close).toHaveBeenCalledOnce();
    expect(app.calls).toEqual(['focus', `navigate ${origin}/#/timer`]);
    expect(worker.opened).toEqual([]);
  });

  it('앱 창이 여럿이면 브라우저가 먼저 주는 가장 최근 창 하나만 옮긴다', async () => {
    const recent = makeWindow('/');
    const older = makeWindow('/#/timer');

    worker.windows.push(recent, older);
    await worker.click(`${origin}/#/timer`);

    expect(recent.calls).toHaveLength(2);
    expect(older.calls).toEqual([]);
  });

  it('열린 창이 없으면 새 창으로 연다', async () => {
    await worker.click(`${origin}/#/timer`);

    expect(worker.opened).toEqual([`${origin}/#/timer`]);
  });

  it('약관·계정 화면만 열려 있으면 그 창은 두고 새 창으로 연다', async () => {
    const pages = [makeWindow('/terms'), makeWindow('/account/login?flow=1')];

    worker.windows.push(...pages);
    await worker.click(`${origin}/#/timer`);

    expect(pages.flatMap((page) => page.calls)).toEqual([]);
    expect(worker.opened).toEqual([`${origin}/#/timer`]);
  });

  it('페이지 요청을 가로채지 않는다', () => {
    expect(worker.listeners.has('fetch')).toBe(false);
  });
});
