// 화면마다 다른 응답 처리. 공통 처리는 settle(outcome.ts)이 맡는다
import {
  accountHref,
  continueFlowId,
  getFlow,
  loadFlow,
  logout,
  submitFlow,
  type Approval,
  type AuthBody,
  type AuthResponse,
  type ClientIdMetadata,
  type Flow,
  type SubmitValues
} from './auth';
import { errorNotice, settle, type Notice, type Outcome } from './outcome';
import { reauthUrl } from './two-factor';
import { m } from '#lib/paraglide/messages.js';

// 인가 요청(login_challenge)을 잇는 로그인 플로우를 읽거나 만든다. 이 브라우저에 남은 세션이 있으면 Kratos는 그 계정을 다시
// 확인하는 플로우(refresh)를 주므로, 세션을 끝내고 새 플로우를 만들어 어느 계정으로든 로그인하게 한다.
// 세션을 끝내지 못하면 받은 플로우로 계속한다. 2차 인증을 받는 플로우(requested_aal이 aal2)는 세션을 끝내지 않는다.
// 인가 요청을 잇지 않는 화면(비밀번호 변경 등)은 이 함수를 쓰지 않는다
export async function loadOAuthLoginFlow(
  fetcher: typeof fetch,
  id: string | null,
  loginChallenge: string | null
): Promise<AuthResponse> {
  const params = { refresh: 'true', login_challenge: loginChallenge };
  const res = await loadFlow(fetcher, 'login', id, params);
  const challenge = res.body.oauth2_login_challenge ?? loginChallenge;

  if (res.status !== 200 || !res.body.refresh || !challenge) return res;

  // 2차 인증을 받는 플로우는 방금 로그인한 세션을 이어 가는 단계다. 세션을 끝내면 로그인을 처음부터 다시 한다
  if (res.body.requested_aal === 'aal2') return res;

  const ended = await logout(fetcher);

  // 401은 끝낼 세션이 이미 없다는 것이다
  if (ended.status !== 401 && (ended.status < 200 || ended.status >= 300)) return res;

  return loadFlow(fetcher, 'login', null, { ...params, login_challenge: challenge });
}

// 로그인 플로우를 만든 뒤. login_challenge로 만들지 못했고 연결 실패, 요청 제한, 서버 오류가 아니면
// 그 인가 요청은 다시 써도 같으므로(만료되었거나 없는 요청) 로그인을 처음부터 시작해야 한다
export function afterLoginStart(
  res: AuthResponse,
  loginChallenge: string | null
): Outcome | { kind: 'request-expired' } {
  const outcome = settle(res);

  if (!loginChallenge || outcome.kind === 'go' || outcome.kind === 'flow') return outcome;

  if (res.status === 0 || res.status === 429 || res.status >= 500) return outcome;

  return { kind: 'request-expired' };
}

// 로그인 제출 뒤. login_challenge 없이 연 화면은 이어 갈 인가 요청이 없어 로그인했다는 것만 알리고,
// 돌아갈 곳(return_to)이 있는 플로우면 Kratos가 준 그 주소로 간다
export function afterLogin(
  res: AuthResponse,
  loginChallenge: string | null,
  flow: Flow
): Outcome | { kind: 'signed-in' } {
  if (res.body.error?.id === 'session_verified_address_required') {
    // 이메일 인증 전 계정. Kratos가 인증 코드를 다시 보내고 그 인증 플로우를 알려 준다
    const flow = continueFlowId(res.body.error.details?.continue_with, 'show_verification_ui');

    return { kind: 'go', url: accountHref('verification', flow, loginChallenge) };
  }

  if (res.status === 200 && res.body.session) {
    const back =
      flow.return_to &&
      res.body.continue_with?.find((item) => item.action === 'redirect_browser_to')
        ?.redirect_browser_to;

    return back ? { kind: 'go', url: back, replace: true } : { kind: 'signed-in' };
  }

  return signedInGo(settle(res));
}

// 로그인을 마치고 auth가 준 주소로 갈 때는 쓴 로그인 화면을 방문 기록에 남기지 않는다
export function signedInGo(outcome: Outcome): Outcome {
  return outcome.kind === 'go' ? { ...outcome, replace: true } : outcome;
}

// 회원 가입 제출 뒤. 가입하면 로그인되지 않고 이메일 인증으로 간다
export function afterRegistration(res: AuthResponse, loginChallenge: string | null): Outcome {
  const flow = res.status === 200 && continueFlowId(res.body.continue_with, 'show_verification_ui');

  if (flow) return { kind: 'go', url: accountHref('verification', flow, loginChallenge) };

  return settle(res);
}

// 계정 복구 제출 뒤. 코드를 확인하면 비밀번호를 바꿀 설정 플로우로 간다
export function afterRecovery(res: AuthResponse, loginChallenge: string | null): Outcome {
  const flow = res.status === 200 && continueFlowId(res.body.continue_with, 'show_settings_ui');

  if (flow) return { kind: 'go', url: accountHref('settings', flow, loginChallenge) };

  return settle(res);
}

// 브라우저에 세션이 있을 때의 코드 요청. 세션을 끝내고 새 계정 복구 플로우를 만들어 email을 낸다.
// 세션을 끝내지 못했거나 플로우를 만들지 못하면 그 응답을 돌려준다
export async function recoverSignedIn(fetcher: typeof fetch, email: string): Promise<AuthResponse> {
  const ended = await logout(fetcher);

  // 401은 끝낼 세션이 이미 없다는 것이다
  if (ended.status !== 401 && (ended.status < 200 || ended.status >= 300)) return ended;

  const created = await loadFlow(fetcher, 'recovery', null);
  const { id, ui } = created.body;

  if (created.status !== 200 || !id || !ui) return created;

  return submitFlow(fetcher, { ...created.body, id, ui }, { method: 'code', email });
}

// 설정 플로우를 읽거나 제출한 뒤. 계정 복구로 만든 세션이 없으면 계정 복구로 가게 한다.
// Kratos가 2차 인증이나 다시 로그인을 요구하면 Kratos가 준 로그인 주소로 가고, 마치면 이 화면(here)으로 돌아온다
export function afterSettings(
  res: AuthResponse,
  here: string
): Outcome | { kind: 'recover'; notice: Notice } {
  const id = res.body.error?.id;

  if (id === 'session_inactive' || id === 'settings_require_email_recovery') {
    return { kind: 'recover', notice: errorNotice(res) };
  }

  const reauth = reauthUrl(res, here);

  if (reauth) return { kind: 'go', url: reauth };

  return settle(res);
}

// 이메일 인증 제출. 이메일 인증 전 로그인에서 연 플로우는 코드가 맞아도 404가 오므로 플로우를 다시 읽는다
export async function submitVerification(
  fetcher: typeof fetch,
  flow: Flow,
  values: SubmitValues
): Promise<AuthResponse> {
  const res = await submitFlow(fetcher, flow, values);

  return res.status === 404 ? getFlow(fetcher, 'verification', flow.id) : res;
}

// 클라이언트 승인 화면과 연결된 앱 화면이 클라이언트를 부르는 이름. client_id가 https 주소인 클라이언트는 auth가 이름을 보여 주라고 한
// 때만 client_name을 쓰고, 아니면 client_id의 호스트로 부른다. 결과를 이 기기의 앱이 받으면 언제나 호스트로 부른다
export function consentClientName(body: AuthBody | Approval): string {
  const meta = body.client_id_metadata;

  if (!meta) return body.client_name || body.client_id || '';

  const loopback = 'loopback_redirect' in meta && meta.loopback_redirect;

  return (meta.trusted && !loopback && body.client_name) || meta.client_id_host;
}

// 클라이언트가 할 수 있는 일 하나. kind는 앞에 둘 아이콘을 정하고, scope는 설명을 정하지 않은 scope로 text가 그 이름이다
export type Grant = {
  kind: 'profile' | 'read' | 'write' | 'stay' | 'visibility' | 'scope';
  text: string;
};

const grantTexts = {
  profile: m.grant_profile,
  read: m.grant_read,
  write: m.grant_write,
  stay: m.grant_stay
};

function grant(kind: keyof typeof grantTexts): Grant {
  return { kind, text: grantTexts[kind]() };
}

// 사용자가 하나씩 켜야 주는 scope(opt_in_requested, opt_in_granted) 하나. description은 클라이언트 승인 화면의 스위치 아래에 보인다
export type OptInGrant = Grant & { scope: string; description: string };

const optInTexts = new Map<string, () => Omit<OptInGrant, 'scope'>>([
  [
    'mcp:visibility',
    () => ({
      kind: 'visibility',
      text: m.grant_visibility(),
      description: m.grant_visibility_description()
    })
  ]
]);

// 설명을 정하지 않은 scope는 이름을 그대로 보인다
export function optInGrant(scope: string): OptInGrant {
  return {
    scope,
    ...(optInTexts.get(scope)?.() ?? { kind: 'scope', text: scope, description: '' })
  };
}

// client_id가 https 주소인 클라이언트가 계속하면 할 수 있는 일. 이 클라이언트의 토큰에는 계정의 이메일 주소와 이름이 들어가지 않는다.
// 일정, 할 일, 약속을 수정하는 권한과 opt_in_requested는 따로 켜야 하므로 넣지 않는다
export function urlClientGrants(meta: ClientIdMetadata, scopes: string[]): Grant[] {
  return [
    ...(meta.read_requested ? [grant('read')] : []),
    ...(scopes.includes('offline_access') ? [grant('stay')] : [])
  ];
}

// 클라이언트 승인 화면에 보일, 계속하면 클라이언트가 할 수 있는 일. 계정의 이메일 주소와 이름은 scope와 상관없이 토큰에 들어간다.
// openid는 제목이 이미 말하므로 넣지 않고, 설명을 정하지 않은 scope는 이름을 그대로 보인다
export function consentGrants(scopes: string[]): Grant[] {
  return [
    grant('profile'),
    ...scopes.flatMap((scope): Grant[] => {
      if (scope === 'openid') return [];

      return [scope === 'offline_access' ? grant('stay') : { kind: 'scope', text: scope }];
    })
  ];
}

// 연결된 앱 화면에 보일, 승인한 클라이언트가 할 수 있는 일. client_id가 https 주소인 클라이언트는 준 권한으로 정하고,
// 다른 클라이언트는 클라이언트 승인 화면과 같은 설명을 쓴다
export function approvalGrants(approval: Approval): Grant[] {
  const meta = approval.client_id_metadata;

  if (!meta) return consentGrants(approval.granted_scope);

  return [
    ...(meta.read_granted ? [grant('read')] : []),
    ...(meta.write_granted ? [grant('write')] : []),
    ...(meta.opt_in_granted ?? []).map((scope): Grant => {
      const { kind, text } = optInGrant(scope);

      return { kind, text };
    }),
    ...(approval.granted_scope.includes('offline_access') ? [grant('stay')] : [])
  ];
}

// 연결된 앱 화면의 앱 하나
export type ConnectedApp = {
  clientId: string;
  // consentClientName으로 정한 이름
  name: string;
  // 이름을 확인하지 않은 주소로 된 클라이언트인지
  unverified: boolean;
  // 확인되지 않은 앱이 스스로 밝힌 이름. 없으면 빈 문자열
  declaredName: string;
  grants: Grant[];
  // 연결한 날. 이 기기의 시간대로 센다
  date: string;
};

export function connectedApp(approval: Approval): ConnectedApp {
  const meta = approval.client_id_metadata;

  return {
    clientId: approval.client_id,
    name: consentClientName(approval),
    unverified: !!meta && !meta.trusted,
    declaredName: (meta && !meta.trusted && meta.declared_name) || '',
    grants: approvalGrants(approval),
    date: new Date(approval.handled_at).toLocaleDateString('ko-KR')
  };
}
