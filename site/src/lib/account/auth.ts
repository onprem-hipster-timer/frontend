// 계정 화면이 auth(Kratos, 클라이언트 승인 서비스)와 주고받는 요청. 쿠키를 함께 보내고, 토큰은 다루지 않는다.
// 요구 사항은 auth 저장소의 docs/integrate/screens/common.md에 있다
import { AUTH_PUBLIC_URL } from '$app/env/public';
import { accountLinkMessage } from './outcome';

const selfService = `${AUTH_PUBLIC_URL}/identity/self-service`;

export type UiText = {
  id: number;
  text: string;
  type: string;
  // 문구에 들어간 값. 인증 앱의 키(secret), 복구 코드 목록(secrets) 등
  context?: { secret?: string; secrets?: UiText[] };
};

// 입력 칸(input)은 name과 value, 그림(img)은 id와 src, 글(text)은 id와 text를 갖는다
export type UiNode = {
  type?: string;
  group?: string;
  attributes: { name?: string; value?: string; id?: string; src?: string; text?: UiText };
  messages: UiText[];
};

export type Flow = {
  id: string;
  // Hydra의 인가 요청. 로그인 플로우를 login_challenge로 만들었을 때만 있다
  oauth2_login_request?: { request_url?: string; client?: { owner?: string } };
  state?: string;
  // 로그인 플로우가 요구하는 인증 수준. 2차 인증을 받는 플로우면 aal2
  requested_aal?: string;
  // 플로우를 마치면 돌아갈 주소. Kratos가 allowed_return_urls로 검사한 값이다
  return_to?: string;
  ui: { action: string; messages?: UiText[]; nodes: UiNode[] };
  identity?: { traits?: { email?: string } };
  // 로그인 화면이 아닌 곳(Google 로그인 등)에서 Kratos가 보낸 플로우에도 인가 요청의 login_challenge가 남는다
  oauth2_login_challenge?: string;
  // 이 플로우에 마지막으로 제출한 로그인 방법(password, oidc 등). 새 플로우면 없다
  active?: string;
  // 이 브라우저에 남은 세션의 계정을 다시 확인하는 로그인 플로우다
  refresh?: boolean;
};

type ContinueWith = { action: string; flow?: { id: string }; redirect_browser_to?: string };

// auth가 돌려주는 JSON 중 화면이 읽는 필드. 응답마다 일부만 온다
export type AuthBody = Partial<Flow> & {
  error?: {
    id?: string;
    code?: number;
    message?: string;
    reason?: string;
    details?: { continue_with?: ContinueWith[] };
  };
  redirect_browser_to?: string;
  redirect_to?: string;
  logout_url?: string;
  session?: { id: string };
  continue_with?: ContinueWith[];
  client_id?: string;
  client_name?: string;
  requested_scope?: string[];
  client_id_metadata?: ClientIdMetadata;
  approvals?: Approval[];
};

// client_id가 https 주소인 클라이언트의 인가 요청에만 오는 값. trusted가 false이면 client_name은 빈 문자열이다
export type ClientIdMetadata = {
  // 클라이언트 이름(client_name)을 보여 주는 클라이언트인지
  trusted: boolean;
  client_id_host: string;
  // 클라이언트가 스스로 정한 이름. 없으면 빈 문자열
  declared_name: string;
  // 로그인 결과를 받을 redirect_uri의 호스트
  redirect_host: string;
  loopback_redirect: boolean;
  new_domain: 'yes' | 'no' | 'unknown';
  read_requested: boolean;
  write_requested: boolean;
  // 사용자가 하나씩 켜야 주는 scope. 없으면 요청하지 않은 것이다
  opt_in_requested?: string[];
};

// 사용자가 승인한 클라이언트 하나(GET /consent/approvals). 마지막으로 승인한 것이 앞에 온다
export type Approval = {
  client_id: string;
  // client_id_metadata의 trusted가 false이면 빈 문자열이다
  client_name: string;
  granted_scope: string[];
  // 마지막으로 승인한 시각(RFC 3339)
  handled_at: string;
  // client_id가 https 주소인 클라이언트에만 있다
  client_id_metadata?: Pick<ClientIdMetadata, 'trusted' | 'client_id_host' | 'declared_name'> & {
    read_granted: boolean;
    write_granted: boolean;
    // 사용자가 켜서 준 scope. 없으면 준 것이 없다
    opt_in_granted?: string[];
  };
};

// status 0은 연결하지 못한 것이다
export type AuthResponse = { status: number; body: AuthBody; retryAfter: string | null };

export type SubmitValues = {
  method: 'password' | 'code' | 'oidc' | 'totp' | 'lookup_secret';
  provider?: string;
  identifier?: string;
  password?: string;
  traits?: { email: string };
  email?: string;
  code?: string;
  totp_code?: string;
  totp_unlink?: boolean;
  lookup_secret?: string;
  lookup_secret_regenerate?: boolean;
  lookup_secret_confirm?: boolean;
  lookup_secret_disable?: boolean;
  csrf_token?: string;
};

export type FlowName = 'login' | 'registration' | 'recovery' | 'verification' | 'settings';

export type Screen = FlowName | 'consent' | 'error' | 'two-factor';

// 게스트 단계의 요청(backend의 이름 찾기·생성, 게스트 로그인 제출)과 2차 인증 제출에 Cloudflare Turnstile 토큰을 싣는 헤더.
// 토큰은 한 번만 쓸 수 있다
export function turnstileHeader(token: string) {
  return { 'X-Turnstile-Token': token };
}

// auth에 JSON으로 요청한다. 연결하지 못하면 status 0을 돌려준다
export async function call(
  fetcher: typeof fetch,
  url: string,
  body?:
    | SubmitValues
    | { consent_challenge: string; accept: boolean; write?: boolean; opt_in?: string[] }
    | { logout_challenge: string; accept: boolean }
    | { client_id: string },
  turnstileToken?: string,
  method = body ? 'POST' : 'GET'
): Promise<AuthResponse> {
  let response: Response;

  try {
    response = await fetcher(url, {
      method,
      credentials: 'include',
      headers: {
        Accept: 'application/json',
        ...(body && { 'Content-Type': 'application/json' }),
        ...(turnstileToken && turnstileHeader(turnstileToken))
      },
      body: body && JSON.stringify(body)
    });
  } catch {
    return { status: 0, body: {}, retryAfter: null };
  }

  // SAFETY: auth의 JSON 응답이다. 화면은 필드마다 있는지 확인하고 읽는다
  const json = (await response.json().catch(() => ({}))) as AuthBody;

  return { status: response.status, body: json, retryAfter: response.headers.get('Retry-After') };
}

// id가 있으면 그 플로우를 읽고, 없거나 읽지 못하면 params로 새로 만든다
export async function loadFlow(
  fetcher: typeof fetch,
  name: FlowName,
  id: string | null,
  params: Record<string, string | null> = {}
): Promise<AuthResponse> {
  if (id) {
    const res = await getFlow(fetcher, name, id);

    if (res.status === 200) return res;
  }

  return call(fetcher, browserFlowUrl(name, params));
}

// 브라우저 플로우를 만드는 주소. 브라우저가 이 주소로 가면 Kratos가 플로우를 만들고 화면 주소에 flow를 붙여 보낸다
export function browserFlowUrl(name: FlowName, params: Record<string, string | null> = {}): string {
  return `${selfService}/${name}/browser${query(params)}`;
}

export function getFlow(fetcher: typeof fetch, name: FlowName, id: string): Promise<AuthResponse> {
  return call(fetcher, `${selfService}/${name}/flows?id=${encodeURIComponent(id)}`);
}

// 플로우의 ui.action에 값과 그 플로우의 csrf_token을 보낸다. 게스트 로그인 제출과 2차 인증 제출만 turnstileToken을 싣는다
export function submitFlow(
  fetcher: typeof fetch,
  flow: Flow,
  values: SubmitValues,
  turnstileToken?: string
): Promise<AuthResponse> {
  const csrf = nodeValue(flow, 'csrf_token');

  return call(fetcher, flow.ui.action, { ...values, csrf_token: csrf }, turnstileToken);
}

// 플로우가 Google 로그인을 제공하는지. auth의 Kratos가 Google을 켰을 때만 oidc 버튼 node가 있다
export function offersGoogle(flow: Flow): boolean {
  return flow.ui.nodes.some(
    (node) =>
      node.group === 'oidc' &&
      node.attributes.name === 'provider' &&
      node.attributes.value === 'google'
  );
}

// Google 계정을 연결할 기존 계정의 이메일. 연결을 요청한 로그인 플로우가 아니면 null
export function accountLinkEmail(flow: Flow): string | null {
  if (!flow.ui.messages?.some((message) => message.id === accountLinkMessage)) return null;

  return nodeValue(flow, 'identifier') || null;
}

export function nodeValue(flow: Flow, name: string): string {
  return flow.ui.nodes.find((node) => node.attributes.name === name)?.attributes.value ?? '';
}

// 이름이 name인 입력 칸이나 버튼이 플로우에 있는지
export function hasNode(flow: Flow, name: string): boolean {
  return flow.ui.nodes.some((node) => node.attributes.name === name);
}

// id로 찾은 그림(img)이나 글(text) node의 속성
export function nodeById(flow: Flow, id: string): UiNode['attributes'] | null {
  return flow.ui.nodes.find((node) => node.attributes.id === id)?.attributes ?? null;
}

// 브라우저의 Kratos 세션을 끝낸다
export async function logout(fetcher: typeof fetch): Promise<AuthResponse> {
  const res = await call(fetcher, `${selfService}/logout/browser`);

  if (res.status !== 200 || !res.body.logout_url) return res;

  return call(fetcher, res.body.logout_url);
}

// 이 브라우저의 앱이 로그인되어 있는지. 토큰은 암호화되어 있어 키만 본다(lib/core/auth/oauth/oauth_token_store.dart의 oauthTokensKey).
// 저장소를 쓸 수 없으면 로그인하지 않은 것으로 본다
export function appSignedIn(): boolean {
  try {
    return localStorage.getItem('FlutterSecureStorage.momeet.oauth_tokens') !== null;
  } catch {
    return false;
  }
}

// 브라우저의 Kratos 세션. 세션이 없거나 2차 인증을 마치지 않았으면 Kratos의 오류 응답이다
export function readSession(fetcher: typeof fetch): Promise<AuthResponse> {
  return call(fetcher, `${AUTH_PUBLIC_URL}/identity/sessions/whoami`);
}

// 브라우저 세션 계정의 이메일. 세션을 읽지 못하면 null
export async function sessionEmail(fetcher: typeof fetch): Promise<string | null> {
  const res = await readSession(fetcher);

  return (res.status === 200 && res.body.identity?.traits?.email) || null;
}

export function readConsentRequest(
  fetcher: typeof fetch,
  challenge: string
): Promise<AuthResponse> {
  return call(
    fetcher,
    `${AUTH_PUBLIC_URL}/consent/request?consent_challenge=${encodeURIComponent(challenge)}`
  );
}

// write는 client_id가 https 주소인 클라이언트에 일정, 할 일, 약속을 바꾸는 권한을 줄지다. 다른 클라이언트에는 보내지 않는다.
// optIn은 그 클라이언트가 요청한 opt_in_requested 가운데 사용자가 켠 scope다
export function decideConsent(
  fetcher: typeof fetch,
  challenge: string,
  accept: boolean,
  write?: boolean,
  optIn?: string[]
): Promise<AuthResponse> {
  return call(fetcher, `${AUTH_PUBLIC_URL}/consent`, {
    consent_challenge: challenge,
    accept,
    ...(write !== undefined && { write }),
    ...(optIn !== undefined && { opt_in: optIn })
  });
}

// client_id가 https 주소인 클라이언트가 요청한 로그아웃. client_id_metadata에는 trusted, client_id_host, declared_name만 온다
export function readLogoutRequest(fetcher: typeof fetch, challenge: string): Promise<AuthResponse> {
  return call(
    fetcher,
    `${AUTH_PUBLIC_URL}/consent/logout/request?logout_challenge=${encodeURIComponent(challenge)}`
  );
}

// 로그아웃하면 200과 redirect_to, 로그인을 유지하면 204다
export function decideLogout(
  fetcher: typeof fetch,
  challenge: string,
  accept: boolean
): Promise<AuthResponse> {
  return call(fetcher, `${AUTH_PUBLIC_URL}/consent/logout`, {
    logout_challenge: challenge,
    accept
  });
}

// 세션의 사용자가 승인한 클라이언트 목록(body.approvals)
export function readApprovals(fetcher: typeof fetch): Promise<AuthResponse> {
  return call(fetcher, `${AUTH_PUBLIC_URL}/consent/approvals`);
}

// 세션의 사용자가 clientId에 준 승인을 철회한다. 성공하면 204다
export function withdrawApproval(fetcher: typeof fetch, clientId: string): Promise<AuthResponse> {
  return call(
    fetcher,
    `${AUTH_PUBLIC_URL}/consent/approvals`,
    { client_id: clientId },
    undefined,
    'DELETE'
  );
}

export function readFlowError(fetcher: typeof fetch, id: string): Promise<AuthResponse> {
  return call(fetcher, `${selfService}/errors?id=${encodeURIComponent(id)}`);
}

// 화면 사이에 주소로 넘기는 값은 flow와 login_challenge, 그리고 승인 화면을 잇는 값(extra)뿐이다
export function accountHref(
  screen: Screen,
  flow: string | null | undefined,
  loginChallenge: string | null,
  extra: Record<string, string | null> = {}
): string {
  // 인가 요청이 없으면 앱이 PKCE 로그인을 먼저 시작해야 토큰을 받을 수 있다.
  if (screen === 'login' && !flow && !loginChallenge) return '/#/login';

  return `/account/${screen}${query({ flow: flow ?? null, login_challenge: loginChallenge, ...extra })}`;
}

// auth가 준 주소 중 http, https만 따른다. 상대 주소(이 사이트의 화면)는 현재 주소를 기준으로 푼다
export function safeTarget(url: string, base: string): string | null {
  let target: URL;

  try {
    target = new URL(url, base);
  } catch {
    return null;
  }

  return target.protocol === 'https:' || target.protocol === 'http:' ? target.href : null;
}

// 같은 출처(이 사이트와 같은 곳에 있는 앱)의 주소만 돌아갈 곳으로 쓴다. 아니면 null
export function sameOriginTarget(url: string, base: string): string | null {
  const target = safeTarget(url, base);

  return target && new URL(target).origin === new URL(base).origin ? target : null;
}

export function continueFlowId(
  items: ContinueWith[] | undefined,
  action: 'show_verification_ui' | 'show_settings_ui'
): string | null {
  return items?.find((item) => item.action === action)?.flow?.id ?? null;
}

// 값이 없는 매개변수를 뺀 쿼리 문자열. 하나도 없으면 빈 문자열
function query(params: Record<string, string | null>): string {
  const search = new URLSearchParams(
    Object.entries(params).flatMap(([key, value]) => (value ? [[key, value]] : []))
  ).toString();

  return search ? `?${search}` : '';
}

// 메일의 인증·복구 링크에는 flow만 있다. 같은 탭에서 앱의 OAuth 요청이 진행 중일 때만 그 요청을 잇는다.
// 앱이 콜백을 처리하면 momeet.oauth_pending을 지우므로 끝난 요청은 복원하지 않는다.
export function accountLoginChallenge(
  fromUrl: string | null,
  storage?: Pick<Storage, 'getItem' | 'setItem'>
): string | null {
  const key = 'momeet.account_login_challenge';

  try {
    storage ??= sessionStorage;

    if (fromUrl) {
      storage.setItem(key, fromUrl);
      storage.setItem(`${key}.at`, String(Date.now()));
    } else if (storage.getItem('momeet.oauth_pending')) {
      const saved = storage.getItem(key);
      const age = Date.now() - Number(storage.getItem(`${key}.at`));

      if (saved && age >= 0 && age < 10 * 60 * 1000) return saved;
    }
  } catch {
    // 저장소를 쓸 수 없어도 주소의 challenge로 계속한다. 없으면 로그인 링크가 앱에서 다시 시작한다.
  }

  return fromUrl;
}
