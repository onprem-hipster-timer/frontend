// auth 응답을 화면이 할 일로 바꾸고, Kratos 메시지와 오류를 한국어 문구로 바꾼다.
// 문구는 앱(lib/features/auth/domain/auth_error_type.dart)과 같은 것을 쓴다
import type { AuthResponse, Flow, UiText } from './auth';

export type Notice = { text: string; tone: 'info' | 'error' };

// Kratos 메시지 1010016: Google의 이메일로 이미 가입한 계정이 있다. 이 플로우에서 그 계정으로 로그인하면 Google이 연결된다
export const accountLinkMessage = 1010016;

export type Outcome =
  // 브라우저를 이 주소로 보낸다. replace이면 지금 화면을 방문 기록에 남기지 않는다
  | { kind: 'go'; url: string; replace?: boolean }
  // 이 플로우로 계속한다
  | { kind: 'flow'; flow: Flow }
  // 플로우가 만료되어 새로 만들어야 한다
  | { kind: 'expired' }
  | { kind: 'failed'; notice: Notice };

export const expiredNotice: Notice = {
  text: '요청 시간이 지났습니다.\n처음부터 다시 시도해주세요',
  tone: 'error'
};

// 어느 화면의 응답에서나 같은 것을 처리한다
export function settle(res: AuthResponse): Outcome {
  const { body } = res;

  if (
    res.status === 422 &&
    body.error?.id === 'browser_location_change_required' &&
    body.redirect_browser_to
  ) {
    return { kind: 'go', url: body.redirect_browser_to };
  }

  if (res.status === 410 || body.error?.id === 'self_service_flow_expired') {
    return { kind: 'expired' };
  }

  if (body.id && body.ui) return { kind: 'flow', flow: { ...body, id: body.id, ui: body.ui } };

  return { kind: 'failed', notice: errorNotice(res) };
}

// Kratos 메시지 id별 문구. 목록에 없는 id는 오류면 일반 오류 문구로 바꾸고, 안내는 보이지 않는다
const messages = new Map<number, string>([
  [1010003, '계속하려면 다시 로그인해주세요'],
  [1060001, '본인 확인을 마쳤습니다. 새 비밀번호를 입력해주세요.'],
  [1060003, '메일로 받은 6자리 코드를 입력해주세요.'],
  [1080002, '이메일이 인증되었습니다. 로그인해주세요.'],
  [1080003, '메일로 받은 6자리 코드를 입력해주세요.'],
  [4000002, '필수 항목을 입력해주세요'],
  [4000005, '사용할 수 없는 비밀번호입니다.\n다른 비밀번호를 입력해주세요'],
  [4000006, '이메일 또는 비밀번호가 올바르지 않습니다'],
  [4000007, '이미 가입된 이메일입니다'],
  [4000008, '코드가 올바르지 않습니다'],
  [4000012, '이미 사용한 복구 코드입니다'],
  [4000016, '복구 코드가 올바르지 않습니다'],
  [4000027, '이미 가입된 이메일입니다.\n처음 가입한 방법으로 로그인해주세요'],
  [4000028, '이미 가입된 이메일입니다.\n처음 가입한 방법으로 로그인해주세요'],
  [4000031, '이메일과 비슷한 비밀번호는 쓸 수 없습니다'],
  [4000032, '비밀번호는 8자 이상이어야 합니다'],
  [4000033, '비밀번호는 72자 이하여야 합니다'],
  [4000034, '유출된 적이 있는 비밀번호입니다.\n다른 비밀번호를 사용해주세요'],
  [4000039, '이전과 다른 비밀번호를 입력해주세요'],
  [4000040, '올바른 이메일 주소를 입력해주세요'],
  [4060006, '코드가 올바르지 않거나 이미 사용되었습니다'],
  [4070006, '코드가 올바르지 않거나 이미 사용되었습니다']
]);

export function messageText(message: UiText): string | null {
  return messages.get(message.id) ?? (message.type === 'error' ? unknownError : null);
}

// 보일 문구만 남기고 같은 문구는 한 번만 둔다
function messageTexts(list: UiText[]): string[] {
  return [...new Set(list.flatMap((message) => messageText(message) ?? []))];
}

// 칸 이름(Kratos node의 name)별 오류 문구
export type FieldErrors = Partial<Record<string, string[]>>;

export type FlowMessages = { notice: Notice | null; fieldErrors: FieldErrors };

// 플로우의 메시지를 칸별 오류와 알림으로 나눈다. fields에 없는 칸(숨은 칸 등)의 메시지는 알림에 넣는다.
// Google 계정 연결 요청(1010016)은 로그인 화면이 연결할 이메일과 함께 따로 보이므로 알림에 넣지 않는다
export function flowMessages(flow: Flow, fields: string[]): FlowMessages {
  const general = (flow.ui.messages ?? []).filter((message) => message.id !== accountLinkMessage);
  const fieldErrors: FieldErrors = {};

  for (const node of flow.ui.nodes) {
    const name = node.attributes.name ?? '';

    if (node.messages.length === 0) continue;

    if (fields.includes(name)) {
      const texts = messageTexts(node.messages);

      if (texts.length > 0) fieldErrors[name] = texts;
    } else {
      general.push(...node.messages);
    }
  }

  const texts = messageTexts(general);

  if (texts.length === 0) return { notice: null, fieldErrors };

  return {
    notice: {
      text: texts.join('\n'),
      tone: general.some((message) => message.type === 'error') ? 'error' : 'info'
    },
    fieldErrors
  };
}

// auth의 오류 id별 문구
const errors = new Map<string, string>([
  ['invalid_identifier', '이메일은 영문, 숫자, 기호로만 입력해주세요'],
  ['address_not_accepted', '이 주소로는 메일을 보낼 수 없습니다. 다른 주소를 입력해주세요'],
  ['settings_require_email_recovery', '비밀번호를 바꾸려면 메일로 받은 코드로 본인을 확인해주세요'],
  ['session_already_available', '이미 로그인되어 있습니다'],
  ['session_inactive', '비밀번호를 바꾸려면 메일로 받은 코드로 본인을 확인해주세요'],
  ['session_refresh_required', '보안을 위해 다시 로그인한 뒤 시도해주세요'],
  ['session_aal1_required', '요청 시간이 지났습니다.\n처음부터 다시 시도해주세요'],
  ['verification_failed', '사람인지 확인하지 못했습니다. 다시 시도해주세요'],
  ['verification_unavailable', '지금은 확인할 수 없습니다. 잠시 후 다시 시도해주세요'],
  ['security_csrf_violation', '화면을 새로 고친 뒤 다시 시도해주세요'],
  ['consent_forbidden', '다른 계정으로 로그인되어 있습니다.\n처음부터 다시 시도해주세요'],
  ['invalid_consent_challenge', '요청 시간이 지났습니다.\n처음부터 다시 시도해주세요']
]);

const unknownError = '오류가 발생했습니다. 잠시 후 다시 시도해주세요';

export const unknownNotice: Notice = { text: unknownError, tone: 'error' };

// Turnstile이 토큰을 주지 못해 2차 인증 제출을 보내지 못했다
export const verificationUnavailableNotice: Notice = {
  text: errors.get('verification_unavailable') ?? unknownError,
  tone: 'error'
};

// 플로우 본문이 아닌 응답(요청 제한, 거부, 연결 실패)의 알림
export function errorNotice(res: AuthResponse): Notice {
  if (res.status === 429) {
    const seconds = Number(res.retryAfter);

    return {
      text:
        seconds > 0
          ? `요청이 너무 많습니다.\n${seconds}초 뒤에 다시 시도해주세요`
          : '요청이 너무 많습니다.\n잠시 후 다시 시도해주세요',
      tone: 'error'
    };
  }

  if (res.status === 0) return { text: '네트워크 연결을 확인해주세요', tone: 'error' };

  // 503 verification_unavailable처럼 문구를 정한 오류는 서버 오류여도 그 문구로 알린다
  return { text: errors.get(res.body.error?.id ?? '') ?? unknownError, tone: 'error' };
}

// 새 비밀번호 확인 칸의 오류. 문구는 앱(lib/features/auth/presentation/widgets/auth_new_password_fields.dart)과 같다
export function confirmPasswordErrors(password: string, confirm: string): string[] {
  if (!confirm) return ['비밀번호를 다시 입력해주세요'];

  return confirm === password ? [] : ['비밀번호가 일치하지 않습니다'];
}
