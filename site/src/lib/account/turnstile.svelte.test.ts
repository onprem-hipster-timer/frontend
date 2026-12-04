import { afterEach, describe, expect, it, vi } from 'vitest';
import { Turnstile, TurnstileFailure } from './turnstile.svelte';

type Widget = Record<string, string | boolean | ((value: string) => void)> & {
  callback?: (token: string) => void;
  'error-callback'?: (code: string) => void;
};

type FakeState = { issued: number; resets: number; widget: Widget | null };

// Cloudflare의 window.turnstile 대신 쓰는 위젯. 그릴 때 토큰을 주고, reissue면 다시 확인할 때마다 새 토큰을 준다. 다시 확인한 횟수를 센다
function fakeApi({ reissue = true } = {}) {
  const state: FakeState = {
    issued: 0,
    resets: 0,
    widget: null
  };

  Object.assign(window, {
    turnstile: {
      render: (_: HTMLElement, widget: Widget) => {
        state.widget = widget;
        queueMicrotask(() => widget.callback?.(`token-${++state.issued}`));

        return 'w1';
      },
      reset: () => {
        state.resets++;

        if (reissue) queueMicrotask(() => state.widget?.callback?.(`token-${++state.issued}`));
      },
      remove: () => {}
    }
  });

  return state;
}

const look = { size: 'flexible', theme: 'light' };

afterEach(() => {
  Reflect.deleteProperty(window, 'turnstile');
});

describe('Turnstile', () => {
  it('요청마다 새 토큰을 쓰고, 쓴 토큰은 다시 주지 않는다', async () => {
    fakeApi();

    const turnstile = new Turnstile('site-key');

    turnstile.mount(document.createElement('div'), look);

    const first = await turnstile.send(async (token) => token);
    const second = await turnstile.send(async (token) => token);

    expect([first, second]).toEqual(['token-1', 'token-2']);
  });

  it('요청이 실패해도 위젯이 다시 확인한다', async () => {
    const state = fakeApi();

    const turnstile = new Turnstile('site-key');

    turnstile.mount(document.createElement('div'), look);

    await expect(
      turnstile.send(async () => {
        throw new Error('rejected');
      })
    ).rejects.toThrow('rejected');
    expect(state.resets).toBe(1);
  });

  it('다시 해도 안 되는 오류면 기다리던 요청은 보내지 않고 unavailable로 끝난다', async () => {
    const state = fakeApi({ reissue: false });

    const turnstile = new Turnstile('site-key');

    turnstile.mount(document.createElement('div'), look);
    await turnstile.send(async (token) => token);

    let sent = false;

    const waiting = turnstile.send(async () => {
      sent = true;
    });

    state.widget?.['error-callback']?.('110100');

    await expect(waiting).rejects.toBeInstanceOf(TurnstileFailure);
    expect(sent).toBe(false);
    expect(turnstile.status).toBe('unavailable');
  });

  it('다시 시도하는 오류면 기다리던 요청은 위젯이 다음 토큰을 줄 때 보낸다', async () => {
    const state = fakeApi({ reissue: false });

    const turnstile = new Turnstile('site-key');

    turnstile.mount(document.createElement('div'), look);
    await turnstile.send(async (token) => token);

    const waiting = turnstile.send(async (token) => token);

    state.widget?.['error-callback']?.('300030');
    state.widget?.callback?.('token-after-retry');

    await expect(waiting).resolves.toBe('token-after-retry');
  });

  it('위젯에 설정을 넘기고, 상자는 눌러야 할 때만 보이게 한다', async () => {
    const state = fakeApi();

    new Turnstile('site-key').mount(document.createElement('div'), {
      size: 'compact',
      theme: 'dark'
    });

    await vi.waitFor(() => expect(state.widget).not.toBeNull());
    expect(state.widget).toMatchObject({
      sitekey: 'site-key',
      action: 'guest',
      size: 'compact',
      theme: 'dark',
      language: 'ko',
      appearance: 'interaction-only',
      execution: 'render',
      retry: 'auto',
      'refresh-expired': 'auto',
      'refresh-timeout': 'auto',
      'response-field': false
    });
  });

  it('위젯을 지우면 기다리던 요청은 unavailable로 끝난다', async () => {
    fakeApi({ reissue: false });

    const turnstile = new Turnstile('site-key');

    const unmount = turnstile.mount(document.createElement('div'), look);

    await turnstile.send(async (token) => token);

    const waiting = turnstile.send(async (token) => token);

    unmount();

    await expect(waiting).rejects.toBeInstanceOf(TurnstileFailure);
  });
});
