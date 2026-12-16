// Kratos 플로우를 쓰는 화면(로그인, 회원가입, 이메일 인증, 계정 복구, 설정 변경)의 상태
import { offersGoogle, safeTarget, type Flow } from './auth';
import {
  expiredNotice,
  flowMessages,
  type FieldErrors,
  type Notice,
  type Outcome
} from './outcome';

export class FlowScreen {
  flow = $state<Flow | null>(null);
  notice = $state<Notice | null>(null);
  fieldErrors = $state<FieldErrors>({});
  // 요청을 보내는 중이거나 다른 주소로 가는 중
  busy = $state(false);

  #startingGoogle = $state(false);

  #fields: string[];
  #restart: () => Promise<void>;
  #leaving = false;

  // fields는 화면에 보이는 칸의 이름(Kratos node의 name), restart는 플로우를 새로 만드는 함수
  constructor(fields: string[], restart: () => Promise<void>) {
    this.#fields = fields;
    this.#restart = restart;
  }

  // 플로우를 받기 전이거나 요청 중이면 제출할 수 없다
  get disabled(): boolean {
    return this.busy || this.flow === null;
  }

  // 요청 하나를 보낸다. 이미 보내는 중이면 무시한다
  async run(task: () => Promise<void>): Promise<void> {
    if (this.busy) return;

    this.busy = true;

    try {
      await task();
    } finally {
      // 다른 주소로 가는 동안에는 다시 누를 수 없게 둔다
      this.busy = this.#leaving;
    }
  }

  // Google 버튼의 상태. 플로우를 받는 동안은 켜졌는지 몰라 waiting, 플로우가 Google을 제공하지 않으면 null이다
  get google(): 'idle' | 'waiting' | 'starting' | null {
    if (this.#startingGoogle) return 'starting';

    if (this.flow) return offersGoogle(this.flow) ? 'idle' : null;

    return this.busy ? 'waiting' : null;
  }

  // Google로 넘어가는 요청을 보낸다. Google로 가는 동안 버튼은 진행 표시다
  startGoogle(task: () => Promise<void>): Promise<void> {
    return this.run(async () => {
      this.#startingGoogle = true;

      try {
        await task();
      } finally {
        this.#startingGoogle = this.#leaving;
      }
    });
  }

  async apply(outcome: Outcome): Promise<void> {
    if (outcome.kind === 'go') {
      const target = safeTarget(outcome.url, location.href);

      if (target) {
        this.#leaving = true;

        if (outcome.replace) location.replace(target);
        else location.assign(target);
      }
    } else if (outcome.kind === 'flow') {
      this.flow = outcome.flow;
      ({ notice: this.notice, fieldErrors: this.fieldErrors } = flowMessages(
        outcome.flow,
        this.#fields
      ));
    } else if (outcome.kind === 'expired') {
      await this.#restart();

      // 새 플로우도 만들지 못했으면 그 오류를 둔다
      if (this.notice?.tone !== 'error') this.notice = expiredNotice();
    } else {
      this.notice = outcome.notice;
      this.fieldErrors = {};
    }
  }
}

// 화면의 입력 칸이 바뀐 뒤 새 화면의 첫 칸(칸이 없으면 첫 버튼 링크)으로 옮긴다
export function focusFirstField(): void {
  document
    .querySelector<HTMLElement>('main input:not([hidden]), main a[data-slot=button]')
    ?.focus();
}
