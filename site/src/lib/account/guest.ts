// 로그인 화면의 게스트 참여: 모임 하나에 이름과 비밀번호로 들어가는 계정. 순서와 규칙은 앱과 같다
// (lib/features/meeting/presentation/providers/meeting_guest_steps.dart, utils/meeting_guest_errors.dart).
// backend 요청은 docs/guides/guest.ko.md(backend 저장소)를, 로그인 제출은 auth 저장소의 docs/integrate/screens/login.md를 따른다
import { API_BASE_URL } from '$app/env/public';
import { turnstileHeader, type AuthResponse, type Flow } from './auth';
import { m } from '#lib/paraglide/messages.js';

// 앱이 인가 요청 주소에 붙이는, 게스트를 받는 모임의 id. 로그인 화면은 Kratos 로그인 플로우의 인가 요청 주소에서 읽는다
export const guestMeetingParam = 'guest_meeting';

const meetingId = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

// 로그인 화면이 게스트 참여를 둘 모임. Turnstile 사이트 키가 없으면 두지 않는다
export function guestMeeting(flow: Flow, turnstileSiteKey: string): string | null {
  return turnstileSiteKey ? guestMeetingId(flow) : null;
}

// 로그인 플로우의 인가 요청에 게스트를 받는 모임이 있으면 그 id. 하나뿐이고 UUID 모양일 때만 쓴다
export function guestMeetingId(flow: Flow): string | null {
  let url: URL;

  try {
    url = new URL(flow.oauth2_login_request?.request_url ?? '');
  } catch {
    return null;
  }

  const values = url.searchParams.getAll(guestMeetingParam);

  return values.length === 1 && meetingId.test(values[0]) ? values[0] : null;
}

// backend의 응답 중 화면이 읽는 필드. status 0은 연결하지 못한 것이다
export type GuestResponse = {
  status: number;
  body: {
    handle?: string | null;
    error_type?: string;
    detail?: Array<{ loc?: unknown[] }>;
  };
  retryAfter: string | null;
};

// 이 모임에 그 이름의 게스트가 있는지 찾는다. 있으면 handle, 없으면 handle이 null이다
export function lookupGuest(
  fetcher: typeof fetch,
  meeting: string,
  name: string,
  turnstileToken: string
): Promise<GuestResponse> {
  return post(fetcher, '/v1/guests/lookup', { name, meeting }, turnstileToken);
}

// 새 게스트를 만든다. 약관 동의는 로그인한 뒤 앱에서 받는다
export function createGuest(
  fetcher: typeof fetch,
  meeting: string,
  name: string,
  password: string,
  turnstileToken: string
): Promise<GuestResponse> {
  return post(fetcher, '/v1/guests', { name, meeting, password }, turnstileToken);
}

// backend는 쿠키를 받지 않으므로 보내지 않는다
async function post(
  fetcher: typeof fetch,
  path: string,
  { meeting, ...values }: { meeting: string; name: string; password?: string },
  turnstileToken: string
): Promise<GuestResponse> {
  let response: Response;

  try {
    response = await fetcher(`${API_BASE_URL}${path}`, {
      method: 'POST',
      credentials: 'omit',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
        ...turnstileHeader(turnstileToken)
      },
      body: JSON.stringify({ resource_type: 'meeting', resource_id: meeting, ...values })
    });
  } catch {
    return { status: 0, body: {}, retryAfter: null };
  }

  // SAFETY: backend의 JSON 응답이다. 화면은 필드마다 있는지 확인하고 읽는다
  const body = (await response.json().catch(() => ({}))) as GuestResponse['body'];

  return { status: response.status, body, retryAfter: response.headers.get('Retry-After') };
}

// 이름의 정규형. backend와 같이 NFC로 바꾸고, 이어진 공백을 한 칸으로 줄이고, 앞뒤 공백을 뗀다
export function guestName(input: string): string {
  return input.normalize('NFC').replaceAll(/\s+/g, ' ').trim();
}

const nameMaxLength = 50;

// 유니코드 제어 문자(Cc)
const control = /\p{Cc}/u;

// 이름 칸의 오류. 쓸 수 있으면 null
export function guestNameError(name: string): string | null {
  if (!name) return m.guest_name_empty();

  if (control.test(name)) return m.guest_name_control_characters();

  if ([...name].length > nameMaxLength) return m.guest_name_too_long({ max: nameMaxLength });

  return null;
}

// 비밀번호 칸의 오류. 비었거나 UTF-8로 72바이트를 넘으면 보내지 않는다
export function guestPasswordError(password: string): string | null {
  if (!password) return m.guest_password_empty();

  return new TextEncoder().encode(password.normalize('NFC')).length > 72
    ? m.guest_password_too_long()
    : null;
}

const newPasswordMinChars = 4;

// 새 게스트 비밀번호의 오류. 이미 있는 게스트의 로그인에는 보지 않는다. 공백뿐이면 길이보다 먼저 알린다
export function newGuestPasswordError(password: string): string | null {
  const text = password.normalize('NFC');

  if (text && !text.trim()) return m.guest_password_blank();

  const chars = [...new Intl.Segmenter('ko', { granularity: 'grapheme' }).segment(text)].length;

  return chars < newPasswordMinChars
    ? m.guest_password_too_short({ min: newPasswordMinChars })
    : null;
}

// 게스트 단계가 거절된 까닭
export type GuestRefusal =
  | 'wrong-password'
  | 'name-taken'
  | 'closed'
  | 'full'
  | 'verification-failed'
  | 'verification-unavailable'
  | 'too-many-requests'
  | 'invalid-name'
  | 'invalid-password'
  | 'network'
  | 'unknown';

// backend(이름 찾기, 생성)의 거절
export function apiRefusal(res: GuestResponse): GuestRefusal {
  if (res.status === 0) return 'network';

  if (res.status === 429) return 'too-many-requests';

  switch (res.body.error_type) {
    case 'GuestEntryRefusedError':
      return 'closed';
    case 'GuestVerificationFailedError':
      return 'verification-failed';
    case 'GuestNameTakenError':
      return 'name-taken';
    case 'GuestLimitReachedError':
      return 'full';
  }

  if (res.status === 503) return 'verification-unavailable';

  if (res.status === 422) {
    return res.body.detail?.some((item) => item.loc?.at(-1) === 'password')
      ? 'invalid-password'
      : 'invalid-name';
  }

  return 'unknown';
}

// 게스트 로그인 제출의 거절. 플로우 본문이 오면 그 메시지로 가린다
export function loginRefusal(res: AuthResponse): GuestRefusal {
  if (res.status === 0) return 'network';

  if (res.status === 429) return 'too-many-requests';

  const id = res.body.error?.id;

  if (id === 'verification_failed') return 'verification-failed';

  if (id === 'verification_unavailable' || res.status >= 500) {
    return 'verification-unavailable';
  }

  const messages = [
    ...(res.body.ui?.messages ?? []),
    ...(res.body.ui?.nodes ?? []).flatMap((node) => node.messages)
  ].map((message) => message.id);

  if (messages.includes(4000006)) return 'wrong-password';

  // 로그인 훅의 거절: 게스트가 없거나 모임이 지금 게스트를 받지 않는다
  if (messages.includes(4000001)) return 'closed';

  return 'unknown';
}

// 거절을 게스트에게 보일 한 문장으로 바꾼다
export function refusalText(refusal: GuestRefusal, retryAfter: string | null = null): string {
  switch (refusal) {
    case 'wrong-password':
      return m.guest_wrong_password();
    case 'name-taken':
      return m.guest_name_taken();
    case 'closed':
      return m.guest_closed();
    case 'full':
      return m.guest_full();
    case 'verification-failed':
      return m.guest_verification_failed();
    case 'verification-unavailable':
      return m.guest_verification_unavailable();
    case 'too-many-requests': {
      const seconds = Number(retryAfter);

      return seconds > 0
        ? m.guest_too_many_requests_seconds({ seconds })
        : m.guest_too_many_requests();
    }

    case 'invalid-name':
      return m.guest_name_invalid();
    case 'invalid-password':
      return m.guest_password_too_short({ min: newPasswordMinChars });
    case 'network':
      return m.guest_network();
    case 'unknown':
      return m.guest_unknown_error();
  }
}
