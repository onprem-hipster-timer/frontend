import { afterEach, describe, expect, it, vi } from 'vitest';
import { AUTH_PUBLIC_URL } from '$app/env/public';
import {
  accountHref,
  accountLoginChallenge,
  accountLinkEmail,
  call,
  loadFlow,
  logout,
  offersGoogle,
  safeTarget,
  sessionEmail,
  submitFlow,
  type AuthBody,
  type Flow
} from './auth';

type Sent = { url: string; init: RequestInit | undefined };

// 차례로 응답하고 받은 요청을 sent에 남기는 fetch
type Server = { fetcher: typeof fetch; sent: Sent[] };

function server(...answers: Array<[number, AuthBody]>): Server {
  const sent: Sent[] = [];

  const fetcher: typeof fetch = async (input, init) => {
    sent.push({ url: String(input), init });
    const [status, body] = answers[sent.length - 1] ?? [500, {}];

    return new Response(JSON.stringify(body), { status, headers: { 'Retry-After': '30' } });
  };

  return { fetcher, sent };
}

const loginFlow: Flow = {
  id: 'flow-1',
  ui: {
    action: `${AUTH_PUBLIC_URL}/identity/self-service/login?flow=flow-1`,
    nodes: [{ attributes: { name: 'csrf_token', value: 'csrf-1' }, messages: [] }]
  }
};

describe('call', () => {
  it('auth에 쿠키를 함께 보내고 JSON을 받겠다고 알린다', async () => {
    const { fetcher, sent } = server([200, {}]);

    await call(fetcher, `${AUTH_PUBLIC_URL}/x`);

    expect(sent[0].init?.credentials).toBe('include');
    expect(sent[0].init?.headers).toEqual({ Accept: 'application/json' });
  });

  it('auth에 연결하지 못하면 상태 0을 돌려준다', async () => {
    const offline: typeof fetch = async () => {
      throw new TypeError('Failed to fetch');
    };

    const res = await call(offline, `${AUTH_PUBLIC_URL}/x`);

    expect(res).toEqual({ status: 0, body: {}, retryAfter: null });
  });

  it('본문이 JSON이 아니어도 상태 코드와 Retry-After를 돌려준다', async () => {
    const html: typeof fetch = async () =>
      new Response('<html>', { status: 502, headers: { 'Retry-After': '5' } });

    const res = await call(html, `${AUTH_PUBLIC_URL}/x`);

    expect(res).toEqual({ status: 502, body: {}, retryAfter: '5' });
  });
});

describe('loadFlow', () => {
  it('주소의 flow로 플로우를 읽을 수 있으면 새로 만들지 않는다', async () => {
    const { fetcher, sent } = server([200, loginFlow]);

    const res = await loadFlow(fetcher, 'verification', 'flow-1');

    expect(res.body.id).toBe('flow-1');
    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/identity/self-service/verification/flows?id=flow-1`
    ]);
  });

  it('주소의 flow가 만료되어 읽지 못하면 새 플로우를 만든다', async () => {
    const { fetcher, sent } = server(
      [410, { error: { id: 'self_service_flow_expired' } }],
      [200, loginFlow]
    );

    await loadFlow(fetcher, 'settings', 'old');

    expect(sent[1].url).toBe(`${AUTH_PUBLIC_URL}/identity/self-service/settings/browser`);
  });

  it('flow가 없으면 바로 새 플로우를 만들고, 값이 있는 매개변수만 붙인다', async () => {
    const { fetcher, sent } = server([200, loginFlow]);

    await loadFlow(fetcher, 'login', null, { refresh: 'true', login_challenge: null });

    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true`
    ]);
  });

  it('flow 값에 특수 문자가 있으면 인코딩해 읽는다', async () => {
    const { fetcher, sent } = server([200, loginFlow]);

    await loadFlow(fetcher, 'verification', 'a&b=c');

    expect(sent[0].url).toContain('?id=a%26b%3Dc');
  });
});

describe('submitFlow', () => {
  it('플로우의 action에 입력 값과 그 플로우의 csrf_token을 POST한다', async () => {
    const { fetcher, sent } = server([200, loginFlow]);

    await submitFlow(fetcher, loginFlow, {
      method: 'password',
      identifier: 'a@b.c',
      password: 'pw'
    });

    expect(sent[0].url).toBe(loginFlow.ui.action);
    expect(sent[0].init?.method).toBe('POST');
    expect(JSON.parse(String(sent[0].init?.body))).toEqual({
      method: 'password',
      identifier: 'a@b.c',
      password: 'pw',
      csrf_token: 'csrf-1'
    });
  });
});

describe('logout', () => {
  it('logout_url을 받아 그 주소로 세션을 끝낸다', async () => {
    const { fetcher, sent } = server(
      [200, { logout_url: `${AUTH_PUBLIC_URL}/identity/self-service/logout?token=t` }],
      [204, {}]
    );

    await logout(fetcher);

    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/identity/self-service/logout/browser`,
      `${AUTH_PUBLIC_URL}/identity/self-service/logout?token=t`
    ]);
  });

  it('세션이 없어 logout_url을 받지 못하면 더 요청하지 않는다', async () => {
    const { fetcher, sent } = server([401, { error: { id: 'session_inactive' } }]);

    await logout(fetcher);

    expect(sent).toHaveLength(1);
  });
});

describe('sessionEmail', () => {
  it('세션이 있으면 whoami를 쿠키와 함께 읽어 계정의 이메일을 돌려준다', async () => {
    const { fetcher, sent } = server([
      200,
      { identity: { traits: { email: 'haneul@example.com' } } }
    ]);

    expect(await sessionEmail(fetcher)).toBe('haneul@example.com');
    expect(sent[0].url).toBe(`${AUTH_PUBLIC_URL}/identity/sessions/whoami`);
    expect(sent[0].init?.credentials).toBe('include');
  });

  it('세션이 없거나 이메일이 없으면 null을 돌려준다', async () => {
    expect(await sessionEmail(server([401, { error: { id: 'session_inactive' } }]).fetcher)).toBe(
      null
    );
    expect(await sessionEmail(server([200, { identity: { traits: {} } }]).fetcher)).toBe(null);
  });
});

describe('accountHref', () => {
  it('다른 화면으로 갈 때 flow와 login_challenge를 넘긴다', () => {
    expect(accountHref('verification', 'f1', 'c1')).toBe(
      '/account/verification?flow=f1&login_challenge=c1'
    );
  });

  it('인가 요청 없이 로그인 링크를 만들면 앱에서 OAuth 로그인을 시작한다', () => {
    expect(accountHref('login', null, null)).toBe('/#/login');
  });
});

describe('safeTarget', () => {
  const base = 'http://localhost:8088/account/login';

  it('auth가 준 https 주소는 그대로 따른다', () => {
    expect(safeTarget('https://auth.example.com/oauth2/auth?x=1', base)).toBe(
      'https://auth.example.com/oauth2/auth?x=1'
    );
  });

  it('이 사이트의 상대 주소는 현재 주소를 기준으로 푼다', () => {
    expect(safeTarget('/account/verification?flow=f', base)).toBe(
      'http://localhost:8088/account/verification?flow=f'
    );
  });

  it('http, https가 아닌 주소는 따르지 않는다', () => {
    expect(safeTarget('mailto:help@example.com', base)).toBeNull();
    expect(safeTarget('ftp://example.com/file', base)).toBeNull();
  });

  it('주소로 읽을 수 없는 값은 따르지 않는다', () => {
    expect(safeTarget('http://', base)).toBeNull();
  });
});

describe('offersGoogle', () => {
  const withNodes = (nodes: Flow['ui']['nodes']): Flow => ({
    id: 'l1',
    ui: { action: '', nodes }
  });

  it('oidc 묶음의 google 버튼이 있으면 Google을 제공한다', () => {
    expect(
      offersGoogle(
        withNodes([
          { group: 'oidc', attributes: { name: 'provider', value: 'google' }, messages: [] }
        ])
      )
    ).toBe(true);
  });

  it('다른 제공자만 있으면 Google을 제공하지 않는다', () => {
    expect(
      offersGoogle(
        withNodes([
          { group: 'oidc', attributes: { name: 'provider', value: 'apple' }, messages: [] }
        ])
      )
    ).toBe(false);
  });

  it('oidc 묶음이 아닌 칸의 google 값은 보지 않는다', () => {
    expect(
      offersGoogle(
        withNodes([
          { group: 'default', attributes: { name: 'provider', value: 'google' }, messages: [] }
        ])
      )
    ).toBe(false);
  });
});

describe('accountLinkEmail', () => {
  const linking = (messages: Flow['ui']['messages']): Flow => ({
    id: 'l1',
    ui: {
      action: '',
      messages,
      nodes: [{ attributes: { name: 'identifier', value: 'haneul@example.com' }, messages: [] }]
    }
  });

  it('연결을 요청한 플로우면 연결할 계정의 이메일을 돌려준다', () => {
    expect(accountLinkEmail(linking([{ id: 1010016, text: '', type: 'info' }]))).toBe(
      'haneul@example.com'
    );
  });

  it('연결 요청 메시지가 없으면 이메일 칸에 값이 있어도 null이다', () => {
    expect(accountLinkEmail(linking([{ id: 4000006, text: '', type: 'error' }]))).toBeNull();
  });
});

describe('메일 링크의 인가 요청 복원', () => {
  function tab() {
    const values = new Map<string, string>();

    return {
      getItem: (key: string) => values.get(key) ?? null,
      setItem: (key: string, value: string) => {
        values.set(key, value);
      }
    };
  }

  it('같은 탭에 진행 중인 앱 요청이 있으면 주소에서 빠진 challenge를 복원한다', () => {
    const storage = tab();
    storage.setItem('momeet.oauth_pending', 'pending');
    accountLoginChallenge('original', storage);
    expect(accountLoginChallenge(null, storage)).toBe('original');
  });
  it('다른 탭이거나 앱 콜백이 끝났으면 이전 challenge를 쓰지 않는다', () => {
    const storage = tab();
    accountLoginChallenge('finished', storage);
    expect(accountLoginChallenge(null, storage)).toBeNull();
  });
  it('새 인가 요청이 오면 이전 요청 대신 새 challenge를 잇는다', () => {
    const storage = tab();
    storage.setItem('momeet.oauth_pending', 'pending');
    accountLoginChallenge('old', storage);
    accountLoginChallenge('new', storage);
    expect(accountLoginChallenge(null, storage)).toBe('new');
  });
  describe('저장한 지 10분까지', () => {
    const saved = Date.UTC(2026, 11, 3, 9, 0, 0);

    afterEach(() => {
      vi.useRealTimers();
    });

    function savedAt(at: number) {
      const storage = tab();

      storage.setItem('momeet.oauth_pending', 'pending');
      vi.useFakeTimers({ now: at });
      accountLoginChallenge('original', storage);

      return storage;
    }

    it('10분이 되기 직전이면 복원한다', () => {
      const storage = savedAt(saved);

      vi.setSystemTime(saved + 10 * 60 * 1000 - 1);
      expect(accountLoginChallenge(null, storage)).toBe('original');
    });

    it('10분이 되었거나 지났으면 복원하지 않는다', () => {
      const storage = savedAt(saved);

      vi.setSystemTime(saved + 10 * 60 * 1000);
      expect(accountLoginChallenge(null, storage)).toBeNull();
      vi.setSystemTime(saved + 60 * 60 * 1000);
      expect(accountLoginChallenge(null, storage)).toBeNull();
    });

    it('저장한 시각이 없으면 복원하지 않는다', () => {
      const storage = tab();

      storage.setItem('momeet.oauth_pending', 'pending');
      storage.setItem('momeet.account_login_challenge', 'original');
      expect(accountLoginChallenge(null, storage)).toBeNull();
    });

    it('저장한 시각이 숫자가 아니면 복원하지 않는다', () => {
      const storage = savedAt(saved);

      storage.setItem('momeet.account_login_challenge.at', 'yesterday');
      expect(accountLoginChallenge(null, storage)).toBeNull();
    });
  });

  it('저장소를 쓸 수 없어도 주소의 challenge를 잃지 않는다', () => {
    const storage = {
      getItem: () => {
        throw new Error('disabled');
      },
      setItem: () => {
        throw new Error('disabled');
      }
    };

    expect(accountLoginChallenge('from-url', storage)).toBe('from-url');
    expect(accountLoginChallenge(null, storage)).toBeNull();
  });
});
