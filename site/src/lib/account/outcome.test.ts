import { describe, expect, it } from 'vitest';
import type { AuthResponse, Flow } from './auth';
import { confirmPasswordErrors, errorNotice, flowMessages, settle } from './outcome';

function res(status: number, body: AuthResponse['body'], retryAfter: string | null = null) {
  return { status, body, retryAfter };
}

const flow: Flow = {
  id: 'f1',
  ui: {
    action: 'http://localhost:8080/identity/self-service/login?flow=f1',
    messages: [],
    nodes: []
  }
};

describe('settle', () => {
  it('422 browser_location_change_required가 오면 받은 주소로 가게 한다', () => {
    const outcome = settle(
      res(422, {
        error: { id: 'browser_location_change_required' },
        redirect_browser_to: 'http://localhost:8080/oauth2/auth?login_verifier=v'
      })
    );

    expect(outcome).toEqual({
      kind: 'go',
      url: 'http://localhost:8080/oauth2/auth?login_verifier=v'
    });
  });

  it('입력 값 오류로 400과 플로우 본문이 오면 그 플로우로 계속한다', () => {
    expect(settle(res(400, flow))).toEqual({ kind: 'flow', flow });
  });

  it('410이 오면 플로우가 만료되었다고 본다', () => {
    expect(settle(res(410, {}))).toEqual({ kind: 'expired' });
  });

  it('상태 코드와 상관없이 self_service_flow_expired가 오면 만료로 본다', () => {
    expect(settle(res(403, { error: { id: 'self_service_flow_expired' } }))).toEqual({
      kind: 'expired'
    });
  });

  it('플로우 본문이 아닌 거부가 오면 오류 알림을 보인다', () => {
    expect(settle(res(403, { error: { id: 'security_csrf_violation' } }))).toEqual({
      kind: 'failed',
      notice: { text: '화면을 새로 고친 뒤 다시 시도해주세요', tone: 'error' }
    });
  });

  it('422인데 이동할 주소가 없으면 이동하지 않고 오류를 알린다', () => {
    const outcome = settle(res(422, { error: { id: 'browser_location_change_required' } }));

    expect(outcome.kind).toBe('failed');
  });
});

describe('flowMessages', () => {
  it('아는 메시지 id는 앱과 같은 한국어 문구로 바꾼다', () => {
    const withError: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        messages: [{ id: 4000006, text: 'The provided credentials are invalid', type: 'error' }]
      }
    };

    expect(flowMessages(withError, []).notice).toEqual({
      text: '이메일 또는 비밀번호가 올바르지 않습니다',
      tone: 'error'
    });
  });

  it('모르는 안내 메시지 id는 보이지 않고 빈 알림도 두지 않는다', () => {
    const unknown: Flow = {
      ...flow,
      ui: { ...flow.ui, messages: [{ id: 9999999, text: 'Something new', type: 'info' }] }
    };

    expect(flowMessages(unknown, [])).toEqual({ notice: null, fieldErrors: {} });
  });

  it('모르는 오류 메시지 id가 여럿 와도 일반 오류 문구를 한 번만 보인다', () => {
    const unknown: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        messages: [
          { id: 9999998, text: 'Something broke', type: 'error' },
          { id: 9999999, text: 'Something else broke', type: 'error' }
        ]
      }
    };

    expect(flowMessages(unknown, []).notice).toEqual({
      text: '오류가 발생했습니다. 잠시 후 다시 시도해주세요',
      tone: 'error'
    });
  });

  it('아는 오류와 모르는 오류가 함께 오면 아는 문구와 일반 오류 문구를 하나씩 보인다', () => {
    const mixed: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        messages: [
          { id: 9999998, text: 'Something broke', type: 'error' },
          { id: 4000006, text: 'invalid', type: 'error' },
          { id: 9999999, text: 'Something else broke', type: 'error' }
        ]
      }
    };

    expect(flowMessages(mixed, []).notice).toEqual({
      text: '오류가 발생했습니다. 잠시 후 다시 시도해주세요\n이메일 또는 비밀번호가 올바르지 않습니다',
      tone: 'error'
    });
  });

  it('칸의 모르는 오류는 일반 오류 문구로, 모르는 안내는 빼고 보인다', () => {
    const nodes: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        nodes: [
          {
            attributes: { name: 'password' },
            messages: [
              { id: 9999998, text: 'Something broke', type: 'error' },
              { id: 9999997, text: 'Something broke too', type: 'error' }
            ]
          },
          {
            attributes: { name: 'identifier' },
            messages: [{ id: 9999999, text: 'Just so you know', type: 'info' }]
          }
        ]
      }
    };

    expect(flowMessages(nodes, ['identifier', 'password'])).toEqual({
      notice: null,
      fieldErrors: { password: ['오류가 발생했습니다. 잠시 후 다시 시도해주세요'] }
    });
  });

  it('화면에 있는 칸의 메시지는 그 칸의 오류로, 없는 칸의 메시지는 알림으로 나눈다', () => {
    const nodes: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        nodes: [
          {
            attributes: { name: 'password' },
            messages: [{ id: 4000032, text: 'too short', type: 'error' }]
          },
          {
            attributes: { name: 'csrf_token' },
            messages: [{ id: 4000002, text: 'missing', type: 'error' }]
          }
        ]
      }
    };

    const { notice, fieldErrors } = flowMessages(nodes, ['password']);

    expect(fieldErrors).toEqual({ password: ['비밀번호는 8자 이상이어야 합니다'] });
    expect(notice).toEqual({ text: '필수 항목을 입력해주세요', tone: 'error' });
  });

  it('이메일 형식 오류(4000040)는 그 칸에 올바른 이메일 주소를 입력하라고 보인다', () => {
    const invalid: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        nodes: [
          {
            attributes: { name: 'traits.email' },
            messages: [{ id: 4000040, text: 'not valid email', type: 'error' }]
          }
        ]
      }
    };

    expect(flowMessages(invalid, ['traits.email']).fieldErrors).toEqual({
      'traits.email': ['올바른 이메일 주소를 입력해주세요']
    });
  });

  it('메시지가 없으면 알림도 칸 오류도 없다', () => {
    expect(flowMessages(flow, ['password'])).toEqual({ notice: null, fieldErrors: {} });
  });

  it('안내와 오류가 함께 있으면 오류로 보인다', () => {
    const mixed: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        messages: [
          { id: 1080003, text: 'sent', type: 'info' },
          { id: 4070006, text: 'invalid', type: 'error' }
        ]
      }
    };

    expect(flowMessages(mixed, []).notice?.tone).toBe('error');
  });

  it('Google 계정 연결 요청 메시지는 알림에 넣지 않고 다른 메시지는 남긴다', () => {
    const linking: Flow = {
      ...flow,
      ui: {
        ...flow.ui,
        messages: [
          { id: 1010016, text: 'You tried to sign in with google', type: 'info' },
          { id: 4000006, text: 'invalid', type: 'error' }
        ]
      }
    };

    expect(flowMessages(linking, []).notice).toEqual({
      text: '이메일 또는 비밀번호가 올바르지 않습니다',
      tone: 'error'
    });
  });
});

describe('errorNotice', () => {
  it('429가 오면 Retry-After의 초만큼 기다리라고 알린다', () => {
    expect(errorNotice(res(429, {}, '30')).text).toBe(
      '요청이 너무 많습니다.\n30초 뒤에 다시 시도해주세요'
    );
  });

  it('429에 Retry-After가 없으면 잠시 후 다시 시도하라고 알린다', () => {
    expect(errorNotice(res(429, {})).text).toBe('요청이 너무 많습니다.\n잠시 후 다시 시도해주세요');
  });

  it('auth에 연결하지 못하면 네트워크 연결을 확인하라고 알린다', () => {
    expect(errorNotice(res(0, {})).text).toBe('네트워크 연결을 확인해주세요');
  });

  it('auth가 5xx로 응답하면 잠시 후 다시 시도하라고 알린다', () => {
    expect(errorNotice(res(503, {})).text).toBe('오류가 발생했습니다. 잠시 후 다시 시도해주세요');
  });

  it('모르는 오류 id가 오면 잠시 후 다시 시도하라고 알린다', () => {
    expect(errorNotice(res(400, { error: { id: 'something_new' } })).text).toBe(
      '오류가 발생했습니다. 잠시 후 다시 시도해주세요'
    );
  });

  it('policy 서비스가 이메일을 거부하면 영문, 숫자, 기호로만 입력하라고 알린다', () => {
    expect(errorNotice(res(400, { error: { id: 'invalid_identifier' } })).text).toBe(
      '이메일은 영문, 숫자, 기호로만 입력해주세요'
    );
  });

  it('사람 확인에 실패했거나 지금 확인할 수 없으면 503이어도 그 까닭을 알린다', () => {
    expect(errorNotice(res(403, { error: { id: 'verification_failed' } })).text).toBe(
      '사람인지 확인하지 못했습니다. 다시 시도해주세요'
    );
    expect(errorNotice(res(503, { error: { id: 'verification_unavailable' } })).text).toBe(
      '지금은 확인할 수 없습니다. 잠시 후 다시 시도해주세요'
    );
  });

  it('바뀌기 전의 게스트 확인 오류 id는 모르는 오류로 본다', () => {
    expect(errorNotice(res(403, { error: { id: 'guest_verification_failed' } })).text).toBe(
      '오류가 발생했습니다. 잠시 후 다시 시도해주세요'
    );
  });
});

describe('2차 인증 코드의 메시지', () => {
  it.each([
    [4000008, '코드가 올바르지 않습니다'],
    [4000016, '복구 코드가 올바르지 않습니다'],
    [4000012, '이미 사용한 복구 코드입니다']
  ])('Kratos 메시지 %i는 %s로 알린다', (id, text) => {
    const wrong: Flow = {
      ...flow,
      ui: { ...flow.ui, messages: [{ id, text: '', type: 'error' }] }
    };

    expect(flowMessages(wrong, []).notice).toEqual({ text, tone: 'error' });
  });
});

describe('confirmPasswordErrors', () => {
  it('확인 칸이 비어 있으면 비밀번호를 다시 입력하라고 알린다', () => {
    expect(confirmPasswordErrors('momeet-2026', '')).toEqual(['비밀번호를 다시 입력해주세요']);
  });

  it('두 칸이 다르면 일치하지 않는다고 알린다', () => {
    expect(confirmPasswordErrors('momeet-2026', 'momeet-2025')).toEqual([
      '비밀번호가 일치하지 않습니다'
    ]);
  });

  it('두 칸이 같으면 오류가 없다', () => {
    expect(confirmPasswordErrors('momeet-2026', 'momeet-2026')).toEqual([]);
  });
});
