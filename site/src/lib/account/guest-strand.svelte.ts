// 로그인 화면의 게스트 참여 상태: 이름 → 비밀번호 → 들어가기. 이름 칸을 벗어나면 그 이름을 찾고,
// 처음 쓰는 이름이면 비밀번호를 바꾸거나 찾을 수 없다고 알린다. 들어가기는 찾기 → (처음이면) 만들기 → 로그인 제출이다.
// 단계마다 Turnstile의 새 토큰을 쓴다. 순서는 앱(lib/features/meeting/presentation/widgets/meeting_guest_form.dart)과 같고,
// 약관 동의는 로그인한 뒤 앱에서 받는다
import { submitFlow, type Flow } from './auth';
import {
  apiRefusal,
  createGuest,
  guestName,
  guestNameError,
  guestPasswordError,
  loginRefusal,
  lookupGuest,
  newGuestPasswordError,
  refusalText,
  type GuestRefusal
} from './guest';
import { settle, type Outcome } from './outcome';
import { signedInGo } from './steps';
import { TurnstileFailure, type Turnstile } from './turnstile.svelte';

// 찾은 이름. handle이 없으면 처음 쓰는 이름이다
type Found = { name: string; handle: string | null };

export class GuestStrand {
  name = $state('');
  password = $state('');
  nameErrors = $state<string[]>([]);
  passwordErrors = $state<string[]>([]);
  // 폼 아래의 거절 안내
  message = $state<string | null>(null);
  // 이름을 찾는 중
  checking = $state(false);

  #found = $state<Found | null>(null);
  #lookup: { name: string; result: Promise<Found | null> } | null = null;
  readonly meeting: string;
  #turnstile: Turnstile;
  #fetcher: typeof fetch;

  constructor(meeting: string, turnstile: Turnstile, fetcher: typeof fetch) {
    this.meeting = meeting;
    this.#turnstile = turnstile;
    this.#fetcher = fetcher;
  }

  // 지금 이름이 이미 참여한 이름(known)인지 처음 쓰는 이름(new)인지. 찾기 전이거나 이름을 고쳤으면 null
  get kind(): 'known' | 'new' | null {
    const found = this.#current();

    if (!found) return null;

    return found.handle ? 'known' : 'new';
  }

  // 이름을 찾는다. 같은 이름을 찾는 중이면 그 결과를 기다리고, 이미 찾았으면 다시 찾지 않는다. 찾지 못하면 알리고 null이다
  find(): Promise<Found | null> {
    const name = guestName(this.name);

    if (guestNameError(name)) return Promise.resolve(null);

    const current = this.#current();

    if (current) return Promise.resolve(current);

    if (this.#lookup?.name === name) return this.#lookup.result;

    this.message = null;
    this.checking = true;

    const result = this.#send((token) => lookupGuest(this.#fetcher, this.meeting, name, token))
      .then((res) => {
        if (!res) return null;

        const typed = guestName(this.name) === name;

        if (res.status !== 200) {
          if (typed) this.message = refusalText(apiRefusal(res), res.retryAfter);

          return null;
        }

        const found = { name, handle: res.body.handle ?? null };

        if (typed) this.#found = found;

        return found;
      })
      .finally(() => {
        if (this.#lookup?.name !== name) return;

        this.#lookup = null;
        this.checking = false;
      });

    this.#lookup = { name, result };

    return result;
  }

  // 들어가기. 로그인 제출까지 갔으면 그 결과를 돌려주고, 그 전에 멈췄으면 null이다.
  // 비밀번호가 틀렸거나 거절되었으면 플로우 본문(새 csrf_token)을 돌려주므로 화면은 그 플로우로 계속한다
  async enter(flow: Flow): Promise<Outcome | null> {
    const name = guestName(this.name);

    this.nameErrors = [guestNameError(name)].filter((error) => error !== null);
    this.passwordErrors = [guestPasswordError(this.password)].filter((error) => error !== null);
    this.message = null;

    if (this.nameErrors.length > 0 || this.passwordErrors.length > 0) return null;

    const found = await this.find();

    if (!found || found.name !== guestName(this.name)) return null;

    const password = this.password.normalize('NFC');

    let handle = found.handle;

    if (!handle) {
      const problem = newGuestPasswordError(password);

      if (problem) {
        this.passwordErrors = [problem];

        return null;
      }

      const created = await this.#send((token) =>
        createGuest(this.#fetcher, this.meeting, name, password, token)
      );

      if (!created) return null;

      if (created.status !== 201 || !created.body.handle) {
        const refusal = apiRefusal(created);

        if (refusal === 'name-taken') {
          // 그 사이 같은 이름이 생겼다. 다시 찾으면 이미 참여한 이름으로 바뀌어 비밀번호로 들어갈 수 있다
          this.#found = null;
          await this.find();
        } else {
          this.#refuse(refusal, created.retryAfter);
        }

        return null;
      }

      handle = created.body.handle;
      // 다시 시도하면 만들지 않고 로그인만 한다
      this.#found = { name, handle };
    }

    const signedIn = handle;

    const res = await this.#send((token) =>
      submitFlow(this.#fetcher, flow, { method: 'password', identifier: signedIn, password }, token)
    );

    if (!res) return null;

    const outcome = signedInGo(settle(res));

    if (outcome.kind === 'go' || outcome.kind === 'expired') return outcome;

    this.#refuse(loginRefusal(res), res.retryAfter);

    return outcome.kind === 'flow' ? outcome : null;
  }

  #current(): Found | null {
    return this.#found?.name === guestName(this.name) ? this.#found : null;
  }

  // 위젯이 토큰을 주지 못하면 보내지 않고 지금 확인할 수 없다고 알린다. 그때는 null이다
  async #send<T>(request: (token: string) => Promise<T>): Promise<T | null> {
    try {
      return await this.#turnstile.send(request);
    } catch (error) {
      if (!(error instanceof TurnstileFailure)) throw error;

      this.message = refusalText('verification-unavailable');

      return null;
    }
  }

  #refuse(refusal: GuestRefusal, retryAfter: string | null = null): void {
    const text =
      refusal === 'invalid-password'
        ? (newGuestPasswordError(this.password) ?? refusalText(refusal))
        : refusalText(refusal, retryAfter);

    if (refusal === 'wrong-password' || refusal === 'invalid-password') {
      this.passwordErrors = [text];
    } else {
      this.message = text;
    }
  }
}
