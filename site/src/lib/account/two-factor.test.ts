import { describe, expect, it } from 'vitest';
import { AUTH_PUBLIC_URL } from '$app/env/public';
import type { AuthResponse, Flow, UiNode } from './auth';
import { TurnstileFailure } from './turnstile.svelte';
import {
  approvalReturn,
  approvalSecondFactorUrl,
  reauthUrl,
  recoveryCodes,
  requiresSecondFactor,
  secondFactorLoginUrl,
  secondFactorStep,
  sendVerified,
  totpSetup,
  twoFactorView
} from './two-factor';

const selfService = `${AUTH_PUBLIC_URL}/identity/self-service`;

function input(group: string, name: string, value = ''): UiNode {
  return { type: 'input', group, attributes: { name, value }, messages: [] };
}

function flow(nodes: UiNode[], extra: Partial<Flow> = {}): Flow {
  return {
    id: 'f1',
    ui: {
      action: `${selfService}/settings?flow=f1`,
      nodes: [input('default', 'csrf_token'), ...nodes]
    },
    ...extra
  };
}

// Kratos v26.2.0이 2차 인증 플로우에 두는 칸
const totpCode = [input('totp', 'totp_code'), input('totp', 'method', 'totp')];

const lookupCode = [
  input('lookup_secret', 'lookup_secret'),
  input('lookup_secret', 'method', 'lookup_secret')
];

const qr: UiNode = {
  type: 'img',
  group: 'totp',
  attributes: { id: 'totp_qr', src: 'data:image/png;base64,iVBORw0KGgo=' },
  messages: []
};

const secretKey: UiNode = {
  type: 'text',
  group: 'totp',
  attributes: {
    id: 'totp_secret_key',
    text: {
      id: 1050006,
      text: 'PJPWHY33JWV7G6R4',
      type: 'info',
      context: { secret: 'PJPWHY33JWV7G6R4' }
    }
  },
  messages: []
};

const newCodes: UiNode = {
  type: 'text',
  group: 'lookup_secret',
  attributes: {
    id: 'lookup_secret_codes',
    text: {
      id: 1050015,
      text: 'dofv46as, 18ysupgr',
      type: 'info',
      context: {
        secrets: [
          { id: 1050009, text: 'dofv46as', type: 'info' },
          { id: 1050009, text: '18ysupgr', type: 'info' }
        ]
      }
    }
  },
  messages: []
};

describe('secondFactorStep', () => {
  it('2차 인증을 받지 않는 로그인 플로우면 단계가 없다', () => {
    expect(
      secondFactorStep(flow([input('password', 'password')], { requested_aal: 'aal1' }))
    ).toBeNull();
  });

  it('인증 앱을 등록한 계정이면 인증 앱 코드부터 받는다', () => {
    expect(secondFactorStep(flow([...totpCode, ...lookupCode], { requested_aal: 'aal2' }))).toBe(
      'totp'
    );
  });

  it('복구 코드만 남은 계정이면 복구 코드를 받는다', () => {
    expect(secondFactorStep(flow(lookupCode, { requested_aal: 'aal2' }))).toBe('lookup_secret');
  });

  it('2차 인증을 등록하지 않은 계정이면 칸이 없어 등록부터 한다', () => {
    expect(secondFactorStep(flow([], { requested_aal: 'aal2' }))).toBe('enrol');
  });
});

describe('requiresSecondFactor', () => {
  it('문서 주소를 client_id로 쓰는 클라이언트만 2차 인증을 요구한다', () => {
    const owned = (owner: string) => flow([], { oauth2_login_request: { client: { owner } } });

    expect(requiresSecondFactor(owned('client-id-metadata-document'))).toBe(true);
    expect(requiresSecondFactor(owned('first-party'))).toBe(false);
    expect(requiresSecondFactor(flow([]))).toBe(false);
  });
});

describe('secondFactorLoginUrl', () => {
  it('이미 2차 인증을 마친 세션에서도 코드를 새로 받도록 refresh=true를 붙여 같은 인가 요청으로 만든다', () => {
    expect(secondFactorLoginUrl('ch 1')).toBe(
      `${selfService}/login/browser?refresh=true&aal=aal2&login_challenge=ch+1`
    );
  });
});

const site = 'https://login.momeet.date';

describe('approvalSecondFactorUrl', () => {
  it('2차 인증을 다시 받는 로그인 플로우를 만들고, 돌아올 곳은 같은 인가 요청의 승인 화면에 2차 인증을 거쳤다는 표시를 붙인 주소다', () => {
    const url = new URL(
      approvalSecondFactorUrl('cc 1', `${site}/account/consent?consent_challenge=cc+1`)
    );

    expect(`${url.origin}${url.pathname}`).toBe(`${selfService}/login/browser`);
    expect(url.searchParams.get('refresh')).toBe('true');
    expect(url.searchParams.get('aal')).toBe('aal2');
    expect(url.searchParams.get('login_challenge')).toBeNull();
    expect(url.searchParams.get('return_to')).toBe(
      `${site}/account/consent?consent_challenge=cc+1&second_factor=1`
    );
  });

  it('지금 주소의 다른 값은 돌아올 곳에 싣지 않는다', () => {
    const url = new URL(
      approvalSecondFactorUrl(
        'cc-1',
        `${site}/account/consent?consent_challenge=cc-1&second_factor=1&x=y#z`
      )
    );

    expect(url.searchParams.get('return_to')).toBe(
      `${site}/account/consent?consent_challenge=cc-1&second_factor=1`
    );
  });
});

describe('approvalReturn', () => {
  const base = `${site}/account/two-factor`;

  it('이 사이트의 승인 화면 주소면 그대로 돌려준다', () => {
    const back = `${site}/account/consent?consent_challenge=cc-1&second_factor=1`;

    expect(approvalReturn(back, base)).toBe(back);
  });

  it('다른 출처의 같은 경로는 쓰지 않는다', () => {
    expect(
      approvalReturn('https://elsewhere.example/account/consent?consent_challenge=cc-1', base)
    ).toBeNull();
  });

  it('이 사이트의 다른 화면이나 앱 주소는 쓰지 않는다', () => {
    expect(approvalReturn(`${site}/account/settings`, base)).toBeNull();
    expect(approvalReturn(`${site}/#/mypage`, base)).toBeNull();
    expect(approvalReturn(`${site}/account/consent/../settings`, base)).toBeNull();
  });

  it('http, https가 아니거나 읽을 수 없는 주소는 쓰지 않는다', () => {
    expect(approvalReturn('javascript:alert(1)//account/consent', base)).toBeNull();
    expect(approvalReturn('http://[', base)).toBeNull();
    expect(approvalReturn('', base)).toBeNull();
  });
});

describe('twoFactorView와 설정 플로우의 칸', () => {
  it('등록하지 않은 계정이면 QR 코드와 키로 등록한다', () => {
    const enrol = flow([
      qr,
      secretKey,
      ...totpCode,
      input('lookup_secret', 'lookup_secret_regenerate', 'true')
    ]);

    expect(twoFactorView(enrol)).toBe('enrol');
    expect(totpSetup(enrol)).toEqual({
      qr: 'data:image/png;base64,iVBORw0KGgo=',
      secret: 'PJPWHY33JWV7G6R4'
    });
  });

  it('인증 앱을 등록한 계정이면 관리 화면이고 QR 코드가 없다', () => {
    const manage = flow([
      input('totp', 'totp_unlink', 'true'),
      input('lookup_secret', 'lookup_secret_disable', 'true')
    ]);

    expect(twoFactorView(manage)).toBe('manage');
    expect(totpSetup(manage)).toBeNull();
  });

  it('복구 코드를 새로 만들어 확인을 기다리면 그 코드를 보인다', () => {
    const codes = flow([
      input('totp', 'totp_unlink', 'true'),
      newCodes,
      input('lookup_secret', 'lookup_secret_confirm', 'true')
    ]);

    expect(twoFactorView(codes)).toBe('codes');
    expect(recoveryCodes(codes)).toEqual(['dofv46as', '18ysupgr']);
  });

  it('보관한 코드를 다시 보이는 응답(확인 버튼 없음)은 새 코드로 보지 않는다', () => {
    const revealed = flow([input('totp', 'totp_unlink', 'true'), newCodes]);

    expect(twoFactorView(revealed)).toBe('manage');
  });

  it('QR 코드가 data: 그림이 아니면 쓰지 않는다', () => {
    const remote = flow([
      { ...qr, attributes: { id: 'totp_qr', src: 'https://example.com/qr.png' } },
      secretKey
    ]);

    expect(totpSetup(remote)).toBeNull();
  });
});

function res(status: number, body: AuthResponse['body']): AuthResponse {
  return { status, body, retryAfter: null };
}

describe('reauthUrl', () => {
  const here = 'http://localhost:5173/account/two-factor?flow=s1';

  it('세션이 오래되어 다시 로그인해야 하면 Kratos가 준 로그인 주소로 가고 이 화면으로 돌아온다', () => {
    const url = reauthUrl(
      res(403, {
        error: { id: 'session_refresh_required' },
        redirect_browser_to: `${selfService}/login/browser?refresh=true&return_to=${encodeURIComponent(`${selfService}/settings?flow=s1`)}`
      }),
      here
    );

    expect(url).toBe(
      `${selfService}/login/browser?refresh=true&return_to=${encodeURIComponent(here)}`
    );
  });

  it('2차 인증을 마치지 않은 세션이면 Kratos가 준 2차 인증 로그인으로 가고 이 화면으로 돌아온다', () => {
    const url = reauthUrl(
      res(403, {
        error: { id: 'session_aal2_required' },
        redirect_browser_to: `${selfService}/login/browser?aal=aal2&return_to=x`
      }),
      here
    );

    expect(url).toBe(`${selfService}/login/browser?aal=aal2&return_to=${encodeURIComponent(here)}`);
  });

  it('세션이 없으면 로그인한 뒤 이 화면으로 돌아온다', () => {
    expect(reauthUrl(res(401, { error: { id: 'session_inactive' } }), here)).toBe(
      `${selfService}/login/browser?return_to=${encodeURIComponent(here)}`
    );
  });

  it('다시 로그인할 일이 아니거나 Kratos가 주소를 주지 않으면 없다', () => {
    expect(reauthUrl(res(400, { error: { id: 'security_csrf_violation' } }), here)).toBeNull();
    expect(reauthUrl(res(403, { error: { id: 'session_refresh_required' } }), here)).toBeNull();
  });
});

describe('sendVerified', () => {
  const ok = res(200, {});

  it('Turnstile이 있으면 새 토큰을 요청에 넘긴다', async () => {
    const turnstile = {
      send: <T>(request: (token: string) => Promise<T>) => request('token-1')
    };

    const tokens: Array<string | undefined> = [];

    await sendVerified(turnstile, async (token) => {
      tokens.push(token);

      return ok;
    });

    expect(tokens).toEqual(['token-1']);
  });

  it('토큰을 받지 못하면 보내지 않고 null이다', async () => {
    const turnstile = { send: <T>(): Promise<T> => Promise.reject(new TurnstileFailure()) };

    let sent = false;

    const result = await sendVerified(turnstile, async () => {
      sent = true;

      return ok;
    });

    expect(result).toBeNull();
    expect(sent).toBe(false);
  });

  it('Turnstile 사이트 키가 없으면 토큰 없이 보낸다', async () => {
    expect(await sendVerified(null, async (token) => res(200, { id: String(token) }))).toEqual(
      res(200, { id: 'undefined' })
    );
  });
});
