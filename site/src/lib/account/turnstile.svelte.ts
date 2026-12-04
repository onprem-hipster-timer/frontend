// Cloudflare Turnstile 위젯 하나. backend와 auth는 토큰을 한 번만 받으므로 요청마다 새 토큰을 쓴다.
// 위젯 설정과 상태는 앱(lib/core/turnstile/turnstile_web.dart, turnstile_session.dart)과 같고, 상자는 사람이 할 일이 있을 때만 보인다

// 위젯 설정. 값은 문자열, 참거짓, 위젯이 부르는 함수다
type WidgetOptions = Record<string, string | boolean | ((value: string) => boolean | void)>;

type Api = {
  render(container: HTMLElement, options: WidgetOptions): string | undefined;
  reset(widget: string): void;
  remove(widget: string): void;
};

declare global {
  interface Window {
    turnstile?: Api;
  }
}

// 명시적 렌더링으로 불러와 위젯은 정한 칸에만 그린다
const scriptUrl = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';

// 스크립트를 불러오다 멈춘 것으로 보는 시간
const loadTimeout = 20_000;

// Cloudflare 토큰의 수명과, 요청이 닿는 동안 만료되지 않게 남겨 두는 시간
const tokenLifetime = 300_000;

const expiryMargin = 30_000;

// 다시 해도 안 되는 오류 코드(Cloudflare 오류 코드 표의 Retry: No). 그 밖의 코드는 위젯이 다시 시도한다
const finalErrors = new Set(['110100', '110110', '110200', '200100', '400020', '400021', '400070']);

// 칸이 이 폭 이상이면 flexible(칸 폭 × 65), 좁으면 compact(150 × 140)다
export const minFlexibleWidth = 300;

let loading: Promise<Api> | null = null;

// 스크립트를 한 페이지에서 한 번만 불러온다. 실패하면 다음 부름에서 다시 불러온다
function loadApi(): Promise<Api> {
  if (window.turnstile) return Promise.resolve(window.turnstile);

  loading ??= new Promise<Api>((resolve, reject) => {
    const script = document.createElement('script');

    const fail = () => {
      loading = null;
      script.remove();
      reject(new Error('turnstile'));
    };

    const timer = setTimeout(fail, loadTimeout);

    script.src = scriptUrl;
    script.async = true;
    script.addEventListener('load', () => {
      clearTimeout(timer);

      if (window.turnstile) resolve(window.turnstile);
      else fail();
    });
    script.addEventListener('error', () => {
      clearTimeout(timer);
      fail();
    });
    document.head.append(script);
  });

  return loading;
}

// verifying: 불러오거나 확인하는 중, interactive: 사람이 상자 안에서 할 일이 있다, ready: 쓸 토큰이 있다,
// unavailable: 위젯을 불러오지 못했거나 다시 해도 안 되는 오류다. reset으로 다시 불러온다
export type TurnstileStatus = 'verifying' | 'interactive' | 'ready' | 'unavailable';

// 위젯이 토큰을 주지 못했다
export class TurnstileFailure extends Error {
  constructor() {
    super('turnstile unavailable');
  }
}

type Waiter = { resolve: (token: string) => void; reject: (error: TurnstileFailure) => void };

export class Turnstile {
  status = $state<TurnstileStatus>('verifying');

  #siteKey: string;
  #api: Api | null = null;
  #container: HTMLElement | null = null;
  #look: { size: string; theme: string } | null = null;
  #widget: string | null = null;
  #token: { value: string; at: number } | null = null;
  #waiters: Waiter[] = [];

  constructor(siteKey: string) {
    this.#siteKey = siteKey;
  }

  // container에 위젯을 그린다. 크기는 칸의 폭, 색은 페이지의 밝기를 따른다. 돌려준 함수로 지운다
  mount(container: HTMLElement, look: { size: string; theme: string }): () => void {
    this.#container = container;
    this.#look = look;
    this.status = 'verifying';
    this.#render();

    return () => {
      if (this.#widget) this.#api?.remove(this.#widget);

      this.#widget = null;
      this.#container = null;
      this.#fail();
    };
  }

  // 토큰 하나로 요청 하나를 보낸다. 응답이 어떻든 끝나면 위젯이 다시 확인해 다음 요청은 새 토큰을 쓴다
  async send<T>(request: (token: string) => Promise<T>): Promise<T> {
    const token = await this.#next();

    try {
      return await request(token);
    } finally {
      this.reset();
    }
  }

  // 들고 있던 토큰을 버리고 새로 확인한다. 불러오지 못했으면 다시 불러온다
  reset(): void {
    this.#token = null;
    this.status = 'verifying';

    if (this.#widget) this.#api?.reset(this.#widget);
    else this.#render();
  }

  async #render(): Promise<void> {
    const container = this.#container;

    const look = this.#look;

    if (!container || !look || this.#widget) return;

    try {
      this.#api = await loadApi();
    } catch {
      if (container === this.#container) this.#fail();

      return;
    }

    if (container !== this.#container || this.#widget) return;

    this.#widget =
      this.#api.render(container, {
        sitekey: this.#siteKey,
        action: 'guest',
        size: look.size,
        theme: look.theme,
        language: 'ko',
        appearance: 'interaction-only',
        execution: 'render',
        // 위젯이 스스로 다시 시도하고, 만료·시간 초과 뒤에도 스스로 새로 확인한다
        retry: 'auto',
        'refresh-expired': 'auto',
        'refresh-timeout': 'auto',
        // 폼으로 보내지 않고 토큰만 받는다
        'response-field': false,
        callback: (token: string) => this.#onToken(token),
        'error-callback': (code: string) => {
          if (finalErrors.has(String(code))) this.#fail();
          else this.#discard();

          return true;
        },
        'expired-callback': () => this.#discard(),
        'timeout-callback': () => this.#discard(),
        'unsupported-callback': () => this.#fail(),
        'before-interactive-callback': () => {
          this.status = 'interactive';
        },
        'after-interactive-callback': () => {
          if (this.status === 'interactive') this.status = 'verifying';
        }
      }) ?? null;
  }

  // 아직 쓰지 않은 토큰. 없거나 만료가 가까우면 위젯이 새 토큰을 줄 때까지 기다린다. 한 번 준 토큰은 다시 주지 않는다
  #next(): Promise<string> {
    const token = this.#token;

    this.#token = null;

    if (token && Date.now() - token.at < tokenLifetime - expiryMargin) {
      return Promise.resolve(token.value);
    }

    if (token) this.reset();

    if (this.status === 'unavailable') return Promise.reject(new TurnstileFailure());

    return new Promise((resolve, reject) => this.#waiters.push({ resolve, reject }));
  }

  #onToken(token: string): void {
    const waiter = this.#waiters.shift();

    this.status = 'ready';

    if (waiter) waiter.resolve(token);
    else this.#token = { value: token, at: Date.now() };
  }

  #discard(): void {
    this.#token = null;
    this.status = 'verifying';
  }

  #fail(): void {
    this.#token = null;
    this.status = 'unavailable';

    for (const waiter of this.#waiters.splice(0)) waiter.reject(new TurnstileFailure());
  }
}
