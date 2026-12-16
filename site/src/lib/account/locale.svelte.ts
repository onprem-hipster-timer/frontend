import {
  getLocale,
  getLocaleForUrl,
  isServer,
  overwriteGetLocale,
  setLocale,
  type Locale
} from '#lib/paraglide/runtime.js';

// 계정 화면의 언어. 언어 선택에서 고르면 쿠키(PARAGLIDE_LOCALE)에 두고, 고르지 않았으면 브라우저의 언어를 쓴다(vite.config.ts의 strategy).
// 메시지(m.*)는 부를 때마다 getLocale()을 읽는다. 고른 언어를 상태로 두어, 화면이 입력과 플로우를 그대로 둔 채 새 언어로 다시 그려진다
let chosen = $state<Locale | null>(null);

// Paraglide의 getLocale()은 처음 부를 때 찾은 언어를 쿠키에 써서, 브라우저에서는 쓰지 않는 getLocaleForUrl()로 찾는다
const detected = isServer ? getLocale : () => getLocaleForUrl(location.href);

overwriteGetLocale(() => chosen ?? detected());

export function chooseLocale(locale: Locale) {
  chosen = locale;
  setLocale(locale, { reload: false });
}
