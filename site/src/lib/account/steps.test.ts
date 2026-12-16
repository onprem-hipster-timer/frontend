import { describe, expect, it } from 'vitest';
import { AUTH_PUBLIC_URL } from '$app/env/public';
import type { Approval, AuthBody, AuthResponse, ClientIdMetadata, Flow } from './auth';
import {
  afterLogin,
  afterLoginStart,
  afterRecovery,
  afterRegistration,
  afterSettings,
  approvalGrants,
  consentClientName,
  consentGrants,
  loadOAuthLoginFlow,
  optInGrant,
  recoverSignedIn,
  submitVerification,
  urlClientGrants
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
      'ch1',
      loginFlow()
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: '/account/verification?flow=v9&login_challenge=ch1'
    });
  });

  it('login_challenge 없이 로그인하면 세션만 받고 로그인했다고 본다', () => {
    expect(afterLogin(res(200, { session: { id: 's' } }), null, loginFlow())).toEqual({
      kind: 'signed-in'
    });
  });

  it('로그인하면 Hydra가 준 주소로 가게 한다', () => {
    const outcome = afterLogin(
      res(422, {
        error: { id: 'browser_location_change_required' },
        redirect_browser_to: 'http://localhost:8080/oauth2/auth?login_verifier=x'
      }),
      'ch1',
      loginFlow()
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: 'http://localhost:8080/oauth2/auth?login_verifier=x',
      replace: true
    });
  });

  it('돌아갈 곳이 있는 플로우로 로그인하면 Kratos가 준 그 주소로 가고 로그인 화면은 방문 기록에 남기지 않는다', () => {
    const outcome = afterLogin(
      res(200, {
        session: { id: 's' },
        continue_with: [
          {
            action: 'redirect_browser_to',
            redirect_browser_to: 'http://localhost:5173/account/two-factor?flow=s1'
          }
        ]
      }),
      null,
      loginFlow({ return_to: 'http://localhost:5173/account/two-factor?flow=s1' })
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: 'http://localhost:5173/account/two-factor?flow=s1',
      replace: true
    });
  });

  it('돌아갈 곳이 없는 플로우면 Kratos가 기본 주소를 주어도 로그인했다는 것만 알린다', () => {
    const outcome = afterLogin(
      res(200, {
        session: { id: 's' },
        continue_with: [
          { action: 'redirect_browser_to', redirect_browser_to: 'http://localhost:5173/' }
        ]
      }),
      null,
      loginFlow()
    );

    expect(outcome).toEqual({ kind: 'signed-in' });
  });

  const toHydra = res(422, {
    error: { id: 'browser_location_change_required' },
    redirect_browser_to: 'http://localhost:8080/oauth2/auth?login_verifier=x'
  });

  it('문서 주소를 client_id로 쓰는 클라이언트도 비밀번호 단계를 마치면 다른 로그인 플로우를 만들지 않고 Hydra가 준 주소로 간다', () => {
    const outcome = afterLogin(toHydra, 'ch1', loginFlow({ owner: 'client-id-metadata-document' }));

    expect(outcome).toEqual({
      kind: 'go',
      url: 'http://localhost:8080/oauth2/auth?login_verifier=x',
      replace: true
    });
  });

  it('비밀번호가 틀리면 그 플로우로 남는다', () => {
    const wrong = loginFlow({ owner: 'client-id-metadata-document' });

    const outcome = afterLogin(res(400, wrong), 'ch1', wrong);

    expect(outcome.kind).toBe('flow');
  });
});

// 로그인 플로우. owner는 인가 요청 클라이언트의 owner다
function loginFlow(
  options: { owner?: string; requested_aal?: string; return_to?: string } = {}
): Flow {
  return {
    id: 'l1',
    requested_aal: options.requested_aal ?? 'aal1',
    return_to: options.return_to,
    oauth2_login_request: options.owner ? { client: { owner: options.owner } } : undefined,
    ui: { action: `${AUTH_PUBLIC_URL}/identity/self-service/login?flow=l1`, nodes: [] }
  };
}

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
  const settingsUrl = 'https://mo.momeet.date/account/settings?flow=s1';

  it('세션이 없으면 계정 복구로 가게 한다', () => {
    const outcome = afterSettings(res(401, { error: { id: 'session_inactive' } }), settingsUrl);

    expect(outcome.kind).toBe('recover');
  });

  it('계정 복구로 만든 세션이 아니면 계정 복구로 가게 한다', () => {
    const outcome = afterSettings(
      res(403, { error: { id: 'settings_require_email_recovery' } }),
      settingsUrl
    );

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

    expect(afterSettings(res(200, done), settingsUrl)).toEqual({ kind: 'flow', flow: done });
  });

  it('2차 인증을 마치지 않은 세션이면 Kratos가 준 2차 인증 로그인으로 가고 이 화면으로 돌아온다', () => {
    const login = `${AUTH_PUBLIC_URL}/identity/self-service/login/browser`;

    const outcome = afterSettings(
      res(403, {
        error: { id: 'session_aal2_required' },
        redirect_browser_to: `${login}?aal=aal2`
      }),
      settingsUrl
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: `${login}?aal=aal2&return_to=${encodeURIComponent(settingsUrl)}`
    });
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

  it('2차 인증을 받는 플로우는 남은 세션의 플로우여도 세션을 끝내지 않고 그대로 돌려준다', async () => {
    const { fetcher, sent } = server([200, { ...login('l1', true), requested_aal: 'aal2' }]);

    const result = await loadOAuthLoginFlow(fetcher, 'l1', 'ch-1');

    expect(result.body.id).toBe('l1');
    expect(sent).toEqual([`${self}/login/flows`]);
  });
});

describe('consentGrants', () => {
  it('scope와 상관없이 이메일 주소와 이름을 받는다는 것을 맨 앞에 보인다', () => {
    expect(consentGrants(['openid'])).toEqual([
      { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' }
    ]);
  });

  it('offline_access는 계속 연결하기로 설명한다', () => {
    expect(consentGrants(['openid', 'offline_access'])).toEqual([
      { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' },
      { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' }
    ]);
  });

  it('설명을 정하지 않은 scope도 숨기지 않고 이름을 그대로 보인다', () => {
    expect(consentGrants(['openid', 'calendar.read'])).toEqual([
      { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' },
      { kind: 'scope', text: 'calendar.read' }
    ]);
  });
});

const metadata: ClientIdMetadata = {
  trusted: false,
  client_id_host: 'tool.example.net',
  declared_name: '일정 정리 도우미',
  redirect_host: 'tool.example.net',
  loopback_redirect: false,
  new_domain: 'no',
  read_requested: true,
  write_requested: true
};

describe('consentClientName', () => {
  it('일반 클라이언트는 client_name을, 없으면 client_id를 쓴다', () => {
    expect(consentClientName({ client_id: 'c1', client_name: '스터디 플래너' })).toBe(
      '스터디 플래너'
    );
    expect(consentClientName({ client_id: 'planner-web', client_name: '' })).toBe('planner-web');
  });

  it('이름을 보여 주는 주소 클라이언트는 client_name을 쓴다', () => {
    expect(
      consentClientName({
        client_name: '일정 정리 도우미',
        client_id_metadata: { ...metadata, trusted: true }
      })
    ).toBe('일정 정리 도우미');
  });

  it('확인되지 않은 주소 클라이언트는 앱이 밝힌 이름 대신 client_id의 호스트를 쓴다', () => {
    expect(consentClientName({ client_name: '', client_id_metadata: metadata })).toBe(
      'tool.example.net'
    );
  });

  it('결과를 이 기기의 앱이 받으면 이름을 보여 주라고 해도 호스트를 쓴다', () => {
    expect(
      consentClientName({
        client_name: '일정 정리 도우미',
        client_id_metadata: {
          ...metadata,
          trusted: true,
          loopback_redirect: true,
          redirect_host: 'localhost'
        }
      })
    ).toBe('tool.example.net');
  });
});

describe('urlClientGrants', () => {
  it('이메일 주소와 이름 보기는 넣지 않고, 읽기를 요청하면 일정, 할 일, 약속 보기를, offline_access를 요청하면 계속 연결하기를 넣는다', () => {
    expect(urlClientGrants(metadata, ['mcp:read', 'mcp:write', 'offline_access'])).toEqual([
      { kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' },
      { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' }
    ]);
  });

  it('쓰기만 요청하면 수정하는 권한을 넣지 않아 목록이 빈다', () => {
    expect(urlClientGrants({ ...metadata, read_requested: false }, ['mcp:write'])).toEqual([]);
  });
});

describe('optInGrant', () => {
  it('mcp:visibility는 공개 범위 바꾸기로 설명한다', () => {
    expect(optInGrant('mcp:visibility')).toEqual({
      kind: 'visibility',
      scope: 'mcp:visibility',
      text: '공개 범위를 대신 바꿔 주기',
      description: '켜면 이 앱이 일정, 할 일, 약속을 누구에게 보일지 바꿀 수 있어요.'
    });
  });

  it('설명을 정하지 않은 scope는 설명 없이 이름을 그대로 보인다', () => {
    expect(optInGrant('mcp:export')).toEqual({
      kind: 'scope',
      scope: 'mcp:export',
      text: 'mcp:export',
      description: ''
    });
  });
});

describe('approvalGrants', () => {
  const tool: Approval = {
    client_id: 'https://tool.example.net/oauth/client.json',
    client_name: '',
    granted_scope: ['mcp:read', 'mcp:write', 'offline_access'],
    handled_at: '2026-12-05T09:30:00Z',
    client_id_metadata: {
      trusted: false,
      client_id_host: 'tool.example.net',
      declared_name: '',
      read_granted: true,
      write_granted: true
    }
  };

  it('주소로 된 클라이언트는 준 권한에 따라 보기, 수정하기, 계속 연결하기를 차례로 넣고 이메일 주소와 이름 보기는 넣지 않는다', () => {
    expect(approvalGrants(tool)).toEqual([
      { kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' },
      { kind: 'write', text: '내 일정, 할 일, 약속을 대신 적고 고쳐 주기' },
      { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' }
    ]);
  });

  it('주소로 된 클라이언트에 켜서 준 scope가 있으면 수정하기 다음에 넣고, 설명을 정하지 않은 scope는 이름을 그대로 넣는다', () => {
    expect(
      approvalGrants({
        ...tool,
        client_id_metadata: {
          ...tool.client_id_metadata!,
          opt_in_granted: ['mcp:visibility', 'mcp:export']
        }
      })
    ).toEqual([
      { kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' },
      { kind: 'write', text: '내 일정, 할 일, 약속을 대신 적고 고쳐 주기' },
      { kind: 'visibility', text: '공개 범위를 대신 바꿔 주기' },
      { kind: 'scope', text: 'mcp:export' },
      { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' }
    ]);
  });

  it('주소로 된 클라이언트에 읽기만 주었으면 보기만 넣는다', () => {
    expect(
      approvalGrants({
        ...tool,
        granted_scope: ['mcp:read'],
        client_id_metadata: { ...tool.client_id_metadata!, write_granted: false }
      })
    ).toEqual([{ kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' }]);
  });

  it('주소로 되지 않은 클라이언트는 클라이언트 승인 화면과 같은 설명을 쓴다', () => {
    expect(
      approvalGrants({
        client_id: 'partner-app',
        client_name: '캠퍼스 시간표',
        granted_scope: ['openid', 'offline_access', 'calendar.read'],
        handled_at: '2026-12-01T02:00:00Z'
      })
    ).toEqual([
      { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' },
      { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' },
      { kind: 'scope', text: 'calendar.read' }
    ]);
  });
});
