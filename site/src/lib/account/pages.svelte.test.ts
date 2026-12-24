// 계정 화면(src/routes/account)을 브라우저에서 그리고, auth 대신 정해 둔 응답을 돌려주며 동작을 확인한다
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { page } from 'vitest/browser';
import { render } from 'vitest-browser-svelte';
import { API_BASE_URL, AUTH_PUBLIC_URL } from '$app/env/public';
import ConnectedAppsPage from '../../routes/account/connected-apps/+page.svelte';
import ConsentPage from '../../routes/account/consent/+page.svelte';
import ErrorPage from '../../routes/account/error/+page.svelte';
import LoginPage from '../../routes/account/login/+page.svelte';
import RecoveryPage from '../../routes/account/recovery/+page.svelte';
import RegistrationPage from '../../routes/account/registration/+page.svelte';
import SettingsPage from '../../routes/account/settings/+page.svelte';
import TwoFactorPage from '../../routes/account/two-factor/+page.svelte';
import VerificationPage from '../../routes/account/verification/+page.svelte';
import ClientApprovalScreen from '#lib/components/ClientApprovalScreen.svelte';
import LoginScreen from '#lib/components/LoginScreen.svelte';
import {
  accountLoginChallenge,
  type Approval,
  type AuthBody,
  type ClientIdMetadata,
  type Flow
} from './auth';
import type { GuestResponse } from './guest';
import { chooseLocale } from './locale.svelte';
import { consentGrants } from './steps';
import '../../routes/layout.css';

// SvelteKit 앱 밖에서 그리므로 $app/env/public이 읽는 개발용 전역 값을 먼저 둔다
vi.hoisted(() => {
  Object.assign(globalThis, { __sveltekit_dev: { env: {} } });
});

// auth의 응답 본문이나 backend의 게스트 응답 본문
type Reply = { status: number; body: AuthBody | GuestResponse['body'] };

type Answer = Reply | Promise<Reply>;

type Sent = { method: string; url: string; body: string; headers: Headers };

// 주소에 path가 들어간 요청에 정해 둔 응답을 차례로 돌려준다. 받은 요청은 sent에 남는다
function auth(routes: Array<[string, Answer[]]>): Sent[] {
  const sent: Sent[] = [];
  const queues = routes.map(([path, answers]) => ({ path, answers: [...answers] }));

  vi.stubGlobal('fetch', async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);

    sent.push({
      method: init?.method ?? 'GET',
      url,
      body: String(init?.body ?? ''),
      headers: new Headers(init?.headers)
    });

    const queue = queues.find((q) => url.includes(q.path));
    const answer = await (queue?.answers.length === 1 ? queue.answers[0] : queue?.answers.shift());

    if (!answer) throw new TypeError('Failed to fetch');

    // 204에는 본문을 실을 수 없다
    return new Response(answer.status === 204 ? null : JSON.stringify(answer.body), {
      status: answer.status
    });
  });

  return sent;
}

function flow(id: string, nodes: Flow['ui']['nodes'] = [], state?: string): Flow {
  return {
    id,
    state,
    ui: {
      action: `${AUTH_PUBLIC_URL}/identity/self-service/submit?flow=${id}`,
      messages: [],
      nodes: [{ attributes: { name: 'csrf_token', value: `csrf-${id}` }, messages: [] }, ...nodes]
    }
  };
}

function openAt(search: string) {
  history.replaceState(null, '', `${location.pathname}${search}`);
}

type Visit = { url: string; type: NavigationType };

let stopWatching = () => {};

// 화면이 브라우저를 보낸 주소와 방식(push는 방문 기록에 남기고, replace는 지금 주소를 바꾼다).
// 테스트 화면이 바뀌지 않게 해시만 바꾸는 이동만 따른다. 주소를 연 뒤에 부른다
function watchNavigation(): Visit[] {
  const visits: Visit[] = [];

  const record = (event: NavigateEvent) => {
    visits.push({ url: event.destination.url, type: event.navigationType });

    if (!event.hashChange) event.preventDefault();
  };

  navigation.addEventListener('navigate', record);
  stopWatching = () => navigation.removeEventListener('navigate', record);

  return visits;
}

let originalSearch = '';

beforeEach(() => {
  originalSearch = location.search;
  sessionStorage.removeItem('momeet.account_login_challenge');
  sessionStorage.removeItem('momeet.oauth_pending');
  localStorage.removeItem('FlutterSecureStorage.momeet.oauth_tokens');
});

afterEach(() => {
  stopWatching();
  vi.unstubAllGlobals();
  history.replaceState(null, '', `${location.pathname}${originalSearch}`);
});

describe('로그인 화면', () => {
  // Hydra가 login_challenge를 붙여 연다
  beforeEach(() => openAt('?login_challenge=ch-1'));

  it('Hydra가 보낸 login_challenge와 refresh=true로 로그인 플로우를 만든다', async () => {
    const sent = auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    openAt('?login_challenge=ch-1');
    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(sent[0].url).toBe(
      `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&login_challenge=ch-1`
    );
  });

  it('주소에 login_challenge도 flow도 없으면 플로우를 만들지 않고 앱의 로그인으로 주소를 바꾼다', async () => {
    const sent = auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    openAt('');
    const visits = watchNavigation();

    await render(LoginPage);

    await vi.waitFor(() =>
      expect(visits).toEqual([{ url: new URL('/#/login', location.href).href, type: 'replace' }])
    );
    expect(sent).toEqual([]);
  });

  it('주소에 login_challenge가 없어도 같은 탭의 앱 요청에서 복원하면 그 인가 요청으로 플로우를 만든다', async () => {
    sessionStorage.setItem('momeet.oauth_pending', 'pending');
    accountLoginChallenge('ch-saved');

    const sent = auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    openAt('');
    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&login_challenge=ch-saved`
    ]);
    expect(visits).toEqual([]);
  });

  it('주소에 flow가 있으면 새로 만들지 않고 그 플로우를 읽는다', async () => {
    const sent = auth([['/login/flows', [{ status: 200, body: flow('l9') }]]]);

    openAt('?flow=l9');
    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/identity/self-service/login/flows?id=l9`
    ]);
  });

  it('회원가입과 비밀번호 찾기 링크에 login_challenge를 넘긴다', async () => {
    auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    openAt('?login_challenge=ch-1&return_to=https://example.com');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('link', { name: '회원가입' }))
      .toHaveAttribute('href', '/account/registration?login_challenge=ch-1');
    await expect
      .element(screen.getByRole('link', { name: '비밀번호를 잊으셨나요?' }))
      .toHaveAttribute('href', '/account/recovery?login_challenge=ch-1');
  });

  it('로그인을 연달아 눌러도 제출은 한 번만 보낸다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const pending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    const sent = auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      ['/submit', [pending]]
    ]);

    const screen = await render(LoginPage);
    const submit = screen.getByRole('button', { name: '로그인' });

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await submit.click();
    submit.element().dispatchEvent(new MouseEvent('click', { bubbles: true }));
    screen.container.querySelector('form')?.requestSubmit();

    await expect.element(submit).toBeDisabled();
    finish({ status: 400, body: flow('l1') });
    await expect.element(submit).toBeEnabled();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(1);
  });

  it('이메일이나 비밀번호가 틀리면 앱과 같은 문구로 알린다', async () => {
    const wrong = flow('l1');

    wrong.ui.messages = [
      { id: 4000006, text: 'The provided credentials are invalid', type: 'error' }
    ];
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      ['/submit', [{ status: 400, body: wrong }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('wrong-password');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이메일 또는 비밀번호가 올바르지 않습니다');
  });

  it('비밀번호 칸의 오류는 그 칸에 연결되어 읽힌다', async () => {
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      [
        '/submit',
        [
          {
            status: 400,
            body: flow('l1', [
              {
                attributes: { name: 'password' },
                messages: [{ id: 4000002, text: 'Property password is missing.', type: 'error' }]
              }
            ])
          }
        ]
      ]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByRole('button', { name: '로그인' }).click();

    const password = screen.getByLabelText('비밀번호', { exact: true });

    await expect.element(password).toHaveAttribute('aria-invalid', 'true');
    await expect.element(password).toHaveAccessibleDescription('필수 항목을 입력해주세요');
  });

  it('auth에 연결할 수 없으면 네트워크 연결을 확인하라고 알리고 제출할 수 없게 둔다', async () => {
    auth([]);

    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('네트워크 연결을 확인해주세요');
    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeDisabled();
  });

  it.each([
    [
      '없는 인가 요청',
      {
        status: 400,
        body: {
          error: {
            code: 400,
            reason: 'Unable to get OAuth 2.0 Login Challenge.',
            message: 'The request was malformed or contained invalid parameters'
          }
        }
      }
    ],
    ['만료된 플로우', { status: 410, body: { error: { id: 'self_service_flow_expired' } } }]
  ])('%s의 login_challenge로 열면 입력 칸 없이 다시 로그인 버튼만 둔다', async (_, answer) => {
    auth([['/login/browser', [answer]]]);

    openAt('?login_challenge=ch-old');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByText(/^요청 시간이 지났습니다\.\s+처음부터 다시 시도해주세요$/))
      .toBeVisible();

    const again = screen.getByRole('link', { name: '다시 로그인' });

    await expect.element(again).toHaveAttribute('href', '/#/login');
    await expect.element(again).toHaveAttribute('data-sveltekit-reload');
    await expect.element(screen.getByLabelText('이메일')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '로그인' })).not.toBeInTheDocument();
    await expect.element(screen.getByRole('alert')).not.toBeInTheDocument();
    expect(
      [...screen.container.querySelectorAll('a')].filter((a) =>
        a.getAttribute('href')?.includes('ch-old')
      )
    ).toEqual([]);
  });

  it.each([
    ['연결할 수 없으면', [], '네트워크 연결을 확인해주세요'],
    [
      '요청 제한에 걸리면',
      [{ status: 429, body: {} }],
      '요청이 너무 많습니다. 잠시 후 다시 시도해주세요'
    ],
    [
      '서버 오류가 나면',
      [{ status: 500, body: {} }],
      '오류가 발생했습니다. 잠시 후 다시 시도해주세요'
    ]
  ])(
    'login_challenge로 플로우를 만들 때 %s 알리고 로그인 화면을 그대로 둔다',
    async (_, answers, text) => {
      auth(answers.length ? [['/login/browser', answers]] : []);

      openAt('?login_challenge=ch-1');
      const screen = await render(LoginPage);

      await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
      await expect.element(screen.getByRole('button', { name: '로그인' })).toBeDisabled();
      await expect
        .element(screen.getByRole('link', { name: '회원가입' }))
        .toHaveAttribute('href', '/account/registration?login_challenge=ch-1');
      await expect
        .element(screen.getByRole('link', { name: '다시 로그인' }))
        .not.toBeInTheDocument();
    }
  );

  it('로그인하면 auth가 준 주소로 가고 로그인 화면은 방문 기록에 남기지 않는다', async () => {
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      ['/submit', [signedInRedirect()]]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
  });

  it('이메일 인증 전 계정으로 로그인하면 이메일 인증 화면으로 가고 로그인 화면은 방문 기록에 남긴다', async () => {
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      [
        '/submit',
        [
          {
            status: 403,
            body: {
              error: {
                id: 'session_verified_address_required',
                details: { continue_with: [{ action: 'show_verification_ui', flow: { id: 'v1' } }] }
              }
            }
          }
        ]
      ]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() =>
      expect(visits).toEqual([
        {
          url: new URL('/account/verification?flow=v1&login_challenge=ch-1', location.href).href,
          type: 'push'
        }
      ])
    );
  });

  it('제출한 플로우가 만료되었으면 새 플로우를 만들고 다시 시도하라고 알린다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: flow('l1') },
          { status: 200, body: flow('l2') }
        ]
      ],
      ['/submit', [{ status: 410, body: { error: { id: 'self_service_flow_expired' } } }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('요청 시간이 지났습니다. 처음부터 다시 시도해주세요');
    expect(sent.filter((s) => s.url.includes('/login/browser'))).toHaveLength(2);
    await expect.element(screen.getByLabelText('이메일')).toHaveValue('haneul@example.com');
  });

  it('인가 요청 없는 플로우로 로그인해도 앱에서 계속할 수 있는 링크를 보인다', async () => {
    auth([
      ['/login/flows', [{ status: 200, body: flow('l1') }]],
      ['/submit', [{ status: 200, body: { session: { id: 's1' } } }]]
    ]);

    openAt('?flow=l1');
    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect.element(screen.getByRole('heading', { name: '모두모두 모여라!' })).toBeVisible();
    await expect
      .element(screen.getByRole('link', { name: '모모밋 이용하러 가기 →' }))
      .toHaveAttribute('href', '/#/login');
    await expect
      .element(screen.getByRole('link', { name: '모모밋 이용하러 가기 →' }))
      .toHaveAttribute('data-sveltekit-reload');
    await expect.element(screen.getByLabelText('이메일')).not.toBeInTheDocument();
  });

  it('비밀번호 보기를 누르면 입력한 비밀번호를 글자로 보인다', async () => {
    auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    const screen = await render(LoginPage);
    const password = screen.getByLabelText('비밀번호', { exact: true });

    await expect.element(password).toHaveAttribute('type', 'password');
    await screen.getByRole('button', { name: '비밀번호 보기' }).click();
    await expect.element(password).toHaveAttribute('type', 'text');
    await expect.element(screen.getByRole('button', { name: '비밀번호 숨기기' })).toBeVisible();
  });
});

describe('회원가입 화면', () => {
  it('이미 로그인한 브라우저면 로그아웃 버튼을 보이고, 로그아웃하면 가입 칸을 보인다', async () => {
    const sent = auth([
      [
        '/registration/browser',
        [
          { status: 400, body: { error: { id: 'session_already_available' } } },
          { status: 200, body: flow('r1') }
        ]
      ],
      [
        '/logout/browser',
        [
          {
            status: 200,
            body: { logout_url: `${AUTH_PUBLIC_URL}/identity/self-service/logout?token=t` }
          }
        ]
      ],
      ['/logout?token=t', [{ status: 204, body: {} }]]
    ]);

    const screen = await render(RegistrationPage);

    await expect.element(screen.getByRole('alert')).toHaveTextContent('이미 로그인되어 있습니다');
    await screen.getByRole('button', { name: '로그아웃' }).click();

    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    expect(sent.map((s) => s.url)).toContain(
      `${AUTH_PUBLIC_URL}/identity/self-service/logout?token=t`
    );
  });

  it('이메일과 비밀번호를 traits와 password로 보낸다', async () => {
    const sent = auth([
      ['/registration/browser', [{ status: 200, body: flow('r1') }]],
      ['/submit', [{ status: 400, body: flow('r1') }]]
    ]);

    const screen = await render(RegistrationPage);

    await screen.getByLabelText('이메일').fill(' haneul@example.com ');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByLabelText('비밀번호 확인').fill('momeet-2026');
    await screen.getByRole('button', { name: '회원가입' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toEqual({
      method: 'password',
      traits: { email: 'haneul@example.com' },
      password: 'momeet-2026',
      csrf_token: 'csrf-r1'
    });
  });

  it('이메일 형식이 맞지 않다고 Kratos가 답하면 이메일 칸 아래에 올바른 이메일 주소를 입력하라고 알린다', async () => {
    const rejected = flow('r1', [
      {
        attributes: { name: 'traits.email', value: 'haneul' },
        messages: [{ id: 4000040, text: '"haneul" is not valid "email"', type: 'error' }]
      }
    ]);

    auth([
      ['/registration/browser', [{ status: 200, body: flow('r1') }]],
      ['/submit', [{ status: 400, body: rejected }]]
    ]);

    const screen = await render(RegistrationPage);

    await screen.getByLabelText('이메일').fill('haneul');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByLabelText('비밀번호 확인').fill('momeet-2026');
    await screen.getByRole('button', { name: '회원가입' }).click();

    await expect
      .element(screen.getByLabelText('이메일'))
      .toHaveAccessibleDescription('올바른 이메일 주소를 입력해주세요');
    expect(screen.container.textContent).not.toContain('is not valid');
  });
});

const googleNode = {
  group: 'oidc',
  attributes: { name: 'provider', value: 'google' },
  messages: []
};

// Google 이메일로 이미 가입한 계정이 있을 때 Kratos가 로그인 화면에 flow만 붙여 보내는 플로우
function accountLinkFlow(id: string): Flow {
  const linking = flow(id, [
    { attributes: { name: 'identifier', value: 'haneul@example.com' }, messages: [] },
    googleNode
  ]);

  linking.oauth2_login_challenge = 'ch-google';
  linking.ui.messages = [
    {
      id: 1010016,
      text: 'You tried to sign in with "haneul@example.com", but that email is already used by another account.',
      type: 'info'
    }
  ];

  return linking;
}

// Kratos가 준 이동 주소. 지금 주소의 위치(#)만 바꾸므로 테스트 페이지를 떠나지 않는다. 주소를 바꾼 뒤에 만든다
function googleRedirect() {
  return {
    status: 422,
    body: {
      error: { id: 'browser_location_change_required' },
      redirect_browser_to: `${location.href.split('#')[0]}#accounts.google.com`
    }
  };
}

// 로그인을 마치면 Kratos가 422로 주는 Hydra 주소. 테스트 화면이 바뀌지 않게 해시만 다르다
const hydraContinue = () => `${location.href.split('#')[0]}#hydra-continue`;

function signedInRedirect() {
  return {
    status: 422,
    body: {
      error: { id: 'browser_location_change_required' },
      redirect_browser_to: hydraContinue()
    }
  };
}

describe('Google 로그인', () => {
  beforeEach(() => openAt('?login_challenge=ch-1'));

  it('로그인 플로우에 Google이 없으면 Google 버튼을 두지 않는다', async () => {
    auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
  });

  it('플로우를 받는 동안은 기다리는 표시만 두고, 받은 뒤 Google이 없으면 Google 버튼 없이 로그인 폼을 보인다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const pending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    auth([['/login/browser', [pending]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('status')).toHaveTextContent('잠시만 기다려 주세요');
    expect(screen.container.querySelectorAll('input, button, h1')).toHaveLength(0);
    finish({ status: 200, body: flow('l1') });
    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect.element(screen.getByRole('status')).not.toBeInTheDocument();
    await expect
      .element(screen.getByRole('button', { name: /Google|기다려/ }))
      .not.toBeInTheDocument();
  });

  it('Google이 아닌 소셜 로그인만 있으면 Google 버튼을 두지 않는다', async () => {
    auth([
      [
        '/login/browser',
        [
          {
            status: 200,
            body: flow('l1', [{ ...googleNode, attributes: { name: 'provider', value: 'apple' } }])
          }
        ]
      ]
    ]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
  });

  it('Google 버튼을 누르면 플로우의 csrf_token과 함께 oidc와 google을 보내고 Kratos가 준 주소로 간다', async () => {
    openAt('?login_challenge=ch-1');

    const sent = auth([
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit', [googleRedirect()]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: 'Google 계정으로 계속하기' }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));
    expect(sent[0].url).toContain('login_challenge=ch-1');
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toEqual({
      method: 'oidc',
      provider: 'google',
      csrf_token: 'csrf-l1'
    });
  });

  it('Google 버튼을 누르면 로그인 화면을 방문 기록에 남기고 Google로 간다', async () => {
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit', [googleRedirect()]]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: 'Google 계정으로 계속하기' }).click();

    await vi.waitFor(() =>
      expect(visits).toEqual([{ url: googleRedirect().body.redirect_browser_to, type: 'push' }])
    );
  });

  it('Google 버튼을 연달아 눌러도 한 번만 보내고, Google로 가는 동안 버튼을 다시 누를 수 없다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const pending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    const sent = auth([
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit', [pending]]
    ]);

    const screen = await render(LoginPage);
    const google = screen.getByRole('button', { name: 'Google 계정으로 계속하기' });

    await expect.element(google).toBeEnabled();

    const button = google.element();

    await google.click();
    button.dispatchEvent(new MouseEvent('click', { bubbles: true }));
    finish(googleRedirect());

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));
    await expect
      .element(screen.getByRole('button', { name: 'Google로 넘어가는 중' }))
      .toBeDisabled();
    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeDisabled();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(1);
  });

  it('Google을 시작하지 못하면 알리고 다시 누를 수 있게 한다', async () => {
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit', [{ status: 404, body: { error: { code: 404 } } }]]
    ]);

    const screen = await render(LoginPage);
    const google = screen.getByRole('button', { name: 'Google 계정으로 계속하기' });

    await google.click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
    await expect.element(google).toBeEnabled();
  });

  it('Google 이메일로 가입한 계정이 있으면 이메일 칸 대신 연결 안내를 보이고 그 이메일로 로그인한다', async () => {
    const sent = auth([
      ['/login/flows', [{ status: 200, body: accountLinkFlow('l7') }]],
      ['/submit', [{ status: 400, body: accountLinkFlow('l7') }]]
    ]);

    openAt('?flow=l7');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByText(/haneul@example\.com\(으\)로 이미 가입된 계정이 있습니다/))
      .toBeVisible();
    await expect.element(screen.getByLabelText('이메일')).not.toBeInTheDocument();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
    await expect.element(screen.getByText(/You tried to sign in/)).not.toBeInTheDocument();

    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인하고 Google 연결' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toEqual({
      method: 'password',
      identifier: 'haneul@example.com',
      password: 'momeet-2026',
      csrf_token: 'csrf-l7'
    });
  });

  it('주소에 login_challenge 없이 돌아온 플로우면 플로우의 login_challenge를 링크에 넘긴다', async () => {
    auth([['/login/flows', [{ status: 200, body: accountLinkFlow('l7') }]]]);

    openAt('?flow=l7');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('link', { name: '회원가입' }))
      .toHaveAttribute('href', '/account/registration?login_challenge=ch-google');
  });

  it('이미 다른 방법으로 가입한 이메일이면 앱과 같은 문구로 알린다', async () => {
    const taken = flow('l1', [googleNode]);

    taken.ui.messages = [
      { id: 4000027, text: 'An account with the same identifier exists already.', type: 'error' }
    ];
    auth([['/login/flows', [{ status: 200, body: taken }]]]);

    openAt('?flow=l1');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이미 가입된 이메일입니다. 처음 가입한 방법으로 로그인해주세요');
  });

  it('회원가입 화면의 가입 플로우에는 login_challenge를 넘기지 않는다', async () => {
    openAt('?login_challenge=ch-1');

    const sent = auth([
      ['/registration/browser', [{ status: 200, body: flow('r1', [googleNode]) }]]
    ]);

    const screen = await render(RegistrationPage);

    await expect.element(screen.getByRole('button', { name: '회원가입' })).toBeEnabled();
    expect(sent[0].url).toBe(`${AUTH_PUBLIC_URL}/identity/self-service/registration/browser`);
  });

  it('회원가입 화면에서 Google 버튼을 누르면 login_challenge로 만든 로그인 플로우에 oidc와 google을 보낸다', async () => {
    openAt('?login_challenge=ch-1');

    const sent = auth([
      ['/registration/browser', [{ status: 200, body: flow('r1', [googleNode]) }]],
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit', [googleRedirect()]]
    ]);

    const screen = await render(RegistrationPage);

    await screen.getByRole('button', { name: 'Google 계정으로 계속하기' }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));
    expect(sent.map((s) => `${s.method} ${s.url}`)).toEqual([
      `GET ${AUTH_PUBLIC_URL}/identity/self-service/registration/browser`,
      `GET ${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&login_challenge=ch-1`,
      `POST ${AUTH_PUBLIC_URL}/identity/self-service/submit?flow=l1`
    ]);
    expect(JSON.parse(sent[2].body)).toEqual({
      method: 'oidc',
      provider: 'google',
      csrf_token: 'csrf-l1'
    });
  });

  it('회원가입 화면에서 Google을 시작하지 못해도 가입 플로우로 계속한다', async () => {
    const refused = flow('l1', [googleNode]);

    refused.ui.messages = [{ id: 4000027, text: 'exists', type: 'error' }];

    const sent = auth([
      ['/registration/browser', [{ status: 200, body: flow('r1', [googleNode]) }]],
      ['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]],
      ['/submit?flow=l1', [{ status: 400, body: refused }]],
      ['/submit?flow=r1', [{ status: 400, body: flow('r1') }]]
    ]);

    const screen = await render(RegistrationPage);

    await screen.getByRole('button', { name: 'Google 계정으로 계속하기' }).click();
    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이미 가입된 이메일입니다. 처음 가입한 방법으로 로그인해주세요');

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByLabelText('비밀번호 확인').fill('momeet-2026');
    await screen.getByRole('button', { name: '회원가입' }).click();

    await vi.waitFor(() => expect(sent.filter((s) => s.method === 'POST')).toHaveLength(2));
    expect(sent.filter((s) => s.method === 'POST')[1].url).toContain('/submit?flow=r1');
  });

  it('가입 플로우에 Google이 없으면 회원가입 화면에도 Google 버튼을 두지 않는다', async () => {
    auth([['/registration/browser', [{ status: 200, body: flow('r1') }]]]);

    const screen = await render(RegistrationPage);

    await expect.element(screen.getByRole('button', { name: '회원가입' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
  });
});

const meeting = '6f1c2a9e-3b4d-4e5f-8a7b-9c0d1e2f3a4b';

// login_challenge로 만든 로그인 플로우. 인가 요청 주소에 앱이 붙인 값이 그대로 있다
function challengedFlow(id: string, query = `guest_meeting=${meeting}`): Flow {
  const challenged = flow(id);

  challenged.oauth2_login_request = {
    request_url: `${AUTH_PUBLIC_URL}/oauth2/auth?client_id=app&response_type=code&${query}`
  };

  return challenged;
}

// 게스트를 받는 모임에서 시작한 로그인 플로우
function meetingFlow(id: string, nodes: Flow['ui']['nodes'] = []): Flow {
  const meetingLogin = challengedFlow(id);

  meetingLogin.ui.nodes.push(...nodes);

  return meetingLogin;
}

type Widget = {
  callback?: (token: string) => void;
  'error-callback'?: (code: string) => void;
  'before-interactive-callback'?: () => void;
};

// Cloudflare의 window.turnstile 대신 쓰는 위젯. 그리거나 다시 확인할 때마다 새 토큰(token-1, token-2, …)을 준다.
// failing이면 다시 해도 안 되는 오류를 내고, interactive면 토큰 대신 사람이 상자를 눌러야 한다고 알린다
function fakeTurnstile(options: { failing?: boolean; interactive?: boolean } = {}) {
  let issued = 0;
  const widgets: Widget[] = [];

  const issue = (widget: Widget) =>
    queueMicrotask(() => {
      if (options.failing) widget['error-callback']?.('110100');
      else if (options.interactive) widget['before-interactive-callback']?.();
      else widget.callback?.(`token-${++issued}`);
    });

  Object.assign(window, {
    turnstile: {
      render: (_: HTMLElement, widget: Widget) => {
        widgets.push(widget);
        issue(widget);

        return 'w1';
      },
      reset: () => {
        const widget = widgets.at(-1);

        if (widget) issue(widget);
      },
      remove: () => {}
    }
  });
}

const guestLookup = `${API_BASE_URL}/v1/guests/lookup`;

const guestCreate = `${API_BASE_URL}/v1/guests`;

// 주소는 beforeEach가 ?login_challenge=ch-1로 둔다
async function openGuestForm(answers: Array<[string, Answer[]]>) {
  const sent = auth([
    ['/login/browser', [{ status: 200, body: challengedFlow('l1') }]],
    ...answers
  ]);

  const screen = await render(LoginPage);

  await screen.getByRole('button', { name: '게스트로 참여' }).click();

  return { sent, screen };
}

describe('게스트 참여', () => {
  beforeEach(() => {
    openAt('?login_challenge=ch-1');
    fakeTurnstile();
  });

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  it('게스트를 받는 모임에서 시작한 로그인이면 입력 칸 없이 게스트, Google, 이메일 중 참여 방법만 보인다', async () => {
    auth([['/login/browser', [{ status: 200, body: meetingFlow('l1', [googleNode]) }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('heading', { name: '모임 참여' })).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '게스트로 참여' })).toBeEnabled();
    await expect
      .element(screen.getByText('가입 없이 닉네임과 비밀번호만 있으면 돼요', { exact: true }))
      .toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .toBeVisible();
    await expect.element(screen.getByRole('button', { name: '이메일로 로그인' })).toBeVisible();
    expect(screen.container.querySelectorAll('input')).toHaveLength(0);
    await expect.element(screen.getByRole('button', { name: '로그인' })).not.toBeInTheDocument();
  });

  it('모임 로그인은 플로우를 받는 동안 이메일 폼을 그리지 않고, 받으면 참여 방법부터 보인다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const pending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    auth([['/login/browser', [pending]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('status')).toBeInTheDocument();
    expect(screen.container.querySelectorAll('input, form, h1')).toHaveLength(0);
    finish({ status: 200, body: meetingFlow('l1', [googleNode]) });
    await expect.element(screen.getByRole('heading', { name: '모임 참여' })).toBeVisible();
    expect(screen.container.querySelectorAll('input')).toHaveLength(0);
  });

  it('참여 방법에서 이메일로 로그인을 누르면 이메일 폼을 열고, 돌아가기를 누르면 입력한 값을 둔 채 참여 방법으로 돌아간다', async () => {
    auth([['/login/browser', [{ status: 200, body: meetingFlow('l1', [googleNode]) }]]]);

    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: '이메일로 로그인' }).click();
    await expect.element(screen.getByLabelText('이메일')).toHaveFocus();
    await expect
      .element(screen.getByRole('link', { name: '비밀번호를 잊으셨나요?' }))
      .toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
    await expect
      .element(screen.getByRole('button', { name: '게스트로 참여' }))
      .not.toBeInTheDocument();
    await expect.element(screen.getByRole('link', { name: '회원가입' })).not.toBeInTheDocument();
    await screen.getByLabelText('이메일').fill('haneul@example.com');

    await screen.getByRole('button', { name: '돌아가기' }).click();
    await expect.element(screen.getByRole('heading', { name: '모임 참여' })).toBeVisible();
    await expect.element(screen.getByLabelText('이메일')).not.toBeInTheDocument();

    await screen.getByRole('button', { name: '이메일로 로그인' }).click();
    await expect.element(screen.getByLabelText('이메일')).toHaveValue('haneul@example.com');
  });

  it('Google이 없는 모임 로그인이면 참여 방법에 Google 버튼 없이 이메일로 로그인을 둔다', async () => {
    auth([['/login/browser', [{ status: 200, body: meetingFlow('l1') }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '이메일로 로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .not.toBeInTheDocument();
  });

  it('모임 없이 시작한 로그인이면 이메일 폼과 Google 버튼을 바로 보이고 참여 방법 버튼은 두지 않는다', async () => {
    auth([['/login/browser', [{ status: 200, body: flow('l1', [googleNode]) }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('heading', { name: '로그인' })).toBeVisible();
    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: '이메일로 로그인' }))
      .not.toBeInTheDocument();
    await expect
      .element(screen.getByRole('button', { name: '게스트로 참여' }))
      .not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '돌아가기' })).not.toBeInTheDocument();
  });

  it('모임 로그인에서 Google 계정 연결을 요청받으면 참여 방법 대신 비밀번호 폼을 바로 보인다', async () => {
    const linking = accountLinkFlow('l7');

    linking.oauth2_login_request = meetingFlow('l7').oauth2_login_request;
    auth([['/login/flows', [{ status: 200, body: linking }]]]);

    openAt('?flow=l7');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('button', { name: '로그인하고 Google 연결' }))
      .toBeEnabled();
    await expect.element(screen.getByLabelText('비밀번호', { exact: true })).toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: '이메일로 로그인' }))
      .not.toBeInTheDocument();
  });

  it('모임 로그인의 이메일 폼에서 비밀번호가 틀리면 이메일 폼에 남아 알린다', async () => {
    const wrong = meetingFlow('l1');

    wrong.active = 'password';
    wrong.ui.messages = [{ id: 4000006, text: 'invalid', type: 'error' }];
    auth([
      ['/login/browser', [{ status: 200, body: meetingFlow('l1') }]],
      ['/submit', [{ status: 400, body: wrong }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: '이메일로 로그인' }).click();
    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('wrong-password');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이메일 또는 비밀번호가 올바르지 않습니다');
    await expect.element(screen.getByLabelText('이메일')).toHaveValue('haneul@example.com');
  });

  it('비밀번호 로그인의 오류가 담긴 모임 로그인 플로우를 열면 이메일 폼부터 보이고 오류를 알린다', async () => {
    const wrong = meetingFlow('l9', [
      {
        attributes: { name: 'password' },
        messages: [{ id: 4000002, text: 'Property password is missing.', type: 'error' }]
      }
    ]);

    wrong.active = 'password';
    wrong.ui.messages = [{ id: 4000006, text: 'invalid', type: 'error' }];
    auth([['/login/flows', [{ status: 200, body: wrong }]]]);

    openAt('?flow=l9');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByText('이메일 또는 비밀번호가 올바르지 않습니다'))
      .toBeVisible();
    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    await expect
      .element(screen.getByLabelText('비밀번호', { exact: true }))
      .toHaveAccessibleDescription('필수 항목을 입력해주세요');
  });

  it('Google 로그인의 오류가 담긴 모임 로그인 플로우를 열면 참여 방법에서 오류를 알린다', async () => {
    const taken = meetingFlow('l9', [googleNode]);

    taken.active = 'oidc';
    taken.ui.messages = [
      { id: 4000027, text: 'An account with the same identifier exists already.', type: 'error' }
    ];
    auth([['/login/flows', [{ status: 200, body: taken }]]]);

    openAt('?flow=l9');
    const screen = await render(LoginPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이미 가입된 이메일입니다. 처음 가입한 방법으로 로그인해주세요');
    await expect.element(screen.getByRole('button', { name: '이메일로 로그인' })).toBeVisible();
  });

  it.each([
    ['인가 요청에 모임이 없으면', 'client_id=app'],
    ['모임 id가 UUID가 아니면', 'guest_meeting=..%2Fadmin'],
    ['모임 id가 둘이면', `guest_meeting=${meeting}&guest_meeting=${meeting}`]
  ])('%s 게스트 참여를 두지 않는다', async (_, query) => {
    openAt('?login_challenge=ch-1');
    auth([['/login/browser', [{ status: 200, body: challengedFlow('l1', query) }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: '게스트로 참여' }))
      .not.toBeInTheDocument();
  });

  it('주소에 guest_meeting을 붙여 열어도 인가 요청에 없으면 게스트 참여를 두지 않는다', async () => {
    openAt(`?login_challenge=ch-1&guest_meeting=${meeting}`);
    auth([['/login/browser', [{ status: 200, body: challengedFlow('l1', 'client_id=app') }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect
      .element(screen.getByRole('button', { name: '게스트로 참여' }))
      .not.toBeInTheDocument();
  });

  it('게스트 폼은 게스트가 로그인보다 보안이 약하다고 알린다', async () => {
    const { screen } = await openGuestForm([]);

    await expect
      .element(screen.getByText('게스트는 로그인보다 보안이 약해요', { exact: true }))
      .toBeVisible();
  });

  it('게스트 폼의 닉네임 칸은 이 모임에서 보일 닉네임이라는 안내를 칸 안에 두고 칸 아래에는 두지 않는다', async () => {
    const { screen } = await openGuestForm([]);

    const name = screen.getByLabelText('닉네임');

    await expect.element(name).toHaveAttribute('placeholder', '이 모임에서 보일 닉네임');
    await expect.element(name).not.toHaveAccessibleDescription();
  });

  // 비밀번호 칸 아래부터 들어가기 버튼 위까지의 높이
  function spaceAboveSubmit(screen: Awaited<ReturnType<typeof render>>) {
    const password = screen.getByLabelText('비밀번호', { exact: true }).element();
    const submit = screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).element();

    return submit.getBoundingClientRect().top - password.getBoundingClientRect().bottom;
  }

  it('사람 확인이 눌러야 할 일 없이 끝나면 확인 상자의 자리를 비워 두지 않는다', async () => {
    const { screen } = await openGuestForm([]);

    await expect.element(screen.getByLabelText('닉네임')).toBeVisible();
    expect(spaceAboveSubmit(screen)).toBeLessThan(65);
    await expect.element(screen.getByText('확인 상자를 눌러 주세요')).not.toBeInTheDocument();
  });

  it('사람 확인에서 상자를 눌러야 하면 상자 자리와 눌러 달라는 안내를 보인다', async () => {
    fakeTurnstile({ interactive: true });

    const { screen } = await openGuestForm([]);

    await expect.element(screen.getByText('확인 상자를 눌러 주세요')).toBeVisible();
    expect(spaceAboveSubmit(screen)).toBeGreaterThanOrEqual(65);
  });

  it('처음 쓰는 닉네임이면 찾기, 만들기, 로그인 제출을 차례로 보내고 단계마다 새 토큰을 한 번씩 싣는다', async () => {
    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: null } }]],
      [guestCreate, [{ status: 201, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [googleRedirect()]]
    ]);

    await screen.getByLabelText('닉네임').fill(' 민수 ');
    await screen.getByLabelText('비밀번호', { exact: true }).click();
    await expect
      .element(screen.getByText(/게스트는 비밀번호를 바꾸거나 찾을 수 없습니다/))
      .toBeVisible();
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: '참여하기' }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));

    const posts = sent.filter((s) => s.method === 'POST');

    expect(posts.map((s) => s.url)).toEqual([
      guestLookup,
      guestCreate,
      `${AUTH_PUBLIC_URL}/identity/self-service/submit?flow=l1`
    ]);
    expect(posts.map((s) => s.headers.get('X-Turnstile-Token'))).toEqual([
      'token-1',
      'token-2',
      'token-3'
    ]);
    expect(JSON.parse(posts[1].body)).toEqual({
      resource_type: 'meeting',
      resource_id: meeting,
      name: '민수',
      password: '1234'
    });
    expect(JSON.parse(posts[2].body)).toEqual({
      method: 'password',
      identifier: 'g1@guest.invalid',
      password: '1234',
      csrf_token: 'csrf-l1'
    });
    expect(sent[0].url).toContain('login_challenge=ch-1');
  });

  it('이미 참여한 닉네임이면 만들지 않고 그 게스트로 로그인 제출만 보낸다', async () => {
    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [googleRedirect()]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).click();
    await expect
      .element(screen.getByText('이미 참여한 닉네임입니다. 본인이면 비밀번호를 입력하세요'))
      .toBeVisible();
    await screen.getByLabelText('비밀번호', { exact: true }).fill('12');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));
    expect(sent.filter((s) => s.method === 'POST').map((s) => s.url)).toEqual([
      guestLookup,
      `${AUTH_PUBLIC_URL}/identity/self-service/submit?flow=l1`
    ]);
  });

  it('게스트로 로그인하면 auth가 준 주소로 가고 로그인 화면은 방문 기록에 남기지 않는다', async () => {
    const visits = watchNavigation();

    const { screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [signedInRedirect()]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
  });

  it('게스트 로그인 제출이 만료되었는데 인가 요청도 만료되었으면 게스트 폼 대신 다시 로그인 버튼을 둔다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: challengedFlow('l1') },
          { status: 410, body: { error: { id: 'self_service_flow_expired' } } }
        ]
      ],
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [{ status: 410, body: { error: { id: 'self_service_flow_expired' } } }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: '게스트로 참여' }).click();
    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await expect
      .element(screen.getByRole('link', { name: '다시 로그인' }))
      .toHaveAttribute('href', '/#/login');
    await expect.element(screen.getByLabelText('닉네임')).not.toBeInTheDocument();
    expect(sent.filter((s) => s.url.includes('/login/browser'))).toHaveLength(2);
  });

  it('들어가기를 연달아 눌러도 찾기, 만들기, 로그인 제출을 한 번씩만 보낸다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const pending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: null } }]],
      [guestCreate, [{ status: 201, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [pending]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');

    const submit = screen.getByRole('button', { name: /^(들어가기|참여하기)$/ });

    await submit.click();
    submit.element().dispatchEvent(new MouseEvent('click', { bubbles: true }));
    screen.container.querySelector('form')?.requestSubmit();

    await vi.waitFor(() => expect(sent.filter((s) => s.method === 'POST')).toHaveLength(3));
    finish({ status: 400, body: challengedFlow('l1') });
    // 만든 뒤에는 이미 참여한 닉네임이므로 다시 누르면 로그인만 한다
    await expect.element(screen.getByRole('button', { name: '들어가기' })).toBeEnabled();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(3);
  });

  it('회원 로그인 제출에는 Turnstile 토큰을 싣지 않는다', async () => {
    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: null } }]],
      ['/submit', [{ status: 400, body: challengedFlow('l1') }]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).click();
    await vi.waitFor(() => expect(sent.some((s) => s.url === guestLookup)).toBe(true));
    await screen.getByRole('button', { name: '로그인' }).click();
    await screen.getByRole('button', { name: '이메일로 로그인' }).click();

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.url.includes('/submit'))).toBe(true));

    const member = sent.find((s) => s.url.includes('/submit'));

    expect(member?.headers.has('X-Turnstile-Token')).toBe(false);
    expect(JSON.parse(member?.body ?? '')).toEqual({
      method: 'password',
      identifier: 'haneul@example.com',
      password: 'momeet-2026',
      csrf_token: 'csrf-l1'
    });
  });

  it('비밀번호가 틀리면 비밀번호 칸에 알리고, 다시 보낼 때는 응답의 새 csrf_token과 새 토큰을 쓴다', async () => {
    const wrong = challengedFlow('l1');

    wrong.ui.nodes[0].attributes.value = 'csrf-next';
    wrong.ui.messages = [{ id: 4000006, text: 'invalid', type: 'error' }];

    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      [
        '/submit',
        [
          { status: 400, body: wrong },
          { status: 400, body: wrong }
        ]
      ]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('4321');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    const password = screen.getByLabelText('비밀번호', { exact: true });

    await expect.element(password).toHaveAccessibleDescription('비밀번호가 맞지 않습니다');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await vi.waitFor(() => expect(sent.filter((s) => s.url.includes('/submit'))).toHaveLength(2));

    const [first, second] = sent.filter((s) => s.url.includes('/submit'));

    expect(JSON.parse(second.body).csrf_token).toBe('csrf-next');
    expect(second.headers.get('X-Turnstile-Token')).not.toBe(
      first.headers.get('X-Turnstile-Token')
    );
  });

  it('새 닉네임의 비밀번호가 4글자보다 짧으면 만들지 않고 비밀번호 칸에 알린다', async () => {
    const { sent, screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: null } }]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('12');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await expect
      .element(screen.getByLabelText('비밀번호', { exact: true }))
      .toHaveAccessibleDescription(/비밀번호는 4글자 이상이어야 해요/);
    expect(sent.filter((s) => s.method === 'POST').map((s) => s.url)).toEqual([guestLookup]);
  });

  it('닉네임을 비우고 들어가기를 누르면 아무것도 보내지 않고 닉네임 칸에 알린다', async () => {
    const { sent, screen } = await openGuestForm([]);

    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await expect
      .element(screen.getByLabelText('닉네임'))
      .toHaveAccessibleDescription(/닉네임을 입력해 주세요/);
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });

  it.each([
    [
      { error_type: 'GuestLimitReachedError' },
      409,
      '이 모임은 게스트가 100명이라 더 들어올 수 없습니다'
    ],
    [{ error_type: 'GuestEntryRefusedError' }, 403, '지금은 이 모임에 게스트로 들어갈 수 없습니다'],
    [
      { error_type: 'GuestVerificationFailedError' },
      403,
      '사람인지 확인하지 못했습니다. 다시 시도해 주세요'
    ],
    [
      { error_type: 'GuestServiceUnavailableError' },
      503,
      '지금은 확인할 수 없습니다. 잠시 뒤 다시 시도해 주세요'
    ],
    [{ detail: [{ loc: ['body', 'name'] }] }, 422, '닉네임에 쓸 수 없는 글자가 있습니다']
  ])(
    '만들기가 %o로 거절되면 앱과 같은 문구로 알리고 로그인 제출을 보내지 않는다',
    async (body, status, text) => {
      const { sent, screen } = await openGuestForm([
        [guestLookup, [{ status: 200, body: { handle: null } }]],
        [guestCreate, [{ status, body: body }]]
      ]);

      await screen.getByLabelText('닉네임').fill('민수');
      await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
      await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

      await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
      expect(sent.some((s) => s.url.includes('/submit'))).toBe(false);
    }
  );

  it('만드는 사이 같은 닉네임이 생겼으면 다시 찾아 이미 참여한 닉네임으로 보인다', async () => {
    const { sent, screen } = await openGuestForm([
      [
        guestLookup,
        [
          { status: 200, body: { handle: null } },
          { status: 200, body: { handle: 'g1@guest.invalid' } }
        ]
      ],
      [guestCreate, [{ status: 409, body: { error_type: 'GuestNameTakenError' } }]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: '참여하기' }).click();

    await expect
      .element(screen.getByText('이미 참여한 닉네임입니다. 본인이면 비밀번호를 입력하세요'))
      .toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }))
      .toBeEnabled();
    expect(sent.filter((s) => s.url === guestLookup)).toHaveLength(2);
    expect(sent.some((s) => s.url.includes('/submit'))).toBe(false);
  });

  it.each([
    [403, 'verification_failed', '사람인지 확인하지 못했습니다. 다시 시도해 주세요'],
    [503, 'verification_unavailable', '지금은 확인할 수 없습니다. 잠시 뒤 다시 시도해 주세요']
  ])('로그인 제출이 %i %s로 거절되면 알린다', async (status, id, text) => {
    const { screen } = await openGuestForm([
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [{ status, body: { error: { id } } }]]
    ]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
  });

  it('확인 상자를 불러오지 못하면 아무것도 보내지 않고 다시 불러오는 버튼을 보인다', async () => {
    fakeTurnstile({ failing: true });

    const { sent, screen } = await openGuestForm([]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await expect
      .element(screen.getByText('지금은 확인할 수 없습니다. 잠시 뒤 다시 시도해 주세요'))
      .toBeVisible();
    await expect.element(screen.getByText(/확인 상자를 불러오지 못했습니다/)).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '다시 불러오기' })).toBeVisible();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });

  it('게스트 폼에서 로그인을 누르면 참여 방법으로 돌아가고, 다시 열면 입력한 닉네임이 남아 있다', async () => {
    const { screen } = await openGuestForm([]);

    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).click();
    await screen.getByRole('button', { name: '로그인' }).click();
    await expect.element(screen.getByRole('button', { name: '이메일로 로그인' })).toBeVisible();
    await screen.getByRole('button', { name: '게스트로 참여' }).click();
    await expect.element(screen.getByLabelText('닉네임')).toHaveValue('민수');
  });
});

// Kratos가 2차 인증을 받으려고 만든 로그인 플로우(requested_aal이 aal2). methods는 플로우에 있는 2차 인증 칸이다
function secondFactorFlow(
  id: string,
  methods: Array<'totp' | 'lookup_secret'>,
  extra: Partial<Flow> = {}
): Flow {
  const nodes: Flow['ui']['nodes'] = methods.flatMap((method) => [
    {
      group: method,
      attributes: { name: method === 'totp' ? 'totp_code' : 'lookup_secret', value: '' },
      messages: []
    },
    { group: method, attributes: { name: 'method', value: method }, messages: [] }
  ]);

  return { ...flow(id, nodes), requested_aal: 'aal2', ...extra };
}

// 틀린 코드를 내면 Kratos가 400으로 돌려주는 같은 플로우. csrf_token은 새 값이다
function wrongCode(id: string, methods: Array<'totp' | 'lookup_secret'>, messageId: number) {
  const again = secondFactorFlow(id, methods);

  again.ui.nodes[0].attributes.value = `csrf-${id}-2`;
  again.ui.messages = [{ id: messageId, text: '', type: 'error' }];

  return { status: 400, body: again };
}

describe('2차 인증 단계', () => {
  beforeEach(() => {
    // 비밀번호를 마치면 Kratos가 2차 인증 플로우를 만들어 flow만 붙여 보낸다
    openAt('?flow=l2');
    fakeTurnstile();
  });

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  it('인증 앱을 등록한 계정이면 인증 앱 코드 칸만 보이고 복구 코드로 바꾸는 링크를 둔다', async () => {
    auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp', 'lookup_secret']) }]]
    ]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('heading', { name: '2차 인증' })).toBeVisible();
    await expect
      .element(screen.getByLabelText('인증 앱 코드'))
      .toHaveAttribute('autocomplete', 'one-time-code');
    await expect.element(screen.getByRole('button', { name: '복구 코드로 로그인' })).toBeVisible();
    await expect
      .element(screen.getByLabelText('비밀번호', { exact: true }))
      .not.toBeInTheDocument();
    expect(screen.container.querySelectorAll('input:not([hidden])')).toHaveLength(1);
  });

  it('코드를 내면 사람 확인의 토큰을 싣고 인가 요청을 이어 가며 로그인 화면은 방문 기록에 남기지 않는다', async () => {
    const sent = auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp']) }]],
      ['/submit', [signedInRedirect()]]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123 456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));

    const post = sent.find((s) => s.method === 'POST');

    expect(JSON.parse(post?.body ?? '')).toEqual({
      method: 'totp',
      totp_code: '123456',
      csrf_token: 'csrf-l2'
    });
    expect(post?.headers.get('X-Turnstile-Token')).toBe('token-1');
  });

  it('코드가 틀리면 알리고, 다시 낼 때는 응답의 새 csrf_token과 새 토큰을 쓴다', async () => {
    const sent = auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp']) }]],
      ['/submit', [wrongCode('l2', ['totp'], 4000008), signedInRedirect()]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('000000');
    await screen.getByRole('button', { name: '로그인' }).click();
    await expect.element(screen.getByRole('alert')).toHaveTextContent('코드가 올바르지 않습니다');

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(sent.filter((s) => s.method === 'POST')).toHaveLength(2));

    const posts = sent.filter((s) => s.method === 'POST');

    expect(JSON.parse(posts[1].body).csrf_token).toBe('csrf-l2-2');
    expect(posts.map((s) => s.headers.get('X-Turnstile-Token'))).toEqual(['token-1', 'token-2']);
  });

  it('복구 코드로 로그인을 누르면 복구 코드 칸으로 바꾸고, 낸 코드가 이미 쓴 것이면 알린다', async () => {
    const sent = auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp', 'lookup_secret']) }]],
      ['/submit', [wrongCode('l2', ['totp', 'lookup_secret'], 4000012)]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('12');
    await screen.getByRole('button', { name: '복구 코드로 로그인' }).click();
    await expect.element(screen.getByLabelText('복구 코드')).toHaveFocus();
    await expect.element(screen.getByLabelText('복구 코드')).toHaveValue('');
    await screen.getByLabelText('복구 코드').fill('dofv46as');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('이미 사용한 복구 코드입니다');

    const post = sent.find((s) => s.method === 'POST');

    expect(JSON.parse(post?.body ?? '')).toEqual({
      method: 'lookup_secret',
      lookup_secret: 'dofv46as',
      csrf_token: 'csrf-l2'
    });
    expect(post?.headers.get('X-Turnstile-Token')).toBe('token-1');

    await screen.getByRole('button', { name: '인증 앱 코드로 로그인' }).click();
    await expect.element(screen.getByLabelText('인증 앱 코드')).toBeVisible();
  });

  it('복구 코드만 남은 계정이면 복구 코드 칸을 바로 보이고 바꾸는 링크를 두지 않는다', async () => {
    auth([['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['lookup_secret']) }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByLabelText('복구 코드')).toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: '인증 앱 코드로 로그인' }))
      .not.toBeInTheDocument();
  });

  it('2차 인증을 등록하지 않은 계정이면 폼 없이 2차 인증 화면으로 가고 인가 요청은 싣지 않는다', async () => {
    auth([
      [
        '/login/flows',
        [{ status: 200, body: secondFactorFlow('l2', [], { oauth2_login_challenge: 'ch-9' }) }]
      ]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await vi.waitFor(() =>
      expect(visits).toEqual([
        {
          url: new URL('/account/two-factor', location.href).href,
          type: 'replace'
        }
      ])
    );
    expect(screen.container.querySelectorAll('input, form')).toHaveLength(0);
  });

  it('코드 단계의 플로우가 만료되었으면 새 로그인 플로우로 처음부터 하게 하고 알린다', async () => {
    const sent = auth([
      [
        '/login/flows',
        [
          {
            status: 200,
            body: secondFactorFlow('l2', ['totp'], { oauth2_login_challenge: 'ch-1' })
          }
        ]
      ],
      ['/login/browser', [{ status: 200, body: flow('l3') }]],
      ['/submit', [{ status: 410, body: { error: { id: 'self_service_flow_expired' } } }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('요청 시간이 지났습니다. 처음부터 다시 시도해주세요');
    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    expect(sent.at(-1)?.url).toBe(
      `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&login_challenge=ch-1`
    );
  });

  it.each([
    [403, 'verification_failed', '사람인지 확인하지 못했습니다. 다시 시도해주세요'],
    [503, 'verification_unavailable', '지금은 확인할 수 없습니다. 잠시 후 다시 시도해주세요']
  ])('코드 제출이 사람 확인에서 %i %s로 거절되면 그 까닭을 알린다', async (status, id, text) => {
    auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp']) }]],
      ['/submit', [{ status, body: { error: { id } } }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
  });

  it('확인 상자를 불러오지 못하면 코드를 보내지 않고 알린다', async () => {
    fakeTurnstile({ failing: true });

    const sent = auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', ['totp']) }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await expect
      .element(screen.getByText('지금은 확인할 수 없습니다. 잠시 후 다시 시도해주세요'))
      .toBeVisible();
    await expect.element(screen.getByRole('button', { name: '다시 불러오기' })).toBeVisible();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });

  it('돌아갈 곳이 있는 플로우에서 코드를 내면 Kratos가 준 그 주소로 간다', async () => {
    const back = new URL('/account/two-factor?flow=s1', location.href).href;

    auth([
      [
        '/login/flows',
        [{ status: 200, body: secondFactorFlow('l2', ['totp'], { return_to: back }) }]
      ],
      [
        '/submit',
        [
          {
            status: 200,
            body: {
              session: { id: 's' },
              continue_with: [{ action: 'redirect_browser_to', redirect_browser_to: back }]
            }
          }
        ]
      ]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: back, type: 'replace' }]));
  });
});

describe('인가 요청 클라이언트의 owner에 따른 로그인', () => {
  beforeEach(() => openAt('?login_challenge=ch-1'));

  function clientFlow(owner: string): Flow {
    return { ...flow('l1'), oauth2_login_request: { client: { owner } } };
  }

  async function signInWithPassword(owner: string) {
    auth([
      ['/login/browser', [{ status: 200, body: clientFlow(owner) }]],
      ['/submit', [signedInRedirect()]]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    return visits;
  }

  it('문서 주소를 client_id로 쓰는 클라이언트도 비밀번호를 마치면 다른 로그인 플로우를 만들지 않고 Kratos가 준 주소로 간다', async () => {
    const visits = await signInWithPassword('client-id-metadata-document');

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
  });

  it('다른 클라이언트면 비밀번호를 마치고 Kratos가 준 주소로 간다', async () => {
    const visits = await signInWithPassword('first-party');

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
  });
});

describe('승인 화면에서 온 2차 인증 로그인', () => {
  beforeEach(() => {
    fakeTurnstile();
    openAt('?flow=l2');
  });

  it('코드를 받으면 Kratos가 준 승인 화면 주소로 돌아간다', async () => {
    const back = approvalAfterSecondFactor();

    auth([
      [
        '/login/flows',
        [{ status: 200, body: secondFactorFlow('l2', ['totp'], { return_to: back }) }]
      ],
      [
        '/submit',
        [
          {
            status: 200,
            body: {
              session: { id: 's' },
              continue_with: [{ action: 'redirect_browser_to', redirect_browser_to: back }]
            }
          }
        ]
      ]
    ]);

    const visits = watchNavigation();
    const screen = await render(LoginPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: back, type: 'replace' }]));
  });

  it('2차 인증을 등록하지 않은 계정이면 승인 화면 주소를 돌아갈 곳으로 붙여 2차 인증 화면으로 간다', async () => {
    const back = approvalAfterSecondFactor();

    auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', [], { return_to: back }) }]]
    ]);

    const visits = watchNavigation();

    await render(LoginPage);

    await vi.waitFor(() => expect(visits).toHaveLength(1));

    const url = new URL(visits[0].url);

    expect(visits[0].type).toBe('replace');
    expect(url.origin).toBe(location.origin);
    expect(url.pathname).toBe('/account/two-factor');
    expect([...url.searchParams]).toEqual([['return_to', back]]);
  });

  it.each([
    ['다른 출처의 승인 화면', 'https://elsewhere.example/account/consent?consent_challenge=cc-1'],
    ['이 사이트의 다른 화면', '/account/settings']
  ])('돌아갈 곳이 %s이면 붙이지 않고 2차 인증 화면으로 간다', async (_, returnTo) => {
    const back = new URL(returnTo, location.href).href;

    auth([
      ['/login/flows', [{ status: 200, body: secondFactorFlow('l2', [], { return_to: back }) }]]
    ]);

    const visits = watchNavigation();

    await render(LoginPage);

    await vi.waitFor(() =>
      expect(visits).toEqual([
        { url: new URL('/account/two-factor', location.href).href, type: 'replace' }
      ])
    );
  });
});

// 2차 인증 화면이 읽는 설정 플로우. Kratos v26.2.0의 칸 모양이다.
// enrol은 등록하지 않은 계정, enrolled는 인증 앱만 등록한 계정, manage는 인증 앱과 복구 코드를 등록한 계정, codes는 복구 코드를 새로 만들어 확인을 기다리는 플로우다
function settingsFlow(
  id: string,
  kind: 'enrol' | 'enrol-with-codes' | 'enrolled' | 'manage' | 'codes',
  extra: Partial<Flow> = {}
): Flow {
  const button = (group: string, name: string) => ({
    group,
    attributes: { name, value: 'true' },
    messages: []
  });

  const enrol: Flow['ui']['nodes'] = [
    {
      type: 'img',
      group: 'totp',
      attributes: { id: 'totp_qr', src: 'data:image/png;base64,iVBORw0KGgo=' },
      messages: []
    },
    {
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
    },
    { group: 'totp', attributes: { name: 'totp_code', value: '' }, messages: [] },
    { group: 'totp', attributes: { name: 'method', value: 'totp' }, messages: [] }
  ];

  const nodes = {
    enrol: [...enrol, button('lookup_secret', 'lookup_secret_regenerate')],
    'enrol-with-codes': [
      ...enrol,
      button('lookup_secret', 'lookup_secret_reveal'),
      button('lookup_secret', 'lookup_secret_disable')
    ],
    enrolled: [button('totp', 'totp_unlink'), button('lookup_secret', 'lookup_secret_regenerate')],
    manage: [
      button('totp', 'totp_unlink'),
      button('lookup_secret', 'lookup_secret_reveal'),
      button('lookup_secret', 'lookup_secret_disable')
    ],
    codes: [
      button('totp', 'totp_unlink'),
      {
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
      },
      button('lookup_secret', 'lookup_secret_confirm')
    ]
  }[kind];

  return { ...flow(id, nodes, kind === 'codes' ? 'show_form' : undefined), ...extra };
}

function saved(id: string, kind: Parameters<typeof settingsFlow>[1], extra: Partial<Flow> = {}) {
  return { status: 200, body: settingsFlow(id, kind, { state: 'success', ...extra }) };
}

const settingsBrowser = `${AUTH_PUBLIC_URL}/identity/self-service/settings/browser`;

describe('2차 인증 화면', () => {
  beforeEach(() => fakeTurnstile());

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  // 보낸 제출의 본문과 실은 Turnstile 토큰
  function posts(sent: Sent[]) {
    return sent.flatMap((s) =>
      s.method === 'POST'
        ? [{ ...JSON.parse(s.body), token: s.headers.get('X-Turnstile-Token') }]
        : []
    );
  }

  it('등록하지 않은 계정이면 QR 코드와 직접 입력할 키를 보인다', async () => {
    const sent = auth([
      ['/settings/browser', [{ status: 200, body: settingsFlow('s1', 'enrol') }]]
    ]);

    openAt('');
    const screen = await render(TwoFactorPage);

    await expect.element(screen.getByRole('heading', { name: '2차 인증 설정' })).toBeVisible();
    await expect
      .element(screen.getByText('로그인할 때 비밀번호와 함께 인증 앱의 코드를 입력합니다.'))
      .toBeVisible();
    await expect
      .element(screen.getByRole('img', { name: '인증 앱에 등록할 QR 코드' }))
      .toHaveAttribute('src', 'data:image/png;base64,iVBORw0KGgo=');
    await expect.element(screen.getByText('PJPW HY33 JWV7 G6R4')).toBeVisible();
    expect(sent[0].url).toBe(settingsBrowser);
  });

  it('코드를 내면 인증 앱 등록과 복구 코드 만들기를 차례로 보내고 제출마다 새 토큰을 실은 뒤 복구 코드를 보인다', async () => {
    const sent = auth([
      ['/settings/browser', [{ status: 200, body: settingsFlow('s1', 'enrol') }]],
      ['/submit', [saved('s1', 'enrolled'), { status: 200, body: settingsFlow('s1', 'codes') }]]
    ]);

    openAt('');
    const screen = await render(TwoFactorPage);

    await screen.getByLabelText('인증 앱 코드').fill('123 456');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();

    await expect.element(screen.getByRole('heading', { name: '복구 코드' })).toBeVisible();
    expect(
      [...screen.getByRole('list', { name: '복구 코드' }).element().children].map(
        (item) => item.textContent
      )
    ).toEqual(['dofv46as', '18ysupgr']);
    await expect
      .element(
        screen.getByText('이 화면을 떠나면 코드를 다시 볼 수 없습니다. 안전한 곳에 보관해주세요.')
      )
      .toBeVisible();
    expect(posts(sent)).toEqual([
      { method: 'totp', totp_code: '123456', csrf_token: 'csrf-s1', token: 'token-1' },
      {
        method: 'lookup_secret',
        lookup_secret_regenerate: true,
        csrf_token: 'csrf-s1',
        token: 'token-2'
      }
    ]);
  });

  it('승인 화면 주소를 돌아갈 곳으로 붙여 열면 등록과 복구 코드 확인을 마친 뒤 그 주소로 가고, 이 화면은 방문 기록에 남기지 않는다', async () => {
    const back = approvalAfterSecondFactor();

    const sent = auth([
      [
        '/settings/browser',
        [{ status: 200, body: settingsFlow('s1', 'enrol', { return_to: back }) }]
      ],
      [
        '/submit',
        [
          saved('s1', 'enrolled', { return_to: back }),
          { status: 200, body: settingsFlow('s1', 'codes') },
          saved('s1', 'manage')
        ]
      ]
    ]);

    openAt(`?return_to=${encodeURIComponent(back)}`);
    const visits = watchNavigation();
    const screen = await render(TwoFactorPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: back, type: 'replace' }]));
    expect(sent[0].url).toBe(`${settingsBrowser}?return_to=${encodeURIComponent(back)}`);
  });

  it('돌아갈 곳이 다른 출처의 승인 화면이면 등록을 마쳐도 그곳으로 가지 않는다', async () => {
    const back = 'https://elsewhere.example/account/consent?consent_challenge=cc-1';

    auth([
      [
        '/settings/browser',
        [{ status: 200, body: settingsFlow('s1', 'enrol', { return_to: back }) }]
      ],
      [
        '/submit',
        [
          saved('s1', 'enrolled', { return_to: back }),
          { status: 200, body: settingsFlow('s1', 'codes') },
          saved('s1', 'manage')
        ]
      ]
    ]);

    openAt(`?return_to=${encodeURIComponent(back)}`);
    const visits = watchNavigation();
    const screen = await render(TwoFactorPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await expect.element(screen.getByText('2차 인증을 켰습니다')).toBeVisible();
    expect(visits).toEqual([]);
  });

  it('돌아갈 주소를 붙여 열면 그 주소로 설정 플로우를 만들고, 등록을 마치면 켰다고 알리며 Kratos가 허용한 주소로 돌아가는 링크를 둔다', async () => {
    const back = 'https://mo.momeet.date/#/settings';

    // Kratos는 복구 코드를 만든 응답부터 플로우에 return_to를 싣지 않는다
    const sent = auth([
      [
        '/settings/browser',
        [{ status: 200, body: settingsFlow('s1', 'enrol', { return_to: back }) }]
      ],
      [
        '/submit',
        [
          saved('s1', 'enrolled', { return_to: back }),
          { status: 200, body: settingsFlow('s1', 'codes') },
          saved('s1', 'manage')
        ]
      ]
    ]);

    openAt(`?return_to=${encodeURIComponent(back)}`);
    const screen = await render(TwoFactorPage);

    await expect.element(screen.getByRole('link', { name: '돌아가기' })).not.toBeInTheDocument();
    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await expect.element(screen.getByRole('heading', { name: '2차 인증' })).toBeVisible();
    await expect.element(screen.getByText('2차 인증을 켰습니다')).toBeVisible();
    const link = screen.getByRole('link', { name: '돌아가기' });

    await expect.element(link).toHaveAttribute('href', back);
    await expect.element(link).toHaveAttribute('data-sveltekit-reload');
    expect(sent[0].url).toBe(`${settingsBrowser}?return_to=${encodeURIComponent(back)}`);
  });

  it('인증 앱 코드가 틀리면 코드 칸에 알리고 복구 코드를 만들지 않는다', async () => {
    const wrong = settingsFlow('s1', 'enrol');

    wrong.ui.nodes
      .find((n) => n.attributes.name === 'totp_code')
      ?.messages.push({
        id: 4000008,
        text: '',
        type: 'error'
      });

    const sent = auth([
      ['/settings/browser', [{ status: 200, body: settingsFlow('s1', 'enrol') }]],
      ['/submit', [{ status: 400, body: wrong }]]
    ]);

    const screen = await render(TwoFactorPage);

    await screen.getByLabelText('인증 앱 코드').fill('000000');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();

    await expect.element(screen.getByText('코드가 올바르지 않습니다')).toBeVisible();
    await expect
      .element(screen.getByLabelText('인증 앱 코드'))
      .toHaveAttribute('aria-invalid', 'true');
    expect(posts(sent)).toHaveLength(1);
  });

  it('세션이 오래되어 다시 로그인하라고 하면 Kratos가 준 로그인으로 가고 이 화면의 같은 플로우로 돌아오게 한다', async () => {
    auth([
      ['/settings/flows', [{ status: 200, body: settingsFlow('s1', 'manage') }]],
      [
        '/submit',
        [
          {
            status: 403,
            body: {
              error: { id: 'session_refresh_required' },
              redirect_browser_to: `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&return_to=x`
            }
          }
        ]
      ]
    ]);

    openAt('?flow=s1');
    const visits = watchNavigation();
    const screen = await render(TwoFactorPage);

    await screen.getByRole('button', { name: '새 복구 코드 받기' }).click();

    const here = new URL('/account/two-factor?flow=s1', location.href).href;

    await vi.waitFor(() =>
      expect(visits).toEqual([
        {
          url: `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?refresh=true&return_to=${encodeURIComponent(here)}`,
          type: 'push'
        }
      ])
    );
  });

  it('2차 인증을 마치지 않은 세션으로 열면 Kratos가 준 2차 인증 로그인으로 가고 연 주소로 돌아오게 한다', async () => {
    auth([
      [
        '/settings/browser',
        [
          {
            status: 403,
            body: {
              error: { id: 'session_aal2_required' },
              redirect_browser_to: `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?aal=aal2&return_to=x`
            }
          }
        ]
      ]
    ]);

    openAt('?return_to=https%3A%2F%2Fmo.momeet.date%2F');
    const opened = location.href;
    const visits = watchNavigation();

    await render(TwoFactorPage);

    await vi.waitFor(() =>
      expect(visits.map((v) => v.url)).toEqual([
        `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?aal=aal2&return_to=${encodeURIComponent(opened)}`
      ])
    );
  });

  it('로그인하지 않은 브라우저로 열면 로그인한 뒤 이 화면으로 돌아오게 한다', async () => {
    auth([['/settings/browser', [{ status: 401, body: { error: { id: 'session_inactive' } } }]]]);

    openAt('');
    const opened = location.href;
    const visits = watchNavigation();

    await render(TwoFactorPage);

    await vi.waitFor(() =>
      expect(visits.map((v) => v.url)).toEqual([
        `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?return_to=${encodeURIComponent(opened)}`
      ])
    );
  });

  it('새 기기에 등록을 누르면 인증 앱을 지운 뒤 새 QR 코드를 보이고, 등록하면 있던 복구 코드는 그대로 둔다', async () => {
    const sent = auth([
      ['/settings/flows', [{ status: 200, body: settingsFlow('s1', 'manage') }]],
      ['/submit', [saved('s1', 'enrol-with-codes'), saved('s1', 'manage')]]
    ]);

    openAt('?flow=s1');
    const screen = await render(TwoFactorPage);

    await screen.getByRole('button', { name: '새 기기에 등록' }).click();
    await expect.element(screen.getByText('새 기기의 인증 앱에 등록해주세요.')).toBeVisible();
    await screen.getByLabelText('인증 앱 코드').fill('654321');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();

    await expect.element(screen.getByText('새 기기를 등록했습니다')).toBeVisible();
    expect(posts(sent)).toEqual([
      { method: 'totp', totp_unlink: true, csrf_token: 'csrf-s1', token: 'token-1' },
      { method: 'totp', totp_code: '654321', csrf_token: 'csrf-s1', token: 'token-2' }
    ]);
  });

  it('새 복구 코드 받기를 누르면 새 코드를 보이고, 계속하기를 누르면 저장했다고 알린다', async () => {
    const sent = auth([
      ['/settings/flows', [{ status: 200, body: settingsFlow('s1', 'manage') }]],
      ['/submit', [{ status: 200, body: settingsFlow('s1', 'codes') }, saved('s1', 'manage')]]
    ]);

    openAt('?flow=s1');
    const screen = await render(TwoFactorPage);

    await screen.getByRole('button', { name: '새 복구 코드 받기' }).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await expect.element(screen.getByText('새 복구 코드를 저장했습니다')).toBeVisible();
    expect(posts(sent).map(({ token, ...body }) => [Object.keys(body)[1], token])).toEqual([
      ['lookup_secret_regenerate', 'token-1'],
      ['lookup_secret_confirm', 'token-2']
    ]);
  });

  it('2차 인증 끄기는 한 번 더 확인한 뒤 인증 앱과 복구 코드를 차례로 지우고 껐다고 알린다', async () => {
    const sent = auth([
      ['/settings/flows', [{ status: 200, body: settingsFlow('s1', 'manage') }]],
      ['/submit', [saved('s1', 'enrol-with-codes'), saved('s1', 'enrol')]]
    ]);

    openAt('?flow=s1');
    const screen = await render(TwoFactorPage);

    await screen.getByRole('button', { name: '2차 인증 끄기' }).click();
    await expect.element(screen.getByText('끄면 로그인할 때 비밀번호만 입력합니다.')).toBeVisible();
    expect(posts(sent)).toHaveLength(0);
    await screen.getByRole('button', { name: '끄기', exact: true }).click();

    await expect.element(screen.getByText('2차 인증을 껐습니다')).toBeVisible();
    expect(posts(sent)).toEqual([
      { method: 'totp', totp_unlink: true, csrf_token: 'csrf-s1', token: 'token-1' },
      {
        method: 'lookup_secret',
        lookup_secret_disable: true,
        csrf_token: 'csrf-s1',
        token: 'token-2'
      }
    ]);
  });

  it('확인 상자를 불러오지 못하면 아무것도 보내지 않고 알린다', async () => {
    fakeTurnstile({ failing: true });

    const sent = auth([
      ['/settings/browser', [{ status: 200, body: settingsFlow('s1', 'enrol') }]]
    ]);

    const screen = await render(TwoFactorPage);

    await screen.getByLabelText('인증 앱 코드').fill('123456');
    await screen.getByRole('button', { name: '인증 앱 등록' }).click();

    await expect
      .element(screen.getByText('지금은 확인할 수 없습니다. 잠시 후 다시 시도해주세요'))
      .toBeVisible();
    expect(posts(sent)).toHaveLength(0);
  });
});

describe('비밀번호 재설정 화면', () => {
  const self = `${AUTH_PUBLIC_URL}/identity/self-service`;
  const refused = { status: 400, body: { error: { id: 'session_already_available' } } };
  const whoami = `${AUTH_PUBLIC_URL}/identity/sessions/whoami`;

  const loggedOut: Array<[string, Answer[]]> = [
    ['/logout/browser', [{ status: 200, body: { logout_url: `${self}/logout?token=t` } }]],
    ['/logout?token=t', [{ status: 204, body: {} }]]
  ];

  const sentEmail = {
    status: 200,
    body: flow(
      'rc1',
      [{ attributes: { name: 'email', value: 'haneul@example.com' }, messages: [] }],
      'sent_email'
    )
  };

  // 보낸 요청의 메서드와 주소(쿼리 없이)
  function paths(sent: Sent[]) {
    return sent.map((s) => `${s.method} ${s.url.split('?')[0]}`);
  }

  // 이 브라우저의 앱이 로그인되어 있다
  beforeEach(() => localStorage.setItem('FlutterSecureStorage.momeet.oauth_tokens', 'sealed'));

  it('앱도 로그인된 브라우저에서 열면 이메일 칸 없이 계정 주소를 보이고, 코드 받기를 누르면 로그아웃 뒤 새 플로우로 코드를 요청한다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused, { status: 200, body: flow('rc1', [], 'choose_method') }]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      ...loggedOut,
      ['/submit', [sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await expect
      .element(
        screen.getByText(/^haneul@example\.com\s+이 주소로 비밀번호 변경 코드를 보냅니다\.$/)
      )
      .toBeVisible();
    await expect.element(screen.getByLabelText('이메일')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '로그아웃' })).not.toBeInTheDocument();
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
    expect(paths(sent)).toEqual([
      `GET ${self}/recovery/browser`,
      `GET ${whoami}`,
      `GET ${self}/logout/browser`,
      `GET ${self}/logout`,
      `GET ${self}/recovery/browser`,
      `POST ${self}/submit`
    ]);
    expect(JSON.parse(sent[5].body)).toEqual({
      method: 'code',
      email: 'haneul@example.com',
      csrf_token: 'csrf-rc1'
    });
  });

  it('앱이 로그인되어 있지 않은 브라우저에 세션만 남아 있으면 계정 주소를 묻지 않고 이메일 칸을 보이며, 입력해 코드 받기를 누르면 로그아웃 뒤 새 플로우로 코드를 요청한다', async () => {
    localStorage.removeItem('FlutterSecureStorage.momeet.oauth_tokens');

    const sent = auth([
      ['/recovery/browser', [refused, { status: 200, body: flow('rc1', [], 'choose_method') }]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      ...loggedOut,
      ['/submit', [sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    await expect.element(screen.getByText(/haneul@example\.com/)).not.toBeInTheDocument();
    await screen.getByLabelText('이메일').fill('minsu@example.com');
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
    expect(paths(sent)).toEqual([
      `GET ${self}/recovery/browser`,
      `GET ${self}/logout/browser`,
      `GET ${self}/logout`,
      `GET ${self}/recovery/browser`,
      `POST ${self}/submit`
    ]);
    expect(JSON.parse(sent[4].body)).toMatchObject({ method: 'code', email: 'minsu@example.com' });
  });

  it('로그인한 브라우저에서 계정 주소를 읽지 못하면 이메일 칸을 보이고, 입력해 코드 받기를 누르면 로그아웃 뒤 새 플로우로 코드를 요청한다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused, { status: 200, body: flow('rc1', [], 'choose_method') }]],
      ['/sessions/whoami', [{ status: 401, body: { error: { id: 'session_inactive' } } }]],
      ...loggedOut,
      ['/submit', [sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await expect.element(screen.getByText(/가입한 이메일 주소를 입력해주세요/)).toBeVisible();
    await screen.getByLabelText('이메일').fill(' haneul@example.com ');
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
    expect(paths(sent)).toEqual([
      `GET ${self}/recovery/browser`,
      `GET ${whoami}`,
      `GET ${self}/logout/browser`,
      `GET ${self}/logout`,
      `GET ${self}/recovery/browser`,
      `POST ${self}/submit`
    ]);
    expect(JSON.parse(sent[5].body)).toMatchObject({ method: 'code', email: 'haneul@example.com' });
  });

  it('로그인한 브라우저에서 화면을 열기만 해서는 로그아웃 요청을 보내지 않고 알림도 띄우지 않는다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      ...loggedOut
    ]);

    const screen = await render(RecoveryPage);

    await expect.element(screen.getByRole('button', { name: '코드 받기' })).toBeEnabled();
    expect(sent.some((s) => s.url.includes('/logout'))).toBe(false);
    await expect.element(screen.getByRole('alert')).not.toBeInTheDocument();
  });

  it('로그아웃이 실패하면 오류를 알리고 같은 화면에 남으며, 다시 누르면 코드를 요청한다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused, { status: 200, body: flow('rc1', [], 'choose_method') }]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      [
        '/logout/browser',
        [
          { status: 500, body: {} },
          { status: 200, body: { logout_url: `${self}/logout?token=t` } }
        ]
      ],
      ['/logout?token=t', [{ status: 204, body: {} }]],
      ['/submit', [sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
    expect(sent.filter((s) => s.url.includes('/recovery/browser'))).toHaveLength(1);

    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(1);
  });

  it('로그아웃한 뒤에도 플로우가 만들어지지 않으면 오류를 알리고 코드를 요청하지 않는다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      ...loggedOut
    ]);

    const screen = await render(RecoveryPage);

    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByRole('alert')).toHaveTextContent('이미 로그인되어 있습니다');
    await expect.element(screen.getByRole('button', { name: '코드 받기' })).toBeEnabled();
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });

  it('로그아웃 뒤 코드 요청이 한도에 걸리면 알리고, 다시 누르면 끝난 세션을 두고 코드를 요청한다', async () => {
    const created = { status: 200, body: flow('rc1', [], 'choose_method') };

    auth([
      ['/recovery/browser', [refused, created, created, created]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      [
        '/logout/browser',
        [
          { status: 200, body: { logout_url: `${self}/logout?token=t` } },
          { status: 401, body: { error: { id: 'session_inactive' } } },
          { status: 401, body: { error: { id: 'session_inactive' } } }
        ]
      ],
      ['/logout?token=t', [{ status: 204, body: {} }]],
      ['/submit', [{ status: 429, body: {} }, sentEmail, sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await screen.getByRole('button', { name: '코드 받기' }).click();
    await expect.element(screen.getByText(/요청이 너무 많습니다/)).toBeVisible();

    await screen.getByRole('button', { name: '코드 받기' }).click();
    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
  });

  it('로그인한 브라우저에서 계정 주소를 묻는 요청이 연결되지 않으면 이메일 칸을 보인다', async () => {
    auth([['/recovery/browser', [refused]]]);

    const screen = await render(RecoveryPage);

    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '코드 받기' })).toBeEnabled();
  });

  it('로그인한 브라우저에서 코드를 받은 뒤 코드 다시 받기를 누르면 로그아웃 없이 같은 플로우에 다시 요청한다', async () => {
    const sent = auth([
      ['/recovery/browser', [refused, { status: 200, body: flow('rc1', [], 'choose_method') }]],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ],
      ...loggedOut,
      ['/submit', [sentEmail]]
    ]);

    const screen = await render(RecoveryPage);

    await screen.getByRole('button', { name: '코드 받기' }).click();
    await expect.element(screen.getByLabelText('재설정 코드')).toBeVisible();
    await screen.getByRole('button', { name: '코드 다시 받기' }).click();

    await expect.poll(() => sent.filter((s) => s.method === 'POST')).toHaveLength(2);
    expect(JSON.parse(sent.at(-1)?.body ?? '{}')).toMatchObject({
      method: 'code',
      email: 'haneul@example.com'
    });
    expect(sent.filter((s) => s.url.includes('/logout'))).toHaveLength(2);
  });
});

describe('비밀번호 확인 칸', () => {
  it('가입할 때 두 비밀번호가 다르면 보내지 않고 확인 칸에 알린다', async () => {
    const sent = auth([['/registration/browser', [{ status: 200, body: flow('r1') }]]]);

    const screen = await render(RegistrationPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByLabelText('비밀번호 확인').fill('momeet-2025');
    await screen.getByRole('button', { name: '회원가입' }).click();

    await expect
      .element(screen.getByLabelText('비밀번호 확인'))
      .toHaveAccessibleDescription('비밀번호가 일치하지 않습니다');
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });

  it('새 비밀번호의 확인 칸을 비우면 보내지 않고 다시 입력하라고 알린다', async () => {
    const sent = auth([['/settings/flows', [{ status: 200, body: flow('s1') }]]]);

    openAt('?flow=s1');
    const screen = await render(SettingsPage);

    await screen.getByLabelText('새 비밀번호', { exact: true }).fill('momeet-2027');
    await screen.getByRole('button', { name: '비밀번호 변경' }).click();

    await expect
      .element(screen.getByLabelText('새 비밀번호 확인'))
      .toHaveAccessibleDescription('비밀번호를 다시 입력해주세요');
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(0);
  });
});

describe('이메일 인증 화면', () => {
  const email = { attributes: { name: 'email', value: 'haneul@example.com' }, messages: [] };

  it('주소에 flow가 없으면 이메일부터 받고, 코드를 보내면 코드 칸으로 옮긴다', async () => {
    auth([
      ['/verification/browser', [{ status: 200, body: flow('v1', [], 'choose_method') }]],
      ['/submit', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]
    ]);

    const screen = await render(VerificationPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('인증 코드')).toHaveFocus();
    await expect
      .element(screen.getByText('haneul@example.com(으)로 보낸 6자리 코드를 입력해주세요.'))
      .toBeVisible();
  });

  it('코드를 보냈다는 Kratos의 안내는 알림으로 한 번 더 보이지 않는다', async () => {
    const sent = flow('v1', [email], 'sent_email');

    sent.ui.messages = [{ id: 1080003, text: 'An email containing a code…', type: 'info' }];
    auth([['/verification/flows', [{ status: 200, body: sent }]]]);

    openAt('?flow=v1');
    const screen = await render(VerificationPage);

    await expect.element(screen.getByLabelText('인증 코드')).toBeVisible();
    await expect.element(screen.getByRole('alert')).not.toBeInTheDocument();
  });

  it('코드 다시 받기를 누르면 플로우의 이메일로 코드를 다시 요청한다', async () => {
    const sent = auth([
      ['/verification/flows', [{ status: 200, body: flow('v1', [email], 'sent_email') }]],
      ['/submit', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]
    ]);

    openAt('?flow=v1');
    const screen = await render(VerificationPage);

    await screen.getByRole('button', { name: '코드 다시 받기' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toMatchObject({
      method: 'code',
      email: 'haneul@example.com'
    });
  });

  it('맞는 코드에 404가 오면 플로우를 다시 읽어 인증을 마쳤다고 보인다', async () => {
    auth([
      [
        '/verification/flows',
        [
          { status: 200, body: flow('v1', [email], 'sent_email') },
          { status: 200, body: flow('v1', [email], 'passed_challenge') }
        ]
      ],
      ['/submit', [{ status: 404, body: {} }]]
    ]);

    openAt('?flow=v1&login_challenge=ch-1');
    const screen = await render(VerificationPage);

    await screen.getByLabelText('인증 코드').fill('482915');
    await screen.getByRole('button', { name: '인증하기' }).click();

    await expect
      .element(screen.getByRole('link', { name: '로그인' }))
      .toHaveAttribute('href', '/account/login?login_challenge=ch-1');
  });
});

describe('메일 링크의 코드', () => {
  const email = { attributes: { name: 'email', value: 'haneul@example.com' }, messages: [] };

  const fromLink =
    '메일 링크의 코드를 채웠습니다. 본인이 발급한 코드가 맞다면 인증하기를 눌러주세요.';

  it('flow와 code가 있는 링크로 열면 코드 칸을 채우고 안내를 바꾸며 제출하지 않는다', async () => {
    const sent = auth([
      ['/verification/flows', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]
    ]);

    openAt('?flow=v1&code=482915');
    const screen = await render(VerificationPage);

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('482915');
    await expect.element(screen.getByText(fromLink)).toBeVisible();
    expect(sent.filter((s) => s.method === 'POST')).toEqual([]);
  });

  it('링크로 열면 주소에서 code만 빼고 flow와 login_challenge는 남긴다', async () => {
    auth([['/verification/flows', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]]);

    openAt('?flow=v1&code=482915&login_challenge=ch-1');
    const screen = await render(VerificationPage);

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('482915');
    expect(location.search).toBe('?flow=v1&login_challenge=ch-1');
  });

  it('flow 없이 code만 있으면 주소에서 code를 빼고, 코드를 받아도 칸은 비어 있다', async () => {
    auth([
      ['/verification/browser', [{ status: 200, body: flow('v1', [], 'choose_method') }]],
      ['/submit', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]
    ]);

    openAt('?code=482915');
    const screen = await render(VerificationPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('');
    await expect
      .element(screen.getByText('haneul@example.com(으)로 보낸 6자리 코드를 입력해주세요.'))
      .toBeVisible();
    expect(location.search).toBe('');
  });

  it('링크의 플로우가 이미 인증을 마쳤으면 코드 칸 없이 인증을 마쳤다고 보인다', async () => {
    auth([
      ['/verification/flows', [{ status: 200, body: flow('v1', [email], 'passed_challenge') }]]
    ]);

    openAt('?flow=v1&code=482915');
    const screen = await render(VerificationPage);

    await expect
      .element(screen.getByText('이메일이 인증되었습니다. 로그인해주세요.'))
      .toBeVisible();
    await expect.element(screen.getByLabelText('인증 코드')).not.toBeInTheDocument();
  });

  it('링크의 플로우가 만료되었으면 새 플로우로 이메일부터 받고, 코드를 받아도 칸은 비어 있다', async () => {
    auth([
      [
        '/verification/flows',
        [{ status: 410, body: { error: { id: 'self_service_flow_expired' } } }]
      ],
      ['/verification/browser', [{ status: 200, body: flow('v2', [], 'choose_method') }]],
      ['/submit', [{ status: 200, body: flow('v2', [email], 'sent_email') }]]
    ]);

    openAt('?flow=v1&code=482915');
    const screen = await render(VerificationPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByRole('button', { name: '코드 받기' }).click();

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('');
    await expect.element(screen.getByText(fromLink)).not.toBeInTheDocument();
  });

  it('링크의 코드를 채운 뒤 코드 다시 받기를 누르면 칸을 비우고 보낸 주소의 안내로 돌아간다', async () => {
    auth([
      ['/verification/flows', [{ status: 200, body: flow('v1', [email], 'sent_email') }]],
      ['/submit', [{ status: 200, body: flow('v1', [email], 'sent_email') }]]
    ]);

    openAt('?flow=v1&code=482915');
    const screen = await render(VerificationPage);

    await expect.element(screen.getByText(fromLink)).toBeVisible();
    await screen.getByRole('button', { name: '코드 다시 받기' }).click();

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('');
    await expect
      .element(screen.getByText('haneul@example.com(으)로 보낸 6자리 코드를 입력해주세요.'))
      .toBeVisible();
  });

  it('링크의 코드를 채운 뒤 인증하기를 누르면 그 코드를 제출한다', async () => {
    const sent = auth([
      ['/verification/flows', [{ status: 200, body: flow('v1', [email], 'sent_email') }]],
      ['/submit', [{ status: 200, body: flow('v1', [email], 'passed_challenge') }]]
    ]);

    openAt('?flow=v1&code=482915');
    const screen = await render(VerificationPage);

    await expect.element(screen.getByLabelText('인증 코드')).toHaveValue('482915');
    await screen.getByRole('button', { name: '인증하기' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toMatchObject({
      method: 'code',
      code: '482915'
    });
  });
});

describe('비밀번호 변경 화면', () => {
  it('계정 복구로 만든 세션이 없으면 비밀번호 재설정으로 가는 버튼을 보인다', async () => {
    auth([['/settings/browser', [{ status: 401, body: { error: { id: 'session_inactive' } } }]]]);

    openAt('?login_challenge=ch-1');
    const screen = await render(SettingsPage);

    await expect
      .element(screen.getByRole('link', { name: '비밀번호 재설정' }))
      .toHaveAttribute('href', '/account/recovery?login_challenge=ch-1');
    await expect
      .element(screen.getByLabelText('새 비밀번호', { exact: true }))
      .not.toBeInTheDocument();
  });

  it('앱에 로그인하지 않은 브라우저에서 비밀번호를 바꾸면 다른 기기의 로그인이 끊겼다고 알리고 로그인 버튼을 보인다', async () => {
    const settings = { ...flow('s1'), identity: { traits: { email: 'haneul@example.com' } } };

    auth([
      ['/settings/flows', [{ status: 200, body: settings }]],
      ['/submit', [{ status: 200, body: { ...settings, state: 'success' } }]]
    ]);

    openAt('?flow=s1');
    const screen = await render(SettingsPage);

    await screen.getByLabelText('새 비밀번호', { exact: true }).fill('momeet-2027');
    await screen.getByLabelText('새 비밀번호 확인').fill('momeet-2027');
    await screen.getByRole('button', { name: '비밀번호 변경' }).click();

    await expect
      .element(screen.getByText('비밀번호를 바꿨습니다. 다른 기기의 로그인은 끊겼습니다.'))
      .toBeVisible();
    await expect.element(screen.getByRole('link', { name: '로그인' })).toBeVisible();
    await expect
      .element(screen.getByRole('link', { name: '모모밋으로 돌아가기' }))
      .not.toBeInTheDocument();
  });

  it('앱에 로그인한 브라우저에서 비밀번호를 바꾸면 모모밋으로 돌아가는 버튼을 보인다', async () => {
    const settings = { ...flow('s1'), identity: { traits: { email: 'haneul@example.com' } } };

    localStorage.setItem('FlutterSecureStorage.momeet.oauth_tokens', 'sealed');
    auth([
      ['/settings/flows', [{ status: 200, body: settings }]],
      ['/submit', [{ status: 200, body: { ...settings, state: 'success' } }]]
    ]);

    openAt('?flow=s1');
    const screen = await render(SettingsPage);

    await screen.getByLabelText('새 비밀번호', { exact: true }).fill('momeet-2027');
    await screen.getByLabelText('새 비밀번호 확인').fill('momeet-2027');
    await screen.getByRole('button', { name: '비밀번호 변경' }).click();

    const back = screen.getByRole('link', { name: '모모밋으로 돌아가기' });

    await expect.element(back).toHaveAttribute('href', '/#/');
    await expect.element(back).toHaveAttribute('data-sveltekit-reload');
    await expect
      .element(screen.getByRole('link', { name: '로그인', exact: true }))
      .not.toBeInTheDocument();
  });
});

describe('클라이언트 승인 화면', () => {
  it('화면을 열기만 해서는 결정을 보내지 않는다', async () => {
    const sent = auth([
      [
        '/consent/request',
        [
          {
            status: 200,
            body: { client_id: 'c1', client_name: '스터디 플래너', requested_scope: ['openid'] }
          }
        ]
      ]
    ]);

    openAt('?consent_challenge=cc-1');
    const screen = await render(ConsentPage);

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    expect(sent.map((s) => s.method)).toEqual(['GET']);
    expect(sent[0].url).toBe(`${AUTH_PUBLIC_URL}/consent/request?consent_challenge=cc-1`);
  });

  it('클라이언트 이름이 없으면 client_id를 보인다', async () => {
    auth([
      [
        '/consent/request',
        [{ status: 200, body: { client_id: 'planner-web', requested_scope: [] } }]
      ]
    ]);

    openAt('?consent_challenge=cc-1');
    const screen = await render(ConsentPage);

    await expect
      .element(screen.getByRole('heading', { level: 1 }))
      .toHaveTextContent('planner-web에 로그인');
  });

  it('요청이 만료되었으면 버튼 없이 처음부터 다시 시도하라고 알린다', async () => {
    auth([
      ['/consent/request', [{ status: 404, body: { error: { id: 'invalid_consent_challenge' } } }]]
    ]);

    openAt('?consent_challenge=old');
    const screen = await render(ConsentPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('요청 시간이 지났습니다. 처음부터 다시 시도해주세요');
    await expect.element(screen.getByRole('button', { name: '계속하기' })).not.toBeInTheDocument();
  });

  it('계속하기를 누르면 auth가 준 주소로 가고 승인 화면은 방문 기록에 남기지 않는다', async () => {
    openAt('?consent_challenge=cc-1');
    auth([
      [
        '/consent/request',
        [{ status: 200, body: { client_id: 'c1', requested_scope: ['openid'] } }]
      ],
      ['/consent', [{ status: 200, body: { redirect_to: hydraContinue() } }]]
    ]);

    const visits = watchNavigation();
    const screen = await render(ConsentPage);

    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
  });

  it('취소를 보내지 못하면 알리고 다시 누를 수 있게 한다', async () => {
    const sent = auth([
      [
        '/consent/request',
        [{ status: 200, body: { client_id: 'c1', requested_scope: ['openid'] } }]
      ],
      ['/consent', [{ status: 403, body: { error: { id: 'consent_forbidden' } } }]]
    ]);

    openAt('?consent_challenge=cc-1');
    const screen = await render(ConsentPage);

    await screen.getByRole('button', { name: '취소' }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('다른 계정으로 로그인되어 있습니다. 처음부터 다시 시도해주세요');
    await expect.element(screen.getByRole('button', { name: '취소' })).toBeEnabled();
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '')).toEqual({
      consent_challenge: 'cc-1',
      accept: false
    });
  });
});

// client_id가 https 주소인 클라이언트의 인가 요청
const urlClient = (metadata: Partial<ClientIdMetadata> = {}, clientName = ''): Reply => ({
  status: 200,
  body: {
    client_id: 'https://tool.example.net/oauth/client.json',
    client_name: clientName,
    requested_scope: ['mcp:read', 'mcp:write', 'offline_access'],
    client_id_metadata: {
      trusted: false,
      client_id_host: 'tool.example.net',
      declared_name: '일정 정리 도우미',
      redirect_host: 'tool.example.net',
      loopback_redirect: false,
      new_domain: 'no',
      read_requested: true,
      write_requested: true,
      ...metadata
    }
  }
});

const writeSwitch = { name: '내 일정, 할 일, 약속을 대신 적고 고쳐 주기' };

const writeDescription = '켜면 이 앱이 일정, 할 일, 약속을 만들고, 바꾸고, 지울 수 있어요.';

async function openUrlClient(reply: Reply, decided: Reply[] = []) {
  openAt('?consent_challenge=cc-1');

  const sent = auth([
    ['/consent/request', [reply]],
    ['/consent', decided]
  ]);

  const screen = await render(ConsentPage);

  await expect.element(screen.getByRole('button', { name: '취소' })).toBeEnabled();

  return { sent, screen };
}

// 확인할 점 상자의 항목
function cautionItems(screen: Awaited<ReturnType<typeof render>>) {
  return [...screen.getByRole('note').element().querySelectorAll('li')].map((li) =>
    li.textContent?.replace(/\s+/g, ' ').trim()
  );
}

// 계속하면 할 수 있는 일의 목록. 확인할 점 상자의 항목은 넣지 않는다
function grantList(screen: Awaited<ReturnType<typeof render>>) {
  return [...screen.container.querySelectorAll('li')].flatMap((li) =>
    li.closest('[role="note"]') ? [] : [li.textContent?.trim()]
  );
}

describe('주소로 된 클라이언트의 승인 화면', () => {
  it('이름을 보여 주는 클라이언트면 그 이름에 로그인한다고 보이고 확인할 점 상자를 두지 않는다', async () => {
    const { screen } = await openUrlClient(urlClient({ trusted: true }, '일정 정리 도우미'));

    await expect
      .element(screen.getByRole('heading', { level: 1 }))
      .toHaveTextContent('일정 정리 도우미에 로그인');
    await expect.element(screen.getByText('계속하면 이 앱이 할 수 있는 일이에요.')).toBeVisible();
    await expect.element(screen.getByRole('note')).not.toBeInTheDocument();
    await expect.element(screen.getByText('이동할 주소')).toBeVisible();
  });

  it('확인되지 않은 클라이언트면 제목에 client_id의 호스트를 쓰고, 앱이 밝힌 이름은 확인되지 않은 앱이라는 안내 안에만 보인다', async () => {
    const { screen } = await openUrlClient(urlClient());

    const heading = screen.getByRole('heading', { level: 1 });

    await expect.element(heading).toHaveTextContent('tool.example.net에 로그인');
    await expect.element(heading).not.toHaveTextContent('일정 정리 도우미');
    await expect
      .element(screen.getByRole('note'))
      .toHaveTextContent(
        '누가 만든 앱인지 알 수 없어요. 앱이 적은 이름 ‘일정 정리 도우미’도 지어낸 것일 수 있어요.'
      );
  });

  it('앱이 밝힌 이름이 없으면 확인되지 않은 앱이라는 안내만 보인다', async () => {
    const { screen } = await openUrlClient(urlClient({ declared_name: '' }));

    await expect.element(screen.getByRole('note')).toBeVisible();
    expect(cautionItems(screen)).toEqual(['누가 만든 앱인지 알 수 없어요.']);
  });

  it('결과를 이 기기의 앱이 받으면 이름을 보여 주라고 해도 호스트로 부르고, 확인할 점을 상자 하나에 모아 보인다', async () => {
    const { screen } = await openUrlClient(
      urlClient(
        { trusted: true, loopback_redirect: true, redirect_host: 'localhost', new_domain: 'yes' },
        '일정 정리 도우미'
      )
    );

    await expect
      .element(screen.getByRole('heading', { level: 1 }))
      .toHaveTextContent('tool.example.net에 로그인');
    expect(screen.getByRole('note').elements()).toHaveLength(1);

    expect(cautionItems(screen)).toEqual([
      '누가 만든 앱인지 알 수 없어요. 앱이 적은 이름 ‘일정 정리 도우미’도 지어낸 것일 수 있어요.',
      '주소가 생긴 지 얼마 안 된 앱이에요. 피싱하려고 갓 구워낸 사이트일 수 있어요.',
      '방금 이 기기에서 이 앱을 직접 실행하셨나요? 아니라면 몰래 실행된 악성 프로그램일 수 있으니 취소하세요.'
    ]);
    await expect.element(screen.getByText('localhost')).toBeVisible();
  });

  it('최근 등록된 도메인이면 이름을 보여 주는 클라이언트에도 안내와 그 이유를 보인다', async () => {
    const { screen } = await openUrlClient(
      urlClient({ trusted: true, new_domain: 'yes' }, '일정 정리 도우미')
    );

    await expect.element(screen.getByRole('note')).toBeVisible();
    expect(cautionItems(screen)).toEqual([
      '주소가 생긴 지 얼마 안 된 앱이에요. 피싱하려고 갓 구워낸 사이트일 수 있어요.'
    ]);
  });

  it.each(['no', 'unknown'] as const)(
    '최근 등록된 도메인 확인 결과가 %s이면 안내하지 않는다',
    async (newDomain) => {
      const { screen } = await openUrlClient(urlClient({ new_domain: newDomain }));

      await expect.element(screen.getByRole('note')).toBeVisible();
      await expect
        .element(screen.getByText('주소가 생긴 지 얼마 안 된 앱이에요.'))
        .not.toBeInTheDocument();
    }
  );

  it('읽기만 요청하면 이메일 주소와 이름 보기 없이 일정, 할 일, 약속 보기를 목록에 넣고 바꾸는 권한의 스위치는 두지 않는다', async () => {
    const reply = urlClient({ write_requested: false });

    // SAFETY: urlClient가 만든 응답 본문이다
    (reply.body as AuthBody).requested_scope = ['mcp:read'];
    const { screen } = await openUrlClient(reply);

    expect(grantList(screen)).toEqual(['내 일정, 할 일, 약속을 보고 알려 주기']);
    await expect.element(screen.getByRole('switch')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });

  it('읽기와 쓰기를 요청하면 일정, 할 일, 약속 보기는 목록에 넣고, 바꾸는 권한은 꺼진 스위치로 두며 바로 계속할 수 있다', async () => {
    const { screen } = await openUrlClient(urlClient());

    expect(grantList(screen)).toEqual([
      '내 일정, 할 일, 약속을 보고 알려 주기',
      '다시 로그인하지 않아도 계속 도와주기'
    ]);
    await expect.element(screen.getByRole('switch', writeSwitch)).not.toBeChecked();
    await expect
      .element(screen.getByRole('switch', writeSwitch))
      .toHaveAccessibleDescription(writeDescription);
    await expect.element(screen.getByText('켜야 계속할 수 있어요.')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });

  it('쓰기만 요청하면 계속 연결하기만 목록에 두고 스위치를 켜야 계속할 수 있다고 알리고, 켜면 계속하기를 누를 수 있다', async () => {
    const { screen } = await openUrlClient(urlClient({ read_requested: false }));

    expect(grantList(screen)).toEqual(['다시 로그인하지 않아도 계속 도와주기']);
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
    await expect
      .element(screen.getByRole('switch', writeSwitch))
      .toHaveAccessibleDescription(`${writeDescription} 켜야 계속할 수 있어요.`);

    await screen.getByRole('switch', writeSwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    await expect.element(screen.getByText('켜야 계속할 수 있어요.')).not.toBeInTheDocument();
    await expect
      .element(screen.getByRole('switch', writeSwitch))
      .toHaveAccessibleDescription(writeDescription);

    await screen.getByRole('switch', writeSwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
  });

  it('읽기도 쓰기도 요청하지 않았으면 계속하기를 누를 수 없고 취소만 할 수 있다', async () => {
    const { screen } = await openUrlClient(
      urlClient({ read_requested: false, write_requested: false })
    );

    expect(grantList(screen)).toEqual(['다시 로그인하지 않아도 계속 도와주기']);

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
    await expect.element(screen.getByRole('switch')).not.toBeInTheDocument();
  });

  it('쓰기만 요청하고 계속 연결하기도 요청하지 않으면 목록 없이 스위치만 두고, 켜야 계속할 수 있다', async () => {
    const reply = urlClient({ read_requested: false });

    // SAFETY: urlClient가 만든 응답 본문이다
    (reply.body as AuthBody).requested_scope = ['mcp:write'];
    const { screen } = await openUrlClient(reply);

    expect(grantList(screen)).toEqual([]);
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();

    await screen.getByRole('switch', writeSwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });

  it('줄 권한이 하나도 없으면 할 수 있는 일 없이 계속하기를 누를 수 없게 둔다', async () => {
    const reply = urlClient({ read_requested: false, write_requested: false });

    // SAFETY: urlClient가 만든 응답 본문이다
    (reply.body as AuthBody).requested_scope = [];
    const { screen } = await openUrlClient(reply);

    expect(grantList(screen)).toEqual([]);
    await expect
      .element(screen.getByText('계속하면 이 앱이 할 수 있는 일이에요.'))
      .not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
    await expect.element(screen.getByRole('button', { name: '취소' })).toBeEnabled();
  });

  it('스위치를 끈 채 계속하기를 누르면 write를 false로 보낸다', async () => {
    const { sent, screen } = await openUrlClient(urlClient(), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    watchNavigation();

    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() =>
      expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
        consent_challenge: 'cc-1',
        accept: true,
        write: false
      })
    );
  });

  it('스위치를 켜고 계속하기를 누르면 write를 true로 보낸다', async () => {
    const { sent, screen } = await openUrlClient(urlClient(), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    watchNavigation();

    await screen.getByRole('switch', writeSwitch).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() =>
      expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
        consent_challenge: 'cc-1',
        accept: true,
        write: true
      })
    );
  });

  it('스위치를 켜고 취소를 누르면 write 없이 거부만 보낸다', async () => {
    const { sent, screen } = await openUrlClient(urlClient(), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    watchNavigation();

    await screen.getByRole('switch', writeSwitch).click();
    await screen.getByRole('button', { name: '취소' }).click();

    await vi.waitFor(() =>
      expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
        consent_challenge: 'cc-1',
        accept: false
      })
    );
  });

  it('결정을 보내지 못하면 알리고 켠 스위치를 그대로 둔 채 다시 누를 수 있게 한다', async () => {
    const { screen } = await openUrlClient(urlClient(), [
      { status: 403, body: { error: { id: 'consent_forbidden' } } }
    ]);

    await screen.getByRole('switch', writeSwitch).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    await expect.element(screen.getByRole('alert')).toBeVisible();
    await expect.element(screen.getByRole('switch', writeSwitch)).toBeChecked();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });
});

const visibilitySwitch = { name: '공개 범위를 대신 바꿔 주기' };

const visibilityDescription = '켜면 이 앱이 일정, 할 일, 약속을 누구에게 보일지 바꿀 수 있어요.';

// 계속하기를 누른 뒤 보낸 결정
async function sentDecision(sent: Sent[]) {
  await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));

  return JSON.parse(sent.find((s) => s.method === 'POST')!.body);
}

describe('주소로 된 클라이언트가 하나씩 켜는 권한을 요청한 승인 화면', () => {
  it('요청한 scope마다 꺼진 스위치를 수정하는 권한 다음에 두고, 설명이 없는 scope는 이름만 보인다', async () => {
    const { screen } = await openUrlClient(
      urlClient({ opt_in_requested: ['mcp:visibility', 'mcp:export'] })
    );

    // SAFETY: 스위치는 label이 붙는 button 요소다
    expect(
      screen
        .getByRole('switch')
        .elements()
        .map((el) => (el as HTMLButtonElement).labels[0]?.textContent)
    ).toEqual(['내 일정, 할 일, 약속을 대신 적고 고쳐 주기', visibilitySwitch.name, 'mcp:export']);

    for (const el of screen.getByRole('switch').elements()) {
      await expect.element(el).not.toBeChecked();
    }

    await expect
      .element(screen.getByRole('switch', visibilitySwitch))
      .toHaveAccessibleDescription(visibilityDescription);
    await expect
      .element(screen.getByRole('switch', { name: 'mcp:export' }))
      .toHaveAccessibleDescription('');
    await expect.element(screen.getByText(/켜야 계속할 수 있어요/)).not.toBeInTheDocument();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });

  it('아무것도 켜지 않고 계속하기를 누르면 opt_in을 빈 목록으로 보낸다', async () => {
    const { sent, screen } = await openUrlClient(
      urlClient({ opt_in_requested: ['mcp:visibility'] }),
      [{ status: 200, body: { redirect_to: hydraContinue() } }]
    );

    watchNavigation();
    await screen.getByRole('button', { name: '계속하기' }).click();

    expect(await sentDecision(sent)).toEqual({
      consent_challenge: 'cc-1',
      accept: true,
      write: false,
      opt_in: []
    });
  });

  it('스위치를 켜고 끄고 계속하기를 누르면 켜 둔 scope만 요청한 차례대로 보낸다', async () => {
    const { sent, screen } = await openUrlClient(
      urlClient({ opt_in_requested: ['mcp:visibility', 'mcp:export', 'mcp:share'] }),
      [{ status: 200, body: { redirect_to: hydraContinue() } }]
    );

    watchNavigation();
    await screen.getByRole('switch', { name: 'mcp:share' }).click();
    await screen.getByRole('switch', { name: 'mcp:export' }).click();
    await screen.getByRole('switch', visibilitySwitch).click();
    await screen.getByRole('switch', { name: 'mcp:export' }).click();
    await screen.getByRole('button', { name: '계속하기' }).click();

    expect(await sentDecision(sent)).toEqual({
      consent_challenge: 'cc-1',
      accept: true,
      write: false,
      opt_in: ['mcp:visibility', 'mcp:share']
    });
  });

  it('opt_in_requested가 빈 목록이면 스위치를 더 두지 않고 opt_in 없이 보낸다', async () => {
    const { sent, screen } = await openUrlClient(urlClient({ opt_in_requested: [] }), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    expect(screen.getByRole('switch').elements()).toHaveLength(1);

    watchNavigation();
    await screen.getByRole('button', { name: '계속하기' }).click();

    expect(await sentDecision(sent)).toEqual({
      consent_challenge: 'cc-1',
      accept: true,
      write: false
    });
  });

  it('스위치를 켜고 취소를 누르면 opt_in 없이 거부만 보낸다', async () => {
    const { sent, screen } = await openUrlClient(
      urlClient({ opt_in_requested: ['mcp:visibility'] }),
      [{ status: 200, body: { redirect_to: hydraContinue() } }]
    );

    watchNavigation();
    await screen.getByRole('switch', visibilitySwitch).click();
    await screen.getByRole('button', { name: '취소' }).click();

    expect(await sentDecision(sent)).toEqual({ consent_challenge: 'cc-1', accept: false });
  });

  it('하나씩 켜는 권한만 요청하면 그 스위치를 켜야 계속할 수 있다고 알리고, 켜면 계속하기를 누를 수 있다', async () => {
    const { screen } = await openUrlClient(
      urlClient({
        read_requested: false,
        write_requested: false,
        opt_in_requested: ['mcp:visibility']
      })
    );

    expect(screen.getByRole('switch').elements()).toHaveLength(1);
    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
    await expect
      .element(screen.getByRole('switch', visibilitySwitch))
      .toHaveAccessibleDescription(`${visibilityDescription} 켜야 계속할 수 있어요.`);

    await screen.getByRole('switch', visibilitySwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    await expect.element(screen.getByText('켜야 계속할 수 있어요.')).not.toBeInTheDocument();

    await screen.getByRole('switch', visibilitySwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
  });

  it('읽기 없이 수정하기와 하나씩 켜는 권한을 요청하면 하나 이상 켜야 한다는 안내를 한 번만 두고, 어느 것을 켜도 계속할 수 있다', async () => {
    const { screen } = await openUrlClient(
      urlClient({ read_requested: false, opt_in_requested: ['mcp:visibility'] })
    );

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeDisabled();
    expect(screen.getByText('하나 이상 켜야 계속할 수 있어요.').elements()).toHaveLength(1);
    await expect
      .element(screen.getByRole('switch', writeSwitch))
      .toHaveAccessibleDescription(`${writeDescription} 하나 이상 켜야 계속할 수 있어요.`);
    await expect
      .element(screen.getByRole('switch', visibilitySwitch))
      .toHaveAccessibleDescription(`${visibilityDescription} 하나 이상 켜야 계속할 수 있어요.`);

    await screen.getByRole('switch', visibilitySwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    await expect
      .element(screen.getByText('하나 이상 켜야 계속할 수 있어요.'))
      .not.toBeInTheDocument();

    await screen.getByRole('switch', visibilitySwitch).click();
    await screen.getByRole('switch', writeSwitch).click();

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
  });
});

// auth가 2차 인증을 거치지 않은 계정의 세션에 주는 응답. 인가 요청은 그대로 남는다
const secondFactorRequired: Reply = {
  status: 403,
  body: { error: { id: 'second_factor_required', code: 403 } }
};

// 2차 인증을 받은 뒤 돌아올 승인 화면의 주소
const approvalAfterSecondFactor = () =>
  new URL('/account/consent?consent_challenge=cc-1&second_factor=1', location.href).href;

// 브라우저를 보낸 곳이 같은 인가 요청으로 돌아오는 2차 인증 로그인인지
function expectSecondFactorLogin(visit: Visit) {
  const url = new URL(visit.url);

  expect(visit.type).toBe('replace');
  expect(`${url.origin}${url.pathname}`).toBe(
    `${AUTH_PUBLIC_URL}/identity/self-service/login/browser`
  );
  expect(url.searchParams.get('refresh')).toBe('true');
  expect(url.searchParams.get('aal')).toBe('aal2');
  expect(url.searchParams.get('return_to')).toBe(approvalAfterSecondFactor());
}

describe('승인 화면의 2차 인증 요구', () => {
  it('요청을 읽을 때 2차 인증을 요구받으면 같은 승인 화면으로 돌아오는 2차 인증 로그인으로 가고, 이 화면은 방문 기록에 남기지 않는다', async () => {
    openAt('?consent_challenge=cc-1');
    auth([['/consent/request', [secondFactorRequired]]]);

    const visits = watchNavigation();

    await render(ConsentPage);

    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expectSecondFactorLogin(visits[0]);
  });

  it('계속하기를 누른 뒤 2차 인증을 요구받으면 같은 2차 인증 로그인으로 간다', async () => {
    const { screen } = await openUrlClient(urlClient(), [secondFactorRequired]);

    const visits = watchNavigation();

    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expectSecondFactorLogin(visits[0]);
  });

  it('2차 인증을 거쳐 돌아왔는데 다시 요구받으면 가지 않고 알리며, 다시 시도를 누르면 2차 인증 로그인으로 간다', async () => {
    openAt('?consent_challenge=cc-1&second_factor=1');
    auth([['/consent/request', [secondFactorRequired]]]);

    const visits = watchNavigation();
    const screen = await render(ConsentPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('2차 인증을 확인하지 못했어요. 다시 시도해 주세요.');
    expect(visits).toEqual([]);

    await screen.getByRole('button', { name: '다시 시도' }).click();

    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expectSecondFactorLogin(visits[0]);
  });

  it('2차 인증을 거쳐 돌아온 표시가 있어도 요청을 읽고 계속하기를 보내며, 그때 요구받으면 2차 인증 로그인으로 간다', async () => {
    openAt('?consent_challenge=cc-1&second_factor=1');

    const sent = auth([
      ['/consent/request', [urlClient()]],
      ['/consent', [secondFactorRequired]]
    ]);

    const screen = await render(ConsentPage);
    const visits = watchNavigation();

    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expectSecondFactorLogin(visits[0]);
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
      consent_challenge: 'cc-1',
      accept: true,
      write: false
    });
  });

  it('취소는 2차 인증과 상관없이 거부를 보내고 Hydra가 준 주소로 간다', async () => {
    // Hydra가 준 주소는 화면을 연 주소를 기준으로 만든다
    openAt('?consent_challenge=cc-1');

    const { sent, screen } = await openUrlClient(urlClient(), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    const visits = watchNavigation();

    await screen.getByRole('button', { name: '취소' }).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
    expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
      consent_challenge: 'cc-1',
      accept: false
    });
  });
});

describe('주소로 되지 않은 클라이언트의 승인 화면', () => {
  it('확인할 점, 스위치, 이동할 주소 없이 이름과 할 일만 보이고, 계속하기에는 write를 보내지 않는다', async () => {
    openAt('?consent_challenge=cc-1');

    const sent = auth([
      [
        '/consent/request',
        [
          {
            status: 200,
            body: {
              client_id: 'c1',
              client_name: '스터디 플래너',
              requested_scope: ['openid', 'offline_access']
            }
          }
        ]
      ],
      ['/consent', [{ status: 200, body: { redirect_to: hydraContinue() } }]]
    ]);

    watchNavigation();
    const screen = await render(ConsentPage);

    await expect.element(screen.getByText('계속하면 이 앱이 할 수 있는 일이에요.')).toBeVisible();
    expect(grantList(screen)).toEqual([
      '내 이메일 주소와 이름 확인하기',
      '다시 로그인하지 않아도 계속 도와주기'
    ]);
    await expect.element(screen.getByRole('note')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('switch')).not.toBeInTheDocument();
    await expect.element(screen.getByText('이동할 주소')).not.toBeInTheDocument();

    await screen.getByRole('button', { name: '계속하기' }).click();

    await vi.waitFor(() =>
      expect(JSON.parse(sent.find((s) => s.method === 'POST')?.body ?? '{}')).toEqual({
        consent_challenge: 'cc-1',
        accept: true
      })
    );
  });
});

// 연결된 앱 화면이 받는 목록의 항목. 이름을 확인한 도구, 확인되지 않은 도구, 주소로 되지 않은 클라이언트
const toolApp: Approval = {
  client_id: 'https://planner.example.com/oauth/client.json',
  client_name: '스터디 플래너 AI',
  granted_scope: ['openid', 'offline_access', 'mcp:read', 'mcp:write'],
  handled_at: '2026-12-05T09:30:00Z',
  client_id_metadata: {
    trusted: true,
    client_id_host: 'planner.example.com',
    declared_name: '스터디 플래너 AI',
    read_granted: true,
    write_granted: true
  }
};

const unverifiedApp: Approval = {
  client_id: 'https://tool.example.net/oauth/client.json',
  client_name: '',
  granted_scope: ['openid', 'mcp:read'],
  handled_at: '2026-12-03T02:00:00Z',
  client_id_metadata: {
    trusted: false,
    client_id_host: 'tool.example.net',
    declared_name: '일정 정리 도우미',
    read_granted: true,
    write_granted: false
  }
};

const partnerApp: Approval = {
  client_id: 'partner-app',
  client_name: '캠퍼스 시간표',
  granted_scope: ['openid', 'offline_access'],
  handled_at: '2026-11-20T05:00:00Z'
};

const approvalsUrl = `${AUTH_PUBLIC_URL}/consent/approvals`;

function approvals(list: Approval[]): Reply {
  return { status: 200, body: { approvals: list } };
}

const noSession: Reply = { status: 403, body: { error: { id: 'consent_forbidden' } } };

async function openConnectedApps(list: Approval[], search = '') {
  const sent = auth([['/consent/approvals', [approvals(list)]]]);

  openAt(search);
  const screen = await render(ConnectedAppsPage);

  await expect.element(screen.getByRole('heading', { name: '연결된 앱', level: 1 })).toBeVisible();

  return { sent, screen };
}

// 목록의 앱 하나. 앱 이름이 들어간 항목으로 찾는다
function appItem(name: string) {
  return page
    .getByRole('list', { name: '연결된 앱' })
    .getByRole('listitem')
    .filter({ hasText: name });
}

describe('연결된 앱 화면', () => {
  it('auth가 준 차례(최근에 연결한 앱부터)대로 앱 이름과 연결한 날을 보인다', async () => {
    const { sent, screen } = await openConnectedApps([toolApp, unverifiedApp, partnerApp]);

    expect(
      screen
        .getByRole('heading', { level: 2 })
        .elements()
        .map((h) => h.textContent)
    ).toEqual(['스터디 플래너 AI', 'tool.example.net', '캠퍼스 시간표']);
    await expect
      .element(appItem('스터디 플래너 AI'))
      .toMatchTextContent(/연결한 날 2026\. 12\. 5\./);
    await expect.element(screen.getByText('내 모모밋 계정에 연결한 앱이에요.')).toBeVisible();
    expect(sent.map((s) => [s.method, s.url])).toEqual([['GET', approvalsUrl]]);
  });

  it('이름을 확인한 앱은 이름으로 부르고 확인되지 않은 앱이라는 안내를 두지 않는다', async () => {
    const { screen } = await openConnectedApps([toolApp]);

    await expect
      .element(screen.getByText('누가 만든 앱인지 알 수 없어요.'))
      .not.toBeInTheDocument();
  });

  it('확인되지 않은 앱은 client_id의 호스트로 부르고, 앱이 밝힌 이름은 확인되지 않은 앱이라는 안내 안에만 보인다', async () => {
    const { screen } = await openConnectedApps([unverifiedApp]);

    const item = appItem('tool.example.net');

    await expect
      .element(item)
      .toMatchTextContent(
        '누가 만든 앱인지 알 수 없어요. 앱이 적은 이름 ‘일정 정리 도우미’도 지어낸 것일 수 있어요.'
      );
    await expect
      .element(screen.getByRole('heading', { level: 2 }))
      .not.toHaveTextContent('일정 정리 도우미');
  });

  it('앱이 밝힌 이름이 없는 확인되지 않은 앱은 확인되지 않은 앱이라는 안내만 보인다', async () => {
    const { screen } = await openConnectedApps([
      {
        ...unverifiedApp,
        client_id_metadata: { ...unverifiedApp.client_id_metadata!, declared_name: '' }
      }
    ]);

    await expect.element(screen.getByText('누가 만든 앱인지 알 수 없어요.')).toBeVisible();
    await expect.element(screen.getByText(/앱이 적은 이름/)).not.toBeInTheDocument();
  });

  it('보기만 허락한 앱은 일정, 할 일, 약속 보기만, 수정도 허락한 앱은 수정하기와 계속 연결하기까지 보인다', async () => {
    await openConnectedApps([toolApp, unverifiedApp]);

    const grants = (name: string) =>
      appItem(name)
        .getByRole('list', { name: '할 수 있는 일' })
        .getByRole('listitem')
        .elements()
        .map((item) => item.textContent?.trim());

    expect(grants('스터디 플래너 AI')).toEqual([
      '내 일정, 할 일, 약속을 보고 알려 주기',
      '내 일정, 할 일, 약속을 대신 적고 고쳐 주기',
      '다시 로그인하지 않아도 계속 도와주기'
    ]);
    expect(grants('tool.example.net')).toEqual(['내 일정, 할 일, 약속을 보고 알려 주기']);
  });

  it('켜서 준 권한이 있는 앱은 수정하기 다음에 그 권한을 보이고, 설명이 없는 권한은 이름을 보인다', async () => {
    await openConnectedApps([
      {
        ...toolApp,
        client_id_metadata: {
          ...toolApp.client_id_metadata!,
          opt_in_granted: ['mcp:visibility', 'mcp:export']
        }
      }
    ]);

    expect(
      appItem('스터디 플래너 AI')
        .getByRole('list', { name: '할 수 있는 일' })
        .getByRole('listitem')
        .elements()
        .map((item) => item.textContent?.trim())
    ).toEqual([
      '내 일정, 할 일, 약속을 보고 알려 주기',
      '내 일정, 할 일, 약속을 대신 적고 고쳐 주기',
      '공개 범위를 대신 바꿔 주기',
      'mcp:export',
      '다시 로그인하지 않아도 계속 도와주기'
    ]);
  });

  it('주소로 되지 않은 클라이언트는 client_name으로 부르고, 이름이 없으면 client_id로 부르며, 클라이언트 승인 화면과 같은 설명을 보인다', async () => {
    const { screen } = await openConnectedApps([
      partnerApp,
      { ...partnerApp, client_id: 'planner-web', client_name: '' }
    ]);

    await expect.element(screen.getByRole('heading', { name: 'planner-web' })).toBeVisible();
    await expect
      .element(appItem('캠퍼스 시간표').getByRole('list', { name: '할 수 있는 일' }))
      .toMatchTextContent(/내 이메일 주소와 이름 확인하기/);
    await expect
      .element(appItem('캠퍼스 시간표'))
      .toMatchTextContent(/다시 로그인하지 않아도 계속 도와주기/);
  });

  it('연결된 앱이 없으면 무엇이 여기에 나오는지 알린다', async () => {
    const { screen } = await openConnectedApps([]);

    await expect
      .element(screen.getByText(/연결한 앱이 없어요/))
      .toHaveTextContent(
        '연결한 앱이 없어요. 다른 앱에서 모모밋 계정으로 로그인하면 여기에 보여요.'
      );
    await expect.element(screen.getByRole('list', { name: '연결된 앱' })).not.toBeInTheDocument();
  });

  it('연결 끊기를 누르면 무엇이 바뀌는지 묻기만 하고, 취소하면 아무것도 보내지 않는다', async () => {
    const { sent, screen } = await openConnectedApps([toolApp, unverifiedApp]);

    await appItem('tool.example.net').getByRole('button', { name: '연결 끊기' }).click();

    const confirm = screen.getByRole('group', { name: 'tool.example.net 연결 끊기' });

    await expect
      .element(confirm)
      .toMatchTextContent(/^끊으면 이 앱은 다시 로그인하기 전까지 내 계정을 쓸 수 없어요\./);
    await confirm.getByRole('button', { name: '취소' }).click();

    await expect.element(confirm).not.toBeInTheDocument();
    expect(sent.map((s) => s.method)).toEqual(['GET']);
  });

  it('끊기를 누르면 그 앱의 client_id를 보내고, 목록에서 빼고 다시 읽으며, 끊었고 몇 분은 동작할 수 있다고 알린다', async () => {
    const sent = auth([
      [
        '/consent/approvals',
        [approvals([toolApp, unverifiedApp]), { status: 204, body: {} }, approvals([toolApp])]
      ]
    ]);

    const screen = await render(ConnectedAppsPage);

    await appItem('tool.example.net').getByRole('button', { name: '연결 끊기' }).click();
    await screen.getByRole('button', { name: '끊기', exact: true }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent(
        'tool.example.net 연결을 끊었어요. 몇 분 동안은 끊기 전처럼 동작할 수 있어요.'
      );
    await expect
      .element(screen.getByRole('heading', { name: 'tool.example.net' }))
      .not.toBeInTheDocument();
    await vi.waitFor(() => expect(sent).toHaveLength(3));
    expect(sent.map((s) => [s.method, s.url, s.body])).toEqual([
      ['GET', approvalsUrl, ''],
      ['DELETE', approvalsUrl, JSON.stringify({ client_id: unverifiedApp.client_id })],
      ['GET', approvalsUrl, '']
    ]);
    expect(sent[1].headers.get('Content-Type')).toBe('application/json');
    await expect.element(screen.getByRole('heading', { name: '스터디 플래너 AI' })).toBeVisible();
  });

  it('끊지 못하면 오류를 알리고 그 앱을 목록에 그대로 둔다', async () => {
    auth([['/consent/approvals', [approvals([toolApp]), { status: 502, body: {} }]]]);

    const screen = await render(ConnectedAppsPage);

    await screen.getByRole('button', { name: '연결 끊기' }).click();
    await screen.getByRole('button', { name: '끊기', exact: true }).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
    await expect.element(screen.getByRole('heading', { name: '스터디 플래너 AI' })).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '연결 끊기' })).toBeEnabled();
  });

  it('목록을 읽지 못하면 오류와 다시 시도를 보이고, 다시 시도하면 목록을 보인다', async () => {
    const sent = auth([
      ['/consent/approvals', [{ status: 502, body: {} }, approvals([partnerApp])]]
    ]);

    const screen = await render(ConnectedAppsPage);

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
    await screen.getByRole('button', { name: '다시 시도' }).click();

    await expect.element(screen.getByRole('heading', { name: '캠퍼스 시간표' })).toBeVisible();
    await expect.element(screen.getByRole('alert')).not.toBeInTheDocument();
    expect(sent).toHaveLength(2);
  });

  it('세션이 없으면 Kratos의 로그인으로 가고, 로그인한 뒤 돌아올 곳은 돌아갈 주소까지 붙은 이 화면이다', async () => {
    const search = `?return_to=${encodeURIComponent(`${location.origin}/#/mypage`)}`;

    openAt(search);
    auth([
      ['/consent/approvals', [noSession]],
      ['/sessions/whoami', [{ status: 401, body: { error: { id: 'session_inactive' } } }]]
    ]);
    const visits = watchNavigation();

    await render(ConnectedAppsPage);

    await vi.waitFor(() =>
      expect(visits).toEqual([
        {
          url: `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?return_to=${encodeURIComponent(location.href)}`,
          type: 'push'
        }
      ])
    );
  });

  it('2차 인증을 마치지 않은 세션이면 Kratos가 준 2차 인증 로그인으로 가고, 돌아올 곳은 이 화면으로 바꾼다', async () => {
    auth([
      ['/consent/approvals', [noSession]],
      [
        '/sessions/whoami',
        [
          {
            status: 403,
            body: {
              error: { id: 'session_aal2_required' },
              redirect_browser_to: `${AUTH_PUBLIC_URL}/identity/self-service/login/browser?aal=aal2&return_to=https%3A%2F%2Felsewhere.example%2F`
            }
          }
        ]
      ]
    ]);
    const visits = watchNavigation();

    await render(ConnectedAppsPage);

    await vi.waitFor(() => expect(visits).toHaveLength(1));

    const target = new URL(visits[0].url);

    expect(target.searchParams.get('aal')).toBe('aal2');
    expect(target.searchParams.get('return_to')).toBe(location.href);
  });

  it('끊을 때 세션이 끝났으면 끊지 않고 로그인으로 간다', async () => {
    auth([
      ['/consent/approvals', [approvals([toolApp]), noSession]],
      ['/sessions/whoami', [{ status: 401, body: { error: { id: 'session_inactive' } } }]]
    ]);

    const screen = await render(ConnectedAppsPage);
    const visits = watchNavigation();

    await screen.getByRole('button', { name: '연결 끊기' }).click();
    await screen.getByRole('button', { name: '끊기', exact: true }).click();

    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expect(visits[0].url).toContain('/identity/self-service/login/browser?return_to=');
    await expect.element(screen.getByRole('heading', { name: '스터디 플래너 AI' })).toBeVisible();
  });

  it('앱의 설정에서 이 사이트의 주소를 return_to로 붙여 열면 돌아가기 링크를 둔다', async () => {
    const back = `${location.origin}/#/mypage`;

    const { screen } = await openConnectedApps([toolApp], `?return_to=${encodeURIComponent(back)}`);

    const link = screen.getByRole('link', { name: '돌아가기' });

    await expect.element(link).toHaveAttribute('href', back);
    await expect.element(link).toHaveAttribute('data-sveltekit-reload');
  });

  it('return_to가 다른 출처의 주소면 돌아가기 링크를 두지 않는다', async () => {
    const { screen } = await openConnectedApps(
      [toolApp],
      `?return_to=${encodeURIComponent('https://elsewhere.example/#/mypage')}`
    );

    await expect.element(screen.getByRole('link', { name: '돌아가기' })).not.toBeInTheDocument();
  });
});

const privacyNotice =
  '이 앱은 받아 간 정보를 자체 방침에 따라 보관하고, 국외에서 처리할 수 있어요. 연결은 언제든 끊을 수 있어요. 자세히 보기';

describe('승인 화면의 정보 처리 안내', () => {
  async function expectNotice(screen: Awaited<ReturnType<typeof render>>) {
    const link = screen.getByRole('link', { name: '개인정보처리방침에서 자세히 보기' });

    await expect
      .element(screen.getByText(/^이 앱은 받아 간 정보를/))
      .toHaveTextContent(privacyNotice);
    await expect.element(link).toHaveTextContent('자세히 보기');
    await expect.element(link).toHaveAttribute('href', '/privacy#s5');
    await expect.element(link).toHaveAttribute('target', '_blank');
    await expect.element(link).toHaveAttribute('rel', 'noopener');
  }

  it('주소로 된 클라이언트면 이동할 주소 아래, 계속하기 위에 안내와 개인정보처리방침 제3자 제공 항목으로 가는 링크를 새 탭으로 둔다', async () => {
    const { screen } = await openUrlClient(urlClient());

    await expectNotice(screen);

    const notice = screen.getByText(/^이 앱은 받아 간 정보를/).element();

    const place = (node: Node) => notice.compareDocumentPosition(node);

    expect(
      place(screen.getByText('이동할 주소').element()) & Node.DOCUMENT_POSITION_PRECEDING
    ).toBeTruthy();
    expect(
      place(screen.getByRole('button', { name: '계속하기' }).element()) &
        Node.DOCUMENT_POSITION_FOLLOWING
    ).toBeTruthy();
  });

  it('주소로 되지 않은 클라이언트도 계속하기 위에 같은 안내와 링크를 둔다', async () => {
    openAt('?consent_challenge=cc-1');

    auth([
      [
        '/consent/request',
        [
          {
            status: 200,
            body: { client_id: 'c1', client_name: '스터디 플래너', requested_scope: ['openid'] }
          }
        ]
      ]
    ]);

    const screen = await render(ConsentPage);

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    await expectNotice(screen);
  });

  it('요청을 읽지 못해 버튼이 없으면 안내도 두지 않는다', async () => {
    openAt('?consent_challenge=cc-1');

    auth([['/consent/request', [{ status: 404, body: { error: { id: 'not_found' } } }]]]);

    const screen = await render(ConsentPage);

    await expect.element(screen.getByRole('alert')).toBeVisible();
    await expect.element(screen.getByRole('button', { name: '계속하기' })).not.toBeInTheDocument();
    await expect.element(screen.getByText(/^이 앱은 받아 간 정보를/)).not.toBeInTheDocument();
    await expect.element(screen.getByRole('link', { name: /자세히 보기/ })).not.toBeInTheDocument();
  });
});

// 주소로 된 클라이언트가 요청한 로그아웃
const logoutRequest = (trusted = false, declaredName = '일정 정리 도우미'): Reply => ({
  status: 200,
  // SAFETY: 로그아웃 요청의 client_id_metadata에는 아래 세 필드만 온다
  body: {
    client_id: 'https://tool.example.net/oauth/client.json',
    client_name: trusted ? '일정 정리 도우미' : '',
    client_id_metadata: {
      trusted,
      client_id_host: 'tool.example.net',
      declared_name: declaredName
    }
  } as AuthBody
});

const logoutSearch = '?logout_challenge=lc%201';

async function openLogout(request: Answer, decided: Answer[] = []) {
  openAt(logoutSearch);

  const sent = auth([
    ['/consent/logout/request', [request]],
    ['/consent/logout', decided]
  ]);

  const visits = watchNavigation();
  const screen = await render(ConsentPage);

  return { sent, visits, screen };
}

const signOut = { name: '로그아웃' };

const staySignedIn = { name: '로그인 유지' };

const backToApp = { name: '모모밋으로 돌아가기' };

describe('로그아웃 승인 화면', () => {
  // hydraContinue가 화면을 연 주소를 쓴다
  beforeEach(() => openAt(logoutSearch));

  it('화면을 열기만 해서는 로그아웃 요청을 읽을 뿐 결정을 보내지 않는다', async () => {
    const { sent, visits, screen } = await openLogout(logoutRequest());

    await expect.element(screen.getByRole('button', signOut)).toBeEnabled();
    await expect.element(screen.getByRole('button', staySignedIn)).toBeEnabled();
    await expect
      .element(screen.getByRole('heading', { level: 1 }))
      .toHaveTextContent('모모밋에서 로그아웃할까요?');
    expect(sent.map((s) => [s.method, s.url])).toEqual([
      ['GET', `${AUTH_PUBLIC_URL}/consent/logout/request?logout_challenge=lc%201`]
    ]);
    expect(visits).toEqual([]);
  });

  it('이름을 확인한 앱이면 그 이름을 보이고 안내 상자를 두지 않는다', async () => {
    const { screen } = await openLogout(logoutRequest(true));

    await expect.element(screen.getByText('일정 정리 도우미', { exact: true })).toBeVisible();
    await expect.element(screen.getByRole('note')).not.toBeInTheDocument();
  });

  it('확인되지 않은 앱이면 호스트로 부르고, 앱이 밝힌 이름은 안내 안에만 보인다', async () => {
    const { screen } = await openLogout(logoutRequest());

    await expect.element(screen.getByText('tool.example.net', { exact: true })).toBeVisible();
    await expect
      .element(screen.getByRole('note'))
      .toHaveTextContent(
        '누가 만든 앱인지 알 수 없어요. 앱이 적은 이름 ‘일정 정리 도우미’도 지어낸 것일 수 있어요.'
      );
    expect(screen.getByText(/일정 정리 도우미/).elements()).toHaveLength(1);
  });

  it('확인되지 않은 앱이 이름을 밝히지 않았으면 누가 만든 앱인지 알 수 없다고만 알린다', async () => {
    const { screen } = await openLogout(logoutRequest(false, ''));

    await expect.element(screen.getByRole('note')).toBeVisible();
    expect(screen.getByRole('note').element().textContent?.trim()).toBe(
      '누가 만든 앱인지 알 수 없어요.'
    );
  });

  it('로그아웃을 누르면 auth가 준 주소로 가고 화면은 방문 기록에 남기지 않는다', async () => {
    const { sent, visits, screen } = await openLogout(logoutRequest(), [
      { status: 200, body: { redirect_to: hydraContinue() } }
    ]);

    await screen.getByRole('button', signOut).click();

    await vi.waitFor(() => expect(visits).toEqual([{ url: hydraContinue(), type: 'replace' }]));
    expect(sent.at(-1)?.url).toBe(`${AUTH_PUBLIC_URL}/consent/logout`);
    expect(await sentDecision(sent)).toEqual({ logout_challenge: 'lc 1', accept: true });
  });

  it('로그인 유지를 누르면 첫 화면으로 가고 화면은 방문 기록에 남기지 않는다', async () => {
    const { sent, visits, screen } = await openLogout(logoutRequest(), [{ status: 204, body: {} }]);

    await screen.getByRole('button', staySignedIn).click();

    await vi.waitFor(() =>
      expect(visits).toEqual([{ url: new URL('/', location.href).href, type: 'replace' }])
    );
    expect(await sentDecision(sent)).toEqual({ logout_challenge: 'lc 1', accept: false });
  });

  it.each([
    ['http, https가 아닌 주소', { redirect_to: 'javascript:void(0)' }],
    ['주소 없는 응답', {}]
  ])('로그아웃을 눌러 %s를 받으면 이동하지 않고 알린다', async (_, body) => {
    const { visits, screen } = await openLogout(logoutRequest(), [{ status: 200, body }]);

    await screen.getByRole('button', signOut).click();

    await expect
      .element(screen.getByRole('alert'))
      .toHaveTextContent('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
    await expect.element(screen.getByRole('button', signOut)).toBeEnabled();
    expect(visits).toEqual([]);
  });

  it('응답을 기다리는 동안 버튼을 다시 눌러도 결정은 한 번만 보낸다', async () => {
    let answer!: (reply: Reply) => void;

    const pending = new Promise<Reply>((resolve) => (answer = resolve));
    const { sent, visits, screen } = await openLogout(logoutRequest(), [pending]);

    await expect.element(screen.getByRole('button', signOut)).toBeEnabled();

    // SAFETY: 위에서 찾은 버튼이다
    const button = screen.getByRole('button', signOut).element() as HTMLButtonElement;

    button.click();
    button.click();

    await expect.element(screen.getByRole('button', signOut)).toBeDisabled();
    await expect.element(screen.getByRole('button', staySignedIn)).toBeDisabled();
    answer({ status: 200, body: { redirect_to: hydraContinue() } });
    await vi.waitFor(() => expect(visits).toHaveLength(1));
    expect(sent.filter((s) => s.method === 'POST')).toHaveLength(1);
  });

  it('요청을 읽는 동안에는 로그아웃할 수 없다는 제목도 버튼도 보이지 않는다', async () => {
    let answer!: (reply: Reply) => void;

    const pending = new Promise<Reply>((resolve) => (answer = resolve));
    const { sent, screen } = await openLogout(pending);
    const title = screen.getByRole('heading', { level: 1 });

    await vi.waitFor(() => expect(sent).toHaveLength(1));
    await expect.element(title).toHaveTextContent('모모밋에서 로그아웃할까요?');
    await expect.element(screen.getByRole('button')).not.toBeInTheDocument();
    await expect.element(screen.getByRole('link', backToApp)).not.toBeInTheDocument();
    await vi.waitFor(() => expect(document.title).toBe('로그아웃 | 모모밋'));

    answer({ status: 404, body: { error: { id: 'invalid_logout_challenge' } } });
    await expect.element(title).toHaveTextContent('여기서는 로그아웃할 수 없어요');
  });

  const invalid = '로그아웃하려면 모모밋에서 다시 시도해 주세요.';

  const failures: Array<[number, string, string]> = [
    [400, 'invalid_logout_challenge', invalid],
    [404, 'invalid_logout_challenge', invalid],
    [410, 'invalid_logout_challenge', invalid],
    [403, 'consent_forbidden', '다른 계정으로 로그인되어 있습니다. 처음부터 다시 시도해주세요'],
    [502, '', '오류가 발생했습니다. 잠시 후 다시 시도해주세요']
  ];

  it.each(failures)(
    '요청을 읽을 때 %i %s 오류를 받으면 까닭을 알리고 앱으로 돌아가는 버튼만 둔다',
    async (status, id, text) => {
      const { screen } = await openLogout({ status, body: { error: { id } } });

      await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
      await expect
        .element(screen.getByRole('heading', { level: 1 }))
        .toHaveTextContent('여기서는 로그아웃할 수 없어요');
      await expect.element(screen.getByRole('button')).not.toBeInTheDocument();

      const back = screen.getByRole('link', backToApp);

      await expect.element(back).toHaveAttribute('href', '/#/');
      await expect.element(back).toHaveAttribute('data-sveltekit-reload');
      await vi.waitFor(() => expect(document.title).toBe('로그아웃 | 모모밋'));
    }
  );

  it.each(failures)(
    '결정을 보내고 %i %s 오류를 받으면 이동하지 않고 알린다',
    async (status, id, text) => {
      const { visits, screen } = await openLogout(logoutRequest(), [
        { status, body: { error: { id } } }
      ]);

      await screen.getByRole('button', staySignedIn).click();

      await expect.element(screen.getByRole('alert')).toHaveTextContent(text);
      await expect
        .element(screen.getByRole('heading', { level: 1 }))
        .toHaveTextContent('모모밋에서 로그아웃할까요?');
      await expect.element(screen.getByRole('button', signOut)).toBeEnabled();
      await expect.element(screen.getByRole('button', staySignedIn)).toBeEnabled();
      await expect.element(screen.getByRole('link', backToApp)).not.toBeInTheDocument();
      await vi.waitFor(() => expect(document.title).toBe('로그아웃 | 모모밋'));
      expect(visits).toEqual([]);
    }
  );

  it('consent_challenge가 함께 있으면 클라이언트 승인 화면을 보인다', async () => {
    openAt('?consent_challenge=cc-1&logout_challenge=lc-1');

    const sent = auth([['/consent/request', [urlClient()]]]);
    const screen = await render(ConsentPage);

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    expect(sent.map((s) => s.url)).toEqual([
      `${AUTH_PUBLIC_URL}/consent/request?consent_challenge=cc-1`
    ]);
  });
});

describe('오류 화면', () => {
  it('오류 ID와 Kratos의 설명을 보이고, 그 밖의 필드는 보이지 않는다', async () => {
    auth([
      [
        '/errors',
        [
          {
            status: 200,
            // SAFETY: Kratos가 debug 필드를 더해 보낸 응답이다. AuthBody는 화면이 읽는 필드만 적는다
            body: {
              id: 'e-1',
              error: { code: 403, message: 'The request was rejected', reason: 'csrf mismatch' },
              debug: 'internal trace'
            } as AuthBody
          }
        ]
      ]
    ]);

    openAt('?id=e-1');
    const screen = await render(ErrorPage);

    await expect.element(screen.getByText('e-1')).toBeVisible();
    await expect
      .element(screen.getByText('403 | The request was rejected | csrf mismatch'))
      .toBeVisible();
    expect(screen.container.textContent).not.toContain('internal trace');
  });

  it('오류를 찾지 못하면 처음부터 다시 시도하라는 안내만 보인다', async () => {
    auth([['/errors', [{ status: 404, body: {} }]]]);

    openAt('?id=gone');
    const screen = await render(ErrorPage);

    await expect.element(screen.getByText(/처음부터 다시 시도해주세요/)).toBeVisible();
    await expect.element(screen.getByText('오류 ID')).not.toBeInTheDocument();
  });
});

describe('좁은 화면', () => {
  beforeEach(async () => {
    await page.viewport(320, 640);
  });

  it('긴 서비스 이름이 있어도 가로로 넘치지 않는다', async () => {
    const screen = await render(ClientApprovalScreen, {
      client: 'WeeklyPlannerForStudyGroupsAndTeamsInternationalEdition',
      grants: consentGrants(['openid', 'https://www.googleapis.com/auth/calendar.events.readonly']),
      onaccept: () => {},
      ondeny: () => {}
    });

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeVisible();
    expect(document.documentElement.scrollWidth).toBeLessThanOrEqual(320);
  });

  it('긴 이메일과 여러 줄 오류가 있어도 가로로 넘치지 않는다', async () => {
    const screen = await render(LoginScreen, {
      email: 'a-very-long-mailbox-name-for-testing@subdomain.example-company.co.kr',
      password: '',
      notice: { text: '요청이 너무 많습니다.\n30초 뒤에 다시 시도해주세요', tone: 'error' },
      fieldErrors: { password: ['유출된 적이 있는 비밀번호입니다.\n다른 비밀번호를 사용해주세요'] },
      registrationHref: '/account/registration',
      recoveryHref: '/account/recovery',
      onsubmit: () => {}
    });

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeVisible();
    expect(document.documentElement.scrollWidth).toBeLessThanOrEqual(320);
  });
});

describe('작은 휴대폰 화면', () => {
  beforeEach(() => fakeTurnstile());

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  it.each([
    [360, 640],
    [375, 667]
  ])(
    '%i×%i 화면에서 모임 로그인의 참여 방법, 이메일 폼, 게스트 폼은 세로로 넘치지 않는다',
    async (width, height) => {
      await page.viewport(width, height);
      openAt('?login_challenge=ch-1');
      auth([['/login/browser', [{ status: 200, body: meetingFlow('l1', [googleNode]) }]]]);

      const screen = await render(LoginPage);

      await expect.element(screen.getByRole('button', { name: '이메일로 로그인' })).toBeEnabled();
      await document.fonts.ready;
      expect(document.documentElement.scrollHeight).toBeLessThanOrEqual(height);

      await screen.getByRole('button', { name: '이메일로 로그인' }).click();
      await expect.element(screen.getByLabelText('이메일')).toBeVisible();
      expect(document.documentElement.scrollHeight).toBeLessThanOrEqual(height);

      await screen.getByRole('button', { name: '돌아가기' }).click();
      await screen.getByRole('button', { name: '게스트로 참여' }).click();
      await expect.element(screen.getByLabelText('닉네임')).toBeVisible();
      expect(document.documentElement.scrollHeight).toBeLessThanOrEqual(height);
    }
  );
});

describe('작은 휴대폰 화면의 2차 인증 단계', () => {
  beforeEach(() => fakeTurnstile());

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  it.each([
    [360, 640],
    [375, 667]
  ])(
    '%i×%i 화면에서 모임 로그인의 인증 앱 코드와 복구 코드 단계는 오류가 있어도 세로로 넘치지 않는다',
    async (width, height) => {
      await page.viewport(width, height);
      openAt('?flow=l2');

      const meetingSecondFactor: Flow = {
        ...secondFactorFlow('l2', ['totp', 'lookup_secret']),
        oauth2_login_request: challengedFlow('l2').oauth2_login_request
      };

      auth([
        ['/login/flows', [{ status: 200, body: meetingSecondFactor }]],
        ['/submit', [wrongCode('l2', ['totp', 'lookup_secret'], 4000016)]]
      ]);

      const screen = await render(LoginPage);

      await expect.element(screen.getByLabelText('인증 앱 코드')).toBeVisible();
      await document.fonts.ready;
      expect(document.documentElement.scrollHeight).toBeLessThanOrEqual(height);

      await screen.getByRole('button', { name: '복구 코드로 로그인' }).click();
      await screen.getByLabelText('복구 코드').fill('wrongcode');
      await screen.getByRole('button', { name: '로그인' }).click();
      await expect
        .element(screen.getByRole('alert'))
        .toHaveTextContent('복구 코드가 올바르지 않습니다');
      expect(document.documentElement.scrollHeight).toBeLessThanOrEqual(height);
    }
  );
});

// 요소의 가운데와 네 변 안쪽을 눌렀을 때 그 요소(나 그 안의 요소)가 받는지. 화면 가운데로 스크롤한 뒤 확인한다.
// 둥근 모서리 밖은 요소가 받지 않으므로 모서리는 보지 않는다
function uncovered(element: Element): boolean {
  element.scrollIntoView({ block: 'center' });
  const box = element.getBoundingClientRect();
  const [x, y] = [box.left + box.width / 2, box.top + box.height / 2];

  const points = [
    [x, y],
    [box.left + 6, y],
    [box.right - 6, y],
    [x, box.top + 2],
    [x, box.bottom - 2]
  ];

  return points.every(([x, y]) => {
    const hit = document.elementFromPoint(x, y);

    return !!hit && (element === hit || element.contains(hit));
  });
}

describe('휴대폰 화면의 주소로 된 클라이언트 승인', () => {
  it.each([
    [360, 640],
    [390, 844]
  ])(
    '%i×%i 화면에서 확인할 점이 모두 있어도 가로로 넘치지 않고, 글자와 스위치, 버튼이 다른 요소에 가리지 않는다',
    async (width, height) => {
      await page.viewport(width, height);

      const { screen } = await openUrlClient(
        urlClient({
          declared_name: 'Weekly Planner Assistant for Study Groups',
          client_id_host: 'planner-assistant.tools.example.net',
          loopback_redirect: true,
          redirect_host: 'localhost',
          new_domain: 'yes'
        })
      );

      await document.fonts.ready;
      expect(document.documentElement.scrollWidth).toBeLessThanOrEqual(width);

      const targets = [
        screen.getByRole('heading', { level: 1 }).element(),
        ...screen.container.querySelectorAll('li, p, dt, dd, label'),
        screen.getByRole('switch', writeSwitch).element(),
        screen.getByRole('button', { name: '계속하기' }).element(),
        screen.getByRole('button', { name: '취소' }).element()
      ];

      for (const target of targets) {
        expect(uncovered(target), target.textContent ?? target.tagName).toBe(true);
      }
    }
  );
});

describe('휴대폰 화면의 로그아웃 승인', () => {
  afterEach(() => chooseLocale('ko'));

  it.each([
    ['ko', 360, 640],
    ['en', 360, 640],
    ['ko', 390, 844],
    ['en', 390, 844]
  ] as const)(
    '%s 언어의 %i×%i 화면에서 긴 이름의 앱이 있어도 가로로 넘치지 않고, 글자와 버튼이 다른 요소에 가리지 않는다',
    async (locale, width, height) => {
      await page.viewport(width, height);
      chooseLocale(locale);

      const { screen } = await openLogout({
        status: 200,
        // SAFETY: 로그아웃 요청의 client_id_metadata에는 아래 세 필드만 온다
        body: {
          client_id: 'https://planner-assistant.tools.example.net/client.json',
          client_name: '',
          client_id_metadata: {
            trusted: false,
            client_id_host: 'weekly-planner-assistant-for-study-groups.tools.example.net',
            declared_name: 'Weekly Planner Assistant for Study Groups'
          }
        } as AuthBody
      });

      await expect.element(screen.getByRole('note')).toBeVisible();
      await document.fonts.ready;
      expect(document.documentElement.scrollWidth).toBeLessThanOrEqual(width);

      const targets = [
        screen.getByRole('heading', { level: 1 }).element(),
        ...screen.container.querySelectorAll('p'),
        ...screen.getByRole('button').elements()
      ];

      for (const target of targets) {
        expect(uncovered(target), target.textContent ?? target.tagName).toBe(true);
      }
    }
  );
});

describe('휴대폰 화면의 연결된 앱', () => {
  it.each([
    [360, 640],
    [390, 844]
  ])(
    '%i×%i 화면에서 긴 이름의 앱이 있어도 가로로 넘치지 않고, 글자와 버튼, 끊기 확인이 다른 요소에 가리지 않는다',
    async (width, height) => {
      await page.viewport(width, height);

      const longTool: Approval = {
        ...unverifiedApp,
        client_id_metadata: {
          ...unverifiedApp.client_id_metadata!,
          client_id_host: 'weekly-planner-assistant-for-study-groups.tools.example.net',
          declared_name: 'Weekly Planner Assistant for Study Groups and Teams International Edition'
        }
      };

      const { screen } = await openConnectedApps([
        { ...toolApp, client_name: 'WeeklyPlannerForStudyGroupsAndTeamsInternationalEdition' },
        longTool,
        partnerApp
      ]);

      await appItem('weekly-planner-assistant-for-study-groups.tools.example.net')
        .getByRole('button', { name: '연결 끊기' })
        .click();
      await document.fonts.ready;
      expect(document.documentElement.scrollWidth).toBeLessThanOrEqual(width);

      const targets = [
        screen.getByRole('heading', { level: 1 }).element(),
        ...screen.container.querySelectorAll('h2, li li, li > p, li [role=group] p'),
        ...screen.getByRole('button').elements()
      ];

      for (const target of targets) {
        expect(uncovered(target), target.textContent ?? target.tagName).toBe(true);
      }
    }
  );
});

describe('메일 링크로 인증한 뒤 앱 로그인', () => {
  it('같은 탭의 앱 요청이 있으면 flow만 있는 메일 링크에서도 원래 인가 요청을 잇는다', async () => {
    sessionStorage.setItem('momeet.oauth_pending', 'pending');
    accountLoginChallenge('ch-mail');
    openAt('?flow=v-mail');
    auth([
      ['/verification/flows', [{ status: 200, body: flow('v-mail', [], 'passed_challenge') }]]
    ]);
    const screen = await render(VerificationPage);
    await expect
      .element(screen.getByRole('link', { name: '로그인', exact: true }))
      .toHaveAttribute('href', '/account/login?login_challenge=ch-mail');
  });
  it('다른 탭에서 인증했으면 앱의 OAuth 시작점으로 가는 로그인 링크를 보인다', async () => {
    openAt('?flow=v-mail');
    auth([
      ['/verification/flows', [{ status: 200, body: flow('v-mail', [], 'passed_challenge') }]]
    ]);
    const screen = await render(VerificationPage);
    await expect
      .element(screen.getByRole('link', { name: '로그인', exact: true }))
      .toHaveAttribute('href', '/#/login');
  });
});

// 일곱 계정 화면과 그 화면을 여는 주소. auth에 연결되지 않아도 틀은 그대로 그린다
const accountPages = [
  ['로그인', LoginPage, '?login_challenge=ch-1'],
  ['회원가입', RegistrationPage, ''],
  ['이메일 인증', VerificationPage, ''],
  ['비밀번호 재설정', RecoveryPage, ''],
  ['비밀번호 변경', SettingsPage, '?flow=s1'],
  ['클라이언트 승인', ConsentPage, '?consent_challenge=cc-1'],
  ['인증 오류', ErrorPage, '?id=e-1']
] as const;

describe('계정 화면의 서비스 이름', () => {
  it.each(accountPages)(
    '%s 화면을 열면 맨 위에 mo.momeet과 모모밋이 첫 화면 링크로 보이고 창 제목은 모모밋으로 끝난다',
    async (_, Page, search) => {
      auth([]);
      openAt(search);
      const screen = await render(Page);

      const brand = screen.getByRole('link', { name: 'mo.momeet 모모밋' });

      await expect.element(brand).toHaveAttribute('href', '/');
      await expect.element(brand).toHaveAttribute('data-sveltekit-reload');
      // 배지는 글자 옆의 꾸밈이라 이름에 더하지 않는다
      expect(brand.element().querySelector('img')?.getAttribute('alt')).toBe('');
      await vi.waitFor(() => expect(document.title).toMatch(/ \| 모모밋$/));
    }
  );

  it('영어로 바꾸면 한글 이름 없이 mo.momeet만 보이고 창 제목도 mo.momeet으로 끝난다', async () => {
    auth([]);
    openAt('');
    chooseLocale('en');
    const screen = await render(RegistrationPage);

    await expect
      .element(screen.getByRole('link', { name: 'mo.momeet', exact: true }))
      .toBeVisible();
    await vi.waitFor(() => expect(document.title).toBe('Sign up | mo.momeet'));
    chooseLocale('ko');
  });
});

const trustLink = { name: '내 정보는 어떻게 지키나요?' };

describe('약관과 보호 조치 안내 링크', () => {
  it.each(accountPages)(
    '%s 화면의 맨 아래에 이용약관과 개인정보처리방침이 새 탭 링크로 있다',
    async (_, Page, search) => {
      auth([]);
      openAt(search);
      const screen = await render(Page);

      for (const [name, href] of [
        ['이용약관', '/terms'],
        ['개인정보처리방침', '/privacy']
      ]) {
        const link = screen.getByRole('link', { name });

        await expect.element(link).toHaveAttribute('href', href);
        await expect.element(link).toHaveAttribute('target', '_blank');
        await expect.element(link).toHaveAttribute('rel', 'noopener');
      }

      const links = [...screen.container.querySelectorAll('a')];

      expect(links.at(-1)?.getAttribute('href')).toBe('/privacy');
    }
  );

  it('로그인 화면에는 회원가입 링크 아래에 보호 조치 안내가 새 탭 링크로 있다', async () => {
    auth([['/login/browser', [{ status: 200, body: flow('l1') }]]]);
    openAt('?login_challenge=ch-1');
    const screen = await render(LoginPage);

    const trust = screen.getByRole('link', trustLink);

    await expect.element(trust).toHaveAttribute('href', '/trust');
    await expect.element(trust).toHaveAttribute('target', '_blank');
    await expect.element(trust).toHaveAttribute('rel', 'noopener');

    const hrefs = [...screen.container.querySelectorAll('a')].map((a) => a.getAttribute('href'));

    expect(hrefs.indexOf('/trust')).toBeGreaterThan(
      hrefs.findIndex((href) => href?.startsWith('/account/registration'))
    );
  });

  it('회원가입 화면에는 보호 조치 안내가 있다', async () => {
    auth([['/registration/browser', [{ status: 200, body: flow('r1') }]]]);
    const screen = await render(RegistrationPage);

    await expect.element(screen.getByLabelText('이메일')).toBeVisible();
    await expect.element(screen.getByRole('link', trustLink)).toHaveAttribute('href', '/trust');
  });

  it('게스트로 참여하는 폼에도 보호 조치 안내가 있다', async () => {
    openAt('?login_challenge=ch-1');
    fakeTurnstile();
    const { screen } = await openGuestForm([]);

    await expect.element(screen.getByLabelText('닉네임')).toBeVisible();
    await expect.element(screen.getByRole('link', trustLink)).toHaveAttribute('href', '/trust');
    Reflect.deleteProperty(window, 'turnstile');
  });

  it('로그인 화면의 인가 요청이 만료되었으면 다시 로그인 버튼만 두고 보호 조치 안내는 두지 않는다', async () => {
    auth([
      ['/login/browser', [{ status: 410, body: { error: { id: 'self_service_flow_expired' } } }]]
    ]);
    openAt('?login_challenge=ch-old');
    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('link', { name: '다시 로그인' })).toBeVisible();
    await expect.element(screen.getByRole('link', trustLink)).not.toBeInTheDocument();
  });

  it('클라이언트 승인 화면에는 보호 조치 안내를 두지 않는다', async () => {
    auth([
      [
        '/consent/request',
        [
          {
            status: 200,
            body: { client_id: 'c1', client_name: '스터디 플래너', requested_scope: [] }
          }
        ]
      ]
    ]);
    openAt('?consent_challenge=cc-1');
    const screen = await render(ConsentPage);

    await expect.element(screen.getByRole('button', { name: '계속하기' })).toBeEnabled();
    await expect.element(screen.getByRole('link', trustLink)).not.toBeInTheDocument();
  });

  it('인증 오류 화면에는 보호 조치 안내를 두지 않는다', async () => {
    auth([['/errors', [{ status: 404, body: {} }]]]);
    openAt('?id=gone');
    const screen = await render(ErrorPage);

    await expect.element(screen.getByRole('link', { name: '로그인 화면으로' })).toBeVisible();
    await expect.element(screen.getByRole('link', trustLink)).not.toBeInTheDocument();
  });

  it('비밀번호를 바꾼 뒤의 화면에는 보호 조치 안내를 두지 않는다', async () => {
    const settings = { ...flow('s1'), identity: { traits: { email: 'haneul@example.com' } } };

    auth([
      ['/settings/flows', [{ status: 200, body: settings }]],
      ['/submit', [{ status: 200, body: { ...settings, state: 'success' } }]]
    ]);
    openAt('?flow=s1');
    const screen = await render(SettingsPage);

    await screen.getByLabelText('새 비밀번호', { exact: true }).fill('momeet-2027');
    await screen.getByLabelText('새 비밀번호 확인').fill('momeet-2027');
    await screen.getByRole('button', { name: '비밀번호 변경' }).click();

    await expect.element(screen.getByRole('link', { name: '로그인' })).toBeVisible();
    await expect.element(screen.getByRole('link', trustLink)).not.toBeInTheDocument();
  });
});

describe('Kratos가 보낸 모르는 메시지', () => {
  beforeEach(() => openAt('?login_challenge=ch-1'));

  it('모르는 안내 메시지만 온 로그인 화면에는 알림 상자가 없다', async () => {
    const informed = flow('l1');

    informed.ui.messages = [{ id: 9999999, text: 'Something new happened', type: 'info' }];
    auth([['/login/browser', [{ status: 200, body: informed }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    await expect.element(screen.getByRole('alert')).not.toBeInTheDocument();
    expect(screen.container.textContent).not.toContain('Something new happened');
  });

  it('로그인 제출에 모르는 오류가 여럿 오면 일반 오류 문구를 한 번만 알린다', async () => {
    const rejected = flow('l1');

    rejected.ui.messages = [
      { id: 9999998, text: 'Something broke', type: 'error' },
      { id: 9999999, text: 'Something else broke', type: 'error' }
    ];
    auth([
      ['/login/browser', [{ status: 200, body: flow('l1') }]],
      ['/submit', [{ status: 400, body: rejected }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    const alert = screen.getByRole('alert');

    // 알림 상자 안의 글자는 일반 오류 문구 하나뿐이다
    await vi.waitFor(() =>
      expect(alert.element().textContent?.trim()).toBe(
        '오류가 발생했습니다. 잠시 후 다시 시도해주세요'
      )
    );
  });
});

describe('이 브라우저에 남은 로그인 세션', () => {
  const self = `${AUTH_PUBLIC_URL}/identity/self-service`;

  const ended: Array<[string, Answer[]]> = [
    ['/logout/browser', [{ status: 200, body: { logout_url: `${self}/logout?token=t` } }]],
    ['/logout?token=t', [{ status: 204, body: {} }]]
  ];

  // 남은 세션의 계정을 다시 확인하는 플로우. 그 계정의 식별자가 숨은 칸에 들어 있다
  function leftover(base: Flow): Flow {
    base.ui.nodes.push({
      attributes: { name: 'identifier', value: 'other@example.com' },
      messages: []
    });

    return { ...base, refresh: true };
  }

  // 보낸 요청의 메서드와 주소(쿼리 없이)
  function paths(sent: Sent[]) {
    return sent.map((s) => `${s.method} ${s.url.split('?')[0]}`);
  }

  const loginBrowser = `GET ${self}/login/browser`;

  beforeEach(() => {
    openAt('?login_challenge=ch-1');
    fakeTurnstile();
  });

  afterEach(() => {
    Reflect.deleteProperty(window, 'turnstile');
  });

  it('로그인 화면을 열 때 남은 세션이 있으면 그 세션을 한 번 끝내고 새 플로우로 로그인 폼을 보인다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: leftover(challengedFlow('l1', 'x=1')) },
          { status: 200, body: challengedFlow('l2', 'x=1') }
        ]
      ],
      ...ended,
      ['/submit', [{ status: 400, body: challengedFlow('l2', 'x=1') }]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByLabelText('이메일').fill('haneul@example.com');
    await screen.getByLabelText('비밀번호', { exact: true }).fill('momeet-2026');
    await screen.getByRole('button', { name: '로그인' }).click();

    await vi.waitFor(() => expect(sent.some((s) => s.method === 'POST')).toBe(true));
    expect(paths(sent)).toEqual([
      loginBrowser,
      `GET ${self}/logout/browser`,
      `GET ${self}/logout`,
      loginBrowser,
      `POST ${self}/submit`
    ]);
    expect(sent[3].url).toContain('login_challenge=ch-1');
    expect(JSON.parse(sent[4].body)).toMatchObject({
      identifier: 'haneul@example.com',
      csrf_token: 'csrf-l2'
    });
  });

  it('남은 세션을 끝내는 동안은 기다리는 표시만 두고 남은 계정의 폼을 그리지 않는다', async () => {
    let finish: (answer: { status: number; body: AuthBody }) => void = () => {};

    const logoutPending = new Promise<{ status: number; body: AuthBody }>(
      (resolve) => (finish = resolve)
    );

    auth([
      [
        '/login/browser',
        [
          { status: 200, body: leftover(challengedFlow('l1', 'x=1')) },
          { status: 200, body: challengedFlow('l2', 'x=1') }
        ]
      ],
      ['/logout/browser', [logoutPending]]
    ]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('status')).toBeInTheDocument();
    expect(screen.container.querySelectorAll('input, form, h1')).toHaveLength(0);
    finish({ status: 401, body: {} });
    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
  });

  it('남은 세션이 없으면 세션을 끝내는 요청 없이 로그인 폼을 보인다', async () => {
    const sent = auth([['/login/browser', [{ status: 200, body: challengedFlow('l1', 'x=1') }]]]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(paths(sent)).toEqual([loginBrowser]);
  });

  it('세션이 이미 끝나 있으면 새 플로우를 만들어 로그인 폼을 보인다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: leftover(challengedFlow('l1', 'x=1')) },
          { status: 200, body: challengedFlow('l2', 'x=1') }
        ]
      ],
      ['/logout/browser', [{ status: 401, body: { error: { id: 'session_inactive' } } }]]
    ]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(paths(sent)).toEqual([loginBrowser, `GET ${self}/logout/browser`, loginBrowser]);
  });

  for (const [label, answer] of [
    ['연결할 수 없어도', null],
    ['서버가 실패해도', { status: 500, body: {} }]
  ] as const) {
    it(`남은 세션을 끝내는 요청이 ${label} 받은 플로우로 로그인 폼을 보인다`, async () => {
      const sent = auth([
        ['/login/browser', [{ status: 200, body: leftover(challengedFlow('l1', 'x=1')) }]],
        ['/logout/browser', answer ? [answer] : []]
      ]);

      const screen = await render(LoginPage);

      await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
      expect(paths(sent)).toEqual([loginBrowser, `GET ${self}/logout/browser`]);
    });
  }

  it('모임 로그인을 열 때 남은 세션이 있으면 그 세션을 끝내고 참여 방법부터 보인다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: leftover(meetingFlow('l1')) },
          { status: 200, body: meetingFlow('l2', [googleNode]) }
        ]
      ],
      ...ended
    ]);

    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('heading', { name: '모임 참여' })).toBeVisible();
    await expect
      .element(screen.getByRole('button', { name: 'Google 계정으로 계속하기' }))
      .toBeVisible();
    expect(screen.container.querySelectorAll('input')).toHaveLength(0);
    expect(paths(sent)).toEqual([
      loginBrowser,
      `GET ${self}/logout/browser`,
      `GET ${self}/logout`,
      loginBrowser
    ]);
  });

  it('게스트 세션이 남은 모임 로그인에서 게스트로 참여하면 새 플로우로 로그인 제출을 보낸다', async () => {
    const sent = auth([
      [
        '/login/browser',
        [
          { status: 200, body: leftover(meetingFlow('l1')) },
          { status: 200, body: meetingFlow('l2') }
        ]
      ],
      ...ended,
      [guestLookup, [{ status: 200, body: { handle: 'g1@guest.invalid' } }]],
      ['/submit', [googleRedirect()]]
    ]);

    const screen = await render(LoginPage);

    await screen.getByRole('button', { name: '게스트로 참여' }).click();
    await screen.getByLabelText('닉네임').fill('민수');
    await screen.getByLabelText('비밀번호', { exact: true }).click();
    await screen.getByLabelText('비밀번호', { exact: true }).fill('1234');
    await screen.getByRole('button', { name: /^(들어가기|참여하기)$/ }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));

    const submit = sent.find((s) => s.url.includes('/submit'));

    expect(submit?.url).toBe(`${self}/submit?flow=l2`);
    expect(JSON.parse(submit?.body ?? '{}')).toMatchObject({
      identifier: 'g1@guest.invalid',
      csrf_token: 'csrf-l2'
    });
  });

  it('인가 요청 없이 연 로그인 플로우는 남은 세션의 플로우여도 세션을 끝내지 않는다', async () => {
    const sent = auth([['/login/flows', [{ status: 200, body: leftover(flow('l9')) }]]]);

    openAt('?flow=l9');
    const screen = await render(LoginPage);

    await expect.element(screen.getByRole('button', { name: '로그인' })).toBeEnabled();
    expect(paths(sent)).toEqual([`GET ${self}/login/flows`]);
  });

  it('회원가입 화면에서 Google을 누를 때 남은 세션이 있으면 그 세션을 끝내고 새 로그인 플로우로 Google을 시작한다', async () => {
    const sent = auth([
      ['/registration/browser', [{ status: 200, body: flow('r1', [googleNode]) }]],
      [
        '/login/browser',
        [
          { status: 200, body: leftover(challengedFlow('l1', 'x=1')) },
          { status: 200, body: { ...challengedFlow('l2', 'x=1') } }
        ]
      ],
      ...ended,
      ['/submit', [googleRedirect()]]
    ]);

    const screen = await render(RegistrationPage);

    await screen.getByRole('button', { name: 'Google 계정으로 계속하기' }).click();

    await vi.waitFor(() => expect(location.hash).toBe('#accounts.google.com'));
    expect(sent.find((s) => s.method === 'POST')?.url).toBe(`${self}/submit?flow=l2`);
    expect(paths(sent)).toContain(`GET ${self}/logout/browser`);
  });

  it('비밀번호 변경 화면은 이 브라우저의 세션을 끝내지 않는다', async () => {
    const settings = { ...flow('s1'), identity: { traits: { email: 'haneul@example.com' } } };
    const sent = auth([['/settings/flows', [{ status: 200, body: settings }]]]);

    openAt('?flow=s1');
    const screen = await render(SettingsPage);

    await expect.element(screen.getByLabelText('새 비밀번호', { exact: true })).toBeVisible();
    expect(sent.some((s) => s.url.includes('/logout'))).toBe(false);
  });

  it('비밀번호 재설정 화면은 열 때 이 브라우저의 세션을 끝내지 않는다', async () => {
    localStorage.setItem('FlutterSecureStorage.momeet.oauth_tokens', 'sealed');

    const sent = auth([
      [
        '/recovery/browser',
        [{ status: 400, body: { error: { id: 'session_already_available' } } }]
      ],
      [
        '/sessions/whoami',
        [{ status: 200, body: { identity: { traits: { email: 'haneul@example.com' } } } }]
      ]
    ]);

    const screen = await render(RecoveryPage);

    await expect
      .element(
        screen.getByText(/^haneul@example\.com\s+이 주소로 비밀번호 변경 코드를 보냅니다\.$/)
      )
      .toBeVisible();
    expect(sent.some((s) => s.url.includes('/logout'))).toBe(false);
  });
});
