import { describe, expect, it } from 'vitest';
import { AUTH_PUBLIC_URL } from '$app/env/public';
import type { AuthBody, AuthResponse, Flow } from './auth';
import {
  afterLogin,
  afterLoginStart,
  afterRecovery,
  afterRegistration,
  afterSettings,
  consentGrants,
  loadOAuthLoginFlow,
  recoverSignedIn,
  submitVerification
} from './steps';

function res(status: number, body: AuthBody): AuthResponse {
  return { status, body, retryAfter: null };
}

const flow: Flow = {
  id: 'v1',
  state: 'sent_email',
  ui: {
    action: 'http://localhost:8080/identity/self-service/verification?flow=v1',
    nodes: [{ attributes: { name: 'csrf_token', value: 'c' }, messages: [] }]
  }
};

describe('afterLogin', () => {
  it('이메일 인증 전 계정이면 받은 인증 플로우로 이메일 인증 화면에 간다', () => {
    const outcome = afterLogin(
      res(403, {
        error: {
          id: 'session_verified_address_required',
          details: {
            continue_with: [
              { action: 'redirect_browser_to' },
              { action: 'show_verification_ui', flow: { id: 'v9' } }
            ]
          }
        }
      }),
      'ch1'
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: '/account/verification?flow=v9&login_challenge=ch1'
    });
  });

  it('login_challenge 없이 로그인하면 세션만 받고 로그인했다고 본다', () => {
    expect(afterLogin(res(200, { session: { id: 's' } }), null)).toEqual({ kind: 'signed-in' });
  });

  it('로그인하면 Hydra가 준 주소로 가게 한다', () => {
    const outcome = afterLogin(
      res(422, {
        error: { id: 'browser_location_change_required' },
        redirect_browser_to: 'http://localhost:8080/oauth2/auth?login_verifier=x'
      }),
      'ch1'
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: 'http://localhost:8080/oauth2/auth?login_verifier=x',
      replace: true
    });
  });
});

describe('afterLoginStart', () => {
  const unknownChallenge = res(400, {
    error: {
      code: 400,
      reason: 'Unable to get OAuth 2.0 Login Challenge.',
      message: 'The request was malformed or contained invalid parameters'
    }
  });

  it.each([
    ['없는 인가 요청(400)', unknownChallenge],
    ['만료된 플로우(410)', res(410, { error: { id: 'self_service_flow_expired' } })]
  ])('login_challenge로 플로우를 만들 때 %s이 오면 처음부터 다시 로그인하게 한다', (_, answer) => {
    expect(afterLoginStart(answer, 'ch1')).toEqual({ kind: 'request-expired' });
  });

  it.each([
    ['연결하지 못하면', res(0, {})],
    ['요청 제한에 걸리면', res(429, {})],
    ['서버 오류가 나면', res(502, {})]
  ])('login_challenge로 플로우를 만들 때 %s 다시 시도할 수 있게 알린다', (_, answer) => {
    expect(afterLoginStart(answer, 'ch1')).toMatchObject({ kind: 'failed' });
  });

  it('login_challenge 없이 만들지 못하면 처음부터 다시 로그인하게 하지 않는다', () => {
    expect(afterLoginStart(unknownChallenge, null)).toMatchObject({ kind: 'failed' });
  });

  it('login_challenge로 플로우를 받으면 그 플로우로 계속한다', () => {
    expect(afterLoginStart(res(200, flow), 'ch1')).toMatchObject({ kind: 'flow' });
  });
});

describe('afterRegistration', () => {
  it('가입하면 continue_with에서 인증 플로우를 찾아 이메일 인증 화면에 간다', () => {
    const outcome = afterRegistration(
      res(200, {
        continue_with: [
          { action: 'set_ory_session_token' },
          { action: 'show_verification_ui', flow: { id: 'v2' } }
        ]
      }),
      null
    );

    expect(outcome).toEqual({ kind: 'go', url: '/account/verification?flow=v2' });
  });

  it('이미 가입된 이메일이면 플로우로 돌아와 메시지를 보인다', () => {
    expect(afterRegistration(res(400, flow), null)).toEqual({ kind: 'flow', flow });
  });
});

describe('afterRecovery', () => {
  it('코드를 확인하면 설정 플로우와 login_challenge를 넘겨 설정 변경 화면에 간다', () => {
    const outcome = afterRecovery(
      res(200, { ...flow, continue_with: [{ action: 'show_settings_ui', flow: { id: 's1' } }] }),
      'ch2'
    );

    expect(outcome).toEqual({ kind: 'go', url: '/account/settings?flow=s1&login_challenge=ch2' });
  });

  it('코드를 보낸 뒤에는 같은 플로우로 계속한다', () => {
    expect(afterRecovery(res(200, flow), null)).toEqual({ kind: 'flow', flow });
  });
});

describe('afterSettings', () => {
  it('세션이 없으면 계정 복구로 가게 한다', () => {
    const outcome = afterSettings(res(401, { error: { id: 'session_inactive' } }));

    expect(outcome.kind).toBe('recover');
  });

  it('계정 복구로 만든 세션이 아니면 계정 복구로 가게 한다', () => {
    const outcome = afterSettings(res(403, { error: { id: 'settings_require_email_recovery' } }));

    expect(outcome).toEqual({
      kind: 'recover',
      notice: {
        text: '비밀번호를 바꾸려면 메일로 받은 코드로 본인을 확인해주세요',
        tone: 'error'
      }
    });
  });

  it('비밀번호를 바꾸면 success 상태의 플로우로 계속한다', () => {
    const done = { ...flow, state: 'success' };

    expect(afterSettings(res(200, done))).toEqual({ kind: 'flow', flow: done });
  });
});

describe('submitVerification', () => {
  it('맞는 코드에 404가 오면 플로우를 다시 읽어 인증 결과를 받는다', async () => {
    const urls: string[] = [];

    const fetcher: typeof fetch = async (input) => {
      urls.push(String(input));

      return urls.length === 1
        ? new Response('{}', { status: 404 })
        : new Response(JSON.stringify({ ...flow, state: 'passed_challenge' }), { status: 200 });
    };

    const result = await submitVerification(fetcher, flow, { method: 'code', code: '123456' });

    expect(result.body.state).toBe('passed_challenge');
    expect(urls[1]).toBe(`${AUTH_PUBLIC_URL}/identity/self-service/verification/flows?id=v1`);
  });

  it('404가 아니면 제출 응답을 그대로 돌려준다', async () => {
    const fetcher: typeof fetch = async () => new Response(JSON.stringify(flow), { status: 200 });

    const result = await submitVerification(fetcher, flow, { method: 'code', code: '000000' });

    expect(result.body.id).toBe('v1');
  });
});

describe('recoverSignedIn', () => {
  const self = `${AUTH_PUBLIC_URL}/identity/self-service`;

  const recovery: Flow = {
    id: 'rc1',
    state: 'choose_method',
    ui: {
      action: `${self}/recovery?flow=rc1`,
      nodes: [{ attributes: { name: 'csrf_token', value: 'c-rc1' }, messages: [] }]
    }
  };

  // 차례로 응답하고 받은 요청을 남기는 fetch
  function server(...answers: Array<[number, AuthBody]>) {
    const sent: Array<{ url: string; body: string }> = [];

    const fetcher: typeof fetch = async (input, init) => {
      sent.push({ url: String(input), body: String(init?.body ?? '') });
      const [status, body] = answers[sent.length - 1] ?? [500, {}];

      return new Response(status === 204 ? null : JSON.stringify(body), { status });
    };

    return { fetcher, sent };
  }

  it('세션을 끝낸 뒤 새 복구 플로우를 만들고 그 플로우의 csrf_token과 함께 이메일을 낸다', async () => {
    const { fetcher, sent } = server(
      [200, { logout_url: `${self}/logout?token=t` }],
      [204, {}],
      [200, recovery],
      [200, { ...recovery, state: 'sent_email' }]
    );

    const result = await recoverSignedIn(fetcher, 'haneul@example.com');

    expect(sent.map((s) => s.url)).toEqual([
      `${self}/logout/browser`,
      `${self}/logout?token=t`,
      `${self}/recovery/browser`,
      `${self}/recovery?flow=rc1`
    ]);
    expect(JSON.parse(sent[3].body)).toEqual({
      method: 'code',
      email: 'haneul@example.com',
      csrf_token: 'c-rc1'
    });
    expect(result.body.state).toBe('sent_email');
  });

  it('끝낼 세션이 이미 없으면 그대로 복구 플로우를 만들어 이메일을 낸다', async () => {
    const { fetcher, sent } = server(
      [401, { error: { id: 'session_inactive' } }],
      [200, recovery],
      [200, { ...recovery, state: 'sent_email' }]
    );

    const result = await recoverSignedIn(fetcher, 'haneul@example.com');

    expect(sent.map((s) => s.url)).toEqual([
      `${self}/logout/browser`,
      `${self}/recovery/browser`,
      `${self}/recovery?flow=rc1`
    ]);
    expect(result.body.state).toBe('sent_email');
  });

  it('세션을 끝내지 못하면 플로우를 만들지 않고 그 응답을 돌려준다', async () => {
    const { fetcher, sent } = server([200, { logout_url: `${self}/logout?token=t` }], [500, {}]);

    const result = await recoverSignedIn(fetcher, 'haneul@example.com');

    expect(sent).toHaveLength(2);
    expect(result.status).toBe(500);
  });

  it('세션을 끝낸 뒤에도 플로우가 만들어지지 않으면 이메일을 내지 않고 그 응답을 돌려준다', async () => {
    const { fetcher, sent } = server(
      [200, { logout_url: `${self}/logout?token=t` }],
      [204, {}],
      [400, { error: { id: 'session_already_available' } }]
    );

    const result = await recoverSignedIn(fetcher, 'haneul@example.com');

    expect(sent).toHaveLength(3);
    expect(result.body.error?.id).toBe('session_already_available');
  });
});

describe('loadOAuthLoginFlow', () => {
  const self = `${AUTH_PUBLIC_URL}/identity/self-service`;

  const login = (id: string, refresh = false): AuthBody => ({
    id,
    refresh,
    oauth2_login_challenge: 'ch-1',
    ui: { action: `${self}/login?flow=${id}`, nodes: [] }
  });

  // 차례로 응답하고 받은 요청의 주소(쿼리 없이)를 남기는 fetch. 응답이 없으면 연결하지 못한다
  function server(...answers: Array<[number, AuthBody]>) {
    const sent: string[] = [];

    const fetcher: typeof fetch = async (input) => {
      sent.push(String(input).split('?')[0]);
      const answer = answers.shift();

      if (!answer) throw new TypeError('Failed to fetch');

      return new Response(answer[0] === 204 ? null : JSON.stringify(answer[1]), {
        status: answer[0]
      });
    };

    return { fetcher, sent };
  }

  it('남은 세션의 플로우를 받으면 세션을 끝내고 같은 인가 요청으로 새 플로우를 만든다', async () => {
    const { fetcher, sent } = server(
      [200, login('l1', true)],
      [200, { logout_url: `${self}/logout?token=t` }],
      [204, {}],
      [200, login('l2')]
    );

    const result = await loadOAuthLoginFlow(fetcher, null, 'ch-1');

    expect(result.body.id).toBe('l2');
    expect(sent).toEqual([
      `${self}/login/browser`,
      `${self}/logout/browser`,
      `${self}/logout`,
      `${self}/login/browser`
    ]);
  });

  it('주소에 인가 요청이 없어도 플로우에 인가 요청이 있으면 그 요청으로 새 플로우를 만든다', async () => {
    const urls: string[] = [];

    const answers: Array<[number, AuthBody]> = [
      [200, login('l1', true)],
      [401, {}],
      [200, login('l2')]
    ];

    const fetcher: typeof fetch = async (input) => {
      urls.push(String(input));
      const [status, body] = answers.shift() ?? [0, {}];

      return new Response(JSON.stringify(body), { status });
    };

    await loadOAuthLoginFlow(fetcher, 'l1', null);

    expect(urls.at(-1)).toBe(`${self}/login/browser?refresh=true&login_challenge=ch-1`);
  });

  it('인가 요청이 없는 플로우면 남은 세션의 플로우여도 세션을 끝내지 않는다', async () => {
    const { fetcher, sent } = server([
      200,
      { ...login('l1', true), oauth2_login_challenge: undefined }
    ]);

    const result = await loadOAuthLoginFlow(fetcher, null, null);

    expect(result.body.id).toBe('l1');
    expect(sent).toEqual([`${self}/login/browser`]);
  });

  it('세션을 끝내지 못하면 받은 플로우를 돌려준다', async () => {
    const { fetcher, sent } = server([200, login('l1', true)], [500, {}]);

    const result = await loadOAuthLoginFlow(fetcher, null, 'ch-1');

    expect(result.body.id).toBe('l1');
    expect(sent).toEqual([`${self}/login/browser`, `${self}/logout/browser`]);
  });
});

describe('consentGrants', () => {
  it('scope와 상관없이 이메일 주소와 이름을 받는다는 것을 맨 앞에 보인다', () => {
    expect(consentGrants(['openid'])).toEqual(['내 이메일 주소와 이름 보기']);
  });

  it('offline_access는 로그인 상태 유지로 설명한다', () => {
    expect(consentGrants(['openid', 'offline_access'])).toEqual([
      '내 이메일 주소와 이름 보기',
      '다시 로그인하지 않아도 로그인 상태 유지하기'
    ]);
  });

  it('설명을 정하지 않은 scope도 숨기지 않고 이름을 그대로 보인다', () => {
    expect(consentGrants(['openid', 'calendar.read'])).toEqual([
      '내 이메일 주소와 이름 보기',
      'calendar.read'
    ]);
  });
});
