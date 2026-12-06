// 2차 인증(인증 앱의 코드 totp, 복구 코드 lookup_secret). 로그인 화면의 코드 단계와 2차 인증 화면(/account/two-factor)이 쓴다.
// 요구 수준(aal)과 다시 로그인할 때는 Kratos의 판단을 따르고, 화면은 플로우에 있는 칸으로 단계를 고른다
import {
  accountHref,
  browserFlowUrl,
  hasNode,
  nodeById,
  safeTarget,
  type AuthResponse,
  type Flow
} from './auth';
import { TurnstileFailure, type Turnstile } from './turnstile.svelte';

// 로그인 중 2차 인증을 꼭 거쳐야 하는 클라이언트의 owner. 문서 주소를 client_id로 쓰는 클라이언트다
export const secondFactorRequiredOwner = 'client-id-metadata-document';

export type SecondFactorStep = 'totp' | 'lookup_secret' | 'enrol';

// 로그인 플로우가 받는 2차 인증. 2차 인증을 받는 플로우가 아니면 null이다.
// 인증 앱과 복구 코드가 모두 없으면(등록하지 않은 계정) Kratos는 칸 없는 플로우를 주므로 enrol이다
export function secondFactorStep(flow: Flow): SecondFactorStep | null {
  if (flow.requested_aal !== 'aal2') return null;

  if (hasNode(flow, 'totp_code')) return 'totp';

  if (hasNode(flow, 'lookup_secret')) return 'lookup_secret';

  return 'enrol';
}

// 로그인을 이어 갈 클라이언트가 2차 인증을 요구하는지
export function requiresSecondFactor(flow: Flow): boolean {
  return flow.oauth2_login_request?.client?.owner === secondFactorRequiredOwner;
}

// 인가 요청을 2차 인증으로 잇는 주소. refresh=true라 이미 2차 인증을 마친 세션에서도 코드를 새로 받는다
export function secondFactorLoginUrl(loginChallenge: string): string {
  return browserFlowUrl('login', { refresh: 'true', aal: 'aal2', login_challenge: loginChallenge });
}

// 승인 화면이 2차 인증을 받고 돌아왔다는 표시. 승인 화면은 이 표시가 있으면 2차 인증으로 다시 자동으로 보내지 않는다
export const secondFactorMark = 'second_factor';

// 승인 화면(here)이 2차 인증을 받으러 갈 로그인 주소. 마치면 같은 인가 요청의 승인 화면으로 돌아온다
export function approvalSecondFactorUrl(consentChallenge: string, here: string): string {
  const back = new URL(
    accountHref('consent', null, null, {
      consent_challenge: consentChallenge,
      [secondFactorMark]: '1'
    }),
    here
  ).href;

  return browserFlowUrl('login', { refresh: 'true', aal: 'aal2', return_to: back });
}

// 돌아갈 주소(url)가 이 사이트의 승인 화면이면 그 주소, 아니면 null. 2차 인증을 마친 뒤 저절로 돌아가는 곳은 승인 화면뿐이다
export function approvalReturn(url: string, here: string): string | null {
  const target = safeTarget(url, here);

  if (!target) return null;

  const { origin, pathname } = new URL(target);

  return origin === new URL(here).origin && pathname === '/account/consent' ? target : null;
}

export type TwoFactorView = 'enrol' | 'codes' | 'manage';

// 설정 플로우로 보일 2차 인증 화면. 새로 만든 복구 코드가 있으면 그 코드, 인증 앱을 등록했으면 관리, 아니면 등록이다
export function twoFactorView(flow: Flow): TwoFactorView {
  if (recoveryCodes(flow).length > 0 && hasNode(flow, 'lookup_secret_confirm')) return 'codes';

  return hasNode(flow, 'totp_unlink') ? 'manage' : 'enrol';
}

// 인증 앱에 등록할 QR 코드(data: 주소의 그림)와 직접 입력할 키. 등록한 계정의 플로우에는 없다
export function totpSetup(flow: Flow): { qr: string; secret: string } | null {
  const qr = nodeById(flow, 'totp_qr')?.src ?? '';

  const secret = nodeById(flow, 'totp_secret_key')?.text?.context?.secret ?? '';

  return qr.startsWith('data:image/') && secret ? { qr, secret } : null;
}

// 새로 만들어 확인을 기다리는 복구 코드
export function recoveryCodes(flow: Flow): string[] {
  const secrets = nodeById(flow, 'lookup_secret_codes')?.text?.context?.secrets ?? [];

  return secrets.map((secret) => secret.text);
}

// 쓸 수 있는 복구 코드가 이미 있는지. 있으면 끄는 버튼이 있다
export function hasRecoveryCodes(flow: Flow): boolean {
  return hasNode(flow, 'lookup_secret_disable');
}

// 2차 인증 화면의 요청에 Kratos가 다시 로그인하라고 답하면 갈 주소. 다시 로그인할 일이 아니면 null이다.
// Kratos가 준 로그인 주소(refresh, aal)를 따르되 돌아올 곳은 이 화면(here)으로 바꾼다. Kratos는 설정 플로우를 설정 변경 화면으로 돌려보낸다
export function reauthUrl(res: AuthResponse, here: string): string | null {
  const id = res.body.error?.id;

  if (id === 'session_inactive') return browserFlowUrl('login', { return_to: here });

  if (id !== 'session_refresh_required' && id !== 'session_aal2_required') return null;

  let url: URL;

  try {
    url = new URL(res.body.redirect_browser_to ?? '');
  } catch {
    return null;
  }

  url.searchParams.set('return_to', here);

  return url.href;
}

// 2차 인증의 제출을 보낸다. Turnstile이 있으면 새 토큰을 싣고, 토큰을 받지 못하면 보내지 않고 null을 돌려준다
export async function sendVerified(
  turnstile: Pick<Turnstile, 'send'> | null,
  request: (token?: string) => Promise<AuthResponse>
): Promise<AuthResponse | null> {
  if (!turnstile) return request();

  try {
    return await turnstile.send(request);
  } catch (error) {
    if (error instanceof TurnstileFailure) return null;

    throw error;
  }
}
