import { describe, expect, it } from 'vitest';
import { API_BASE_URL } from '$app/env/public';
import type { AuthResponse, Flow } from './auth';
import {
  apiRefusal,
  createGuest,
  guestMeeting,
  guestMeetingId,
  guestName,
  guestNameError,
  guestPasswordError,
  loginRefusal,
  lookupGuest,
  newGuestPasswordError,
  refusalText,
  type GuestResponse
} from './guest';

const meeting = '6f1c2a9e-3b4d-4e5f-8a7b-9c0d1e2f3a4b';

function loginFlow(requestUrl?: string): Flow {
  return {
    id: 'l1',
    ui: { action: '', nodes: [] },
    ...(requestUrl !== undefined && { oauth2_login_request: { request_url: requestUrl } })
  };
}

const authorize = 'https://auth.example.com/oauth2/auth?client_id=app&response_type=code';

describe('guestMeetingId', () => {
  it('인가 요청 주소의 guest_meeting을 모임 id로 읽는다', () => {
    expect(guestMeetingId(loginFlow(`${authorize}&guest_meeting=${meeting}`))).toBe(meeting);
  });

  it('인가 요청이 없는 플로우에는 모임이 없다', () => {
    expect(guestMeetingId(loginFlow())).toBeNull();
  });

  it('guest_meeting이 없는 인가 요청에는 모임이 없다', () => {
    expect(guestMeetingId(loginFlow(authorize))).toBeNull();
  });

  it.each([
    ['UUID가 아닌 값', 'not-a-meeting'],
    ['빈 값', ''],
    ['뒤에 글자가 더 붙은 값', `${meeting}x`],
    ['경로가 붙은 값', `${meeting}/../admin`],
    ['대문자로 쓴 값', meeting.toUpperCase()],
    ['인코딩한 주소', encodeURIComponent(`https://example.com/${meeting}`)]
  ])('guest_meeting이 %s이면 모임이 없다', (_, value) => {
    expect(guestMeetingId(loginFlow(`${authorize}&guest_meeting=${value}`))).toBeNull();
  });

  it('guest_meeting이 둘이면 모임이 없다', () => {
    expect(
      guestMeetingId(loginFlow(`${authorize}&guest_meeting=${meeting}&guest_meeting=${meeting}`))
    ).toBeNull();
  });

  it('인가 요청 주소를 읽을 수 없으면 모임이 없다', () => {
    expect(guestMeetingId(loginFlow('not a url'))).toBeNull();
  });
});

describe('guestMeeting', () => {
  const withMeeting = loginFlow(`${authorize}&guest_meeting=${meeting}`);

  it('Turnstile 사이트 키가 있으면 인가 요청의 모임에 게스트 참여를 둔다', () => {
    expect(guestMeeting(withMeeting, 'site-key')).toBe(meeting);
  });

  it('Turnstile 사이트 키가 없으면 모임이 있어도 게스트 참여를 두지 않는다', () => {
    expect(guestMeeting(withMeeting, '')).toBeNull();
  });
});

type Sent = { url: string; init: RequestInit | undefined };

// 한 번 응답하고 받은 요청을 sent에 남기는 fetch
type Server = { fetcher: typeof fetch; sent: Sent[] };

function backend(status: number, body: GuestResponse['body']): Server {
  const sent: Sent[] = [];

  const fetcher: typeof fetch = async (input, init) => {
    sent.push({ url: String(input), init });

    return new Response(JSON.stringify(body), { status, headers: { 'Retry-After': '7' } });
  };

  return { fetcher, sent };
}

describe('lookupGuest와 createGuest', () => {
  it('이름 찾기는 모임과 이름을 본문에 담아 backend에 보내고 토큰을 헤더에 한 번 싣는다', async () => {
    const { fetcher, sent } = backend(200, { handle: null });

    const res = await lookupGuest(fetcher, meeting, '민수', 'token-1');

    expect(res).toEqual({ status: 200, body: { handle: null }, retryAfter: '7' });
    expect(sent).toHaveLength(1);
    expect(sent[0].url).toBe(`${API_BASE_URL}/v1/guests/lookup`);
    expect(sent[0].init?.method).toBe('POST');
    expect(sent[0].init?.credentials).toBe('omit');
    expect(new Headers(sent[0].init?.headers).get('X-Turnstile-Token')).toBe('token-1');
    expect(JSON.parse(String(sent[0].init?.body))).toEqual({
      resource_type: 'meeting',
      resource_id: meeting,
      name: '민수'
    });
  });

  it('생성은 비밀번호까지 본문에 담는다', async () => {
    const { fetcher, sent } = backend(201, { handle: 'g1@guest.invalid' });

    await createGuest(fetcher, meeting, '민수', '1234', 'token-2');

    expect(sent[0].url).toBe(`${API_BASE_URL}/v1/guests`);
    expect(new Headers(sent[0].init?.headers).get('X-Turnstile-Token')).toBe('token-2');
    expect(JSON.parse(String(sent[0].init?.body))).toEqual({
      resource_type: 'meeting',
      resource_id: meeting,
      name: '민수',
      password: '1234'
    });
  });

  it('backend에 연결할 수 없으면 status 0을 돌려준다', async () => {
    const offline: typeof fetch = async () => {
      throw new TypeError('Failed to fetch');
    };

    expect((await lookupGuest(offline, meeting, '민수', 't')).status).toBe(0);
  });
});

describe('이름과 비밀번호', () => {
  it('이름은 NFC로 바꾸고 이어진 공백을 한 칸으로 줄이고 앞뒤 공백을 뗀다', () => {
    expect(guestName('  김 \t 민수 ')).toBe('김 민수');
    expect(guestName('가')).toBe('가');
  });

  it('이름이 비었거나 제어 문자가 있거나 50자를 넘으면 알린다', () => {
    expect(guestNameError('')).toBe('닉네임을 입력해 주세요');
    expect(guestNameError('민\u0007수')).toBe('줄바꿈이나 탭은 쓸 수 없습니다');
    expect(guestNameError('가'.repeat(50))).toBeNull();
    expect(guestNameError('가'.repeat(51))).toBe('닉네임은 50자까지 쓸 수 있습니다');
  });

  it('비밀번호가 비었거나 UTF-8로 72바이트를 넘으면 알린다', () => {
    expect(guestPasswordError('')).toBe('비밀번호를 입력해 주세요');
    expect(guestPasswordError('a'.repeat(72))).toBeNull();
    expect(guestPasswordError('가'.repeat(25))).toBe('비밀번호가 너무 깁니다');
  });

  it('새 비밀번호는 눈에 보이는 글자로 4글자 이상이고 공백만이 아니어야 한다', () => {
    expect(newGuestPasswordError('123')).toBe('비밀번호는 4글자 이상이어야 해요');
    expect(newGuestPasswordError('1234')).toBeNull();
    expect(newGuestPasswordError('🇰🇷🇰🇷🇰🇷')).toBe('비밀번호는 4글자 이상이어야 해요');
    expect(newGuestPasswordError('    ')).toBe('비밀번호는 공백만으로 만들 수 없어요');
  });
});

function api(status: number, body: GuestResponse['body'] = {}): GuestResponse {
  return { status, body, retryAfter: null };
}

describe('apiRefusal', () => {
  it.each([
    [api(403, { error_type: 'GuestEntryRefusedError' }), 'closed'],
    [api(403, { error_type: 'GuestVerificationFailedError' }), 'verification-failed'],
    [api(503, { error_type: 'GuestServiceUnavailableError' }), 'verification-unavailable'],
    [api(409, { error_type: 'GuestNameTakenError' }), 'name-taken'],
    [api(409, { error_type: 'GuestLimitReachedError' }), 'full'],
    [api(429), 'too-many-requests'],
    [api(422, { detail: [{ loc: ['body', 'name'] }] }), 'invalid-name'],
    [api(422, { detail: [{ loc: ['body', 'password'] }] }), 'invalid-password'],
    [api(0), 'network'],
    [api(500), 'unknown']
  ])('backend의 응답 %o는 %s이다', (res, refusal) => {
    expect(apiRefusal(res)).toBe(refusal);
  });
});

function kratos(status: number, body: AuthResponse['body']): AuthResponse {
  return { status, body, retryAfter: null };
}

describe('loginRefusal', () => {
  it('Turnstile 확인 실패와 확인할 수 없음을 가린다', () => {
    expect(loginRefusal(kratos(403, { error: { id: 'guest_verification_failed' } }))).toBe(
      'verification-failed'
    );
    expect(loginRefusal(kratos(503, { error: { id: 'guest_verification_unavailable' } }))).toBe(
      'verification-unavailable'
    );
  });

  it('비밀번호가 틀리면 wrong-password, 로그인 훅이 거절하면 closed다', () => {
    const flow = (id: number): AuthResponse['body'] => ({
      id: 'l1',
      ui: { action: '', nodes: [], messages: [{ id, text: '', type: 'error' }] }
    });

    expect(loginRefusal(kratos(400, flow(4000006)))).toBe('wrong-password');
    expect(loginRefusal(kratos(400, flow(4000001)))).toBe('closed');
  });
});

describe('refusalText', () => {
  it('요청 제한이면 Retry-After의 초를 함께 쓴다', () => {
    expect(refusalText('too-many-requests', '12')).toBe(
      '요청이 너무 많습니다. 12초 뒤 다시 시도해 주세요'
    );
    expect(refusalText('too-many-requests')).toBe(
      '요청이 너무 많습니다. 잠시 뒤 다시 시도해 주세요'
    );
  });

  it('게스트가 가득 찼으면 100명이라고 알린다', () => {
    expect(refusalText('full')).toBe('이 모임은 게스트가 100명이라 더 들어올 수 없습니다');
  });
});
