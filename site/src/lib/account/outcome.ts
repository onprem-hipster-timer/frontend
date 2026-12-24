// auth 응답을 화면이 할 일로 바꾸고, Kratos 메시지와 오류를 한국어 문구로 바꾼다.
// 문구는 앱(lib/features/auth/domain/auth_error_type.dart)과 같은 것을 쓴다
import type { AuthResponse, Flow, UiText } from './auth';
import { m } from '#lib/paraglide/messages.js';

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

export function expiredNotice(): Notice {
  return { text: m.error_request_expired(), tone: 'error' };
}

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
const messages = new Map<number, () => string>([
  [1010003, m.message_sign_in_again],
  [1060001, m.message_recovery_confirmed],
  [1060003, m.message_enter_emailed_code],
  [1080002, m.message_email_verified],
  [1080003, m.message_enter_emailed_code],
  [4000002, m.error_required_field],
  [4000005, m.error_password_not_allowed],
  [4000006, m.error_wrong_credentials],
  [4000007, m.error_email_taken],
  [4000008, m.error_code_invalid],
  [4000012, m.error_recovery_code_used],
  [4000016, m.error_recovery_code_invalid],
  [4000027, m.error_email_taken_other_method],
  [4000028, m.error_email_taken_other_method],
  [4000031, m.error_password_similar_to_email],
  [4000032, m.error_password_too_short],
  [4000033, m.error_password_too_long],
  [4000034, m.error_password_breached],
  [4000039, m.error_password_same_as_before],
  [4000040, m.error_email_invalid],
  [4060006, m.error_code_invalid_or_used],
  [4070006, m.error_code_invalid_or_used]
]);

export function messageText(message: UiText): string | null {
  return messages.get(message.id)?.() ?? (message.type === 'error' ? m.error_unknown() : null);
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
const errors = new Map<string, () => string>([
  ['invalid_identifier', m.error_email_characters],
  ['address_not_accepted', m.error_email_address_not_accepted],
  ['settings_require_email_recovery', m.error_settings_need_recovery],
  ['session_already_available', m.error_already_signed_in],
  ['session_inactive', m.error_settings_need_recovery],
  ['session_refresh_required', m.error_session_refresh_required],
  ['session_aal1_required', m.error_request_expired],
  ['verification_failed', m.error_verification_failed],
  ['verification_unavailable', m.error_verification_unavailable],
  ['security_csrf_violation', m.error_csrf],
  ['consent_forbidden', m.error_consent_forbidden],
  ['invalid_consent_challenge', m.error_request_expired],
  ['invalid_logout_challenge', m.error_logout_invalid]
]);

export function unknownNotice(): Notice {
  return { text: m.error_unknown(), tone: 'error' };
}

// Turnstile이 토큰을 주지 못해 2차 인증 제출을 보내지 못했다
export function verificationUnavailableNotice(): Notice {
  return { text: m.error_verification_unavailable(), tone: 'error' };
}

// 플로우 본문이 아닌 응답(요청 제한, 거부, 연결 실패)의 알림
export function errorNotice(res: AuthResponse): Notice {
  if (res.status === 429) {
    const seconds = Number(res.retryAfter);

    return {
      text:
        seconds > 0 ? m.error_too_many_requests_seconds({ seconds }) : m.error_too_many_requests(),
      tone: 'error'
    };
  }

  if (res.status === 0) return { text: m.error_network(), tone: 'error' };

  // 503 verification_unavailable처럼 문구를 정한 오류는 서버 오류여도 그 문구로 알린다
  return { text: errors.get(res.body.error?.id ?? '')?.() ?? m.error_unknown(), tone: 'error' };
}

// 새 비밀번호 확인 칸의 오류. 문구는 앱(lib/features/auth/presentation/widgets/auth_new_password_fields.dart)과 같다
export function confirmPasswordErrors(password: string, confirm: string): string[] {
  if (!confirm) return [m.error_confirm_password_empty()];

  return confirm === password ? [] : [m.error_confirm_password_mismatch()];
}
