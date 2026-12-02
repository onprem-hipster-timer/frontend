import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { describe, expect, it } from 'vitest';

// 페이지가 그대로 싣는 static/landing/state.js를 브라우저 대신 빈 전역에서 돌린다
const source = readFileSync(new URL('../../../static/landing/state.js', import.meta.url), 'utf8');

type Momeet = {
  hasSession: boolean;
  isLanding: boolean;
  isLandingHash: (hash: string) => boolean;
  flutterReady: boolean;
};

type Page = { window: { __momeet?: Momeet } };

function open(hash: string, storedKeys: string[]): Momeet {
  const page: Page = { window: {} };

  const globals = {
    window: Object.assign(page.window, { location: { hash } }),
    localStorage: { getItem: (key: string) => (storedKeys.includes(key) ? 'stored' : null) }
  };

  runInNewContext(source, globals);

  if (page.window.__momeet === undefined)
    throw new Error('state.js가 window.__momeet을 두지 않았다');

  return page.window.__momeet;
}

const sessionKey = 'FlutterSecureStorage.momeet.oauth_tokens';

const oldSessionKeys = [
  'FlutterSecureStorage.momeet.session_token',
  'flutter.momeet.session_token'
];

describe('static/landing/state.js', () => {
  it('저장된 세션 없이 첫 화면을 열면 랜딩을 보인다', () => {
    expect(open('', []).isLanding).toBe(true);
    expect(open('#/', []).isLanding).toBe(true);
  });

  it('저장된 세션이 있으면 첫 화면에서 랜딩 대신 앱을 연다', () => {
    const momeet = open('', [sessionKey]);

    expect(momeet.hasSession).toBe(true);
    expect(momeet.isLanding).toBe(false);
  });

  it('쓰지 않는 세션 키만 남아 있으면 세션이 없는 것으로 보고 랜딩을 보인다', () => {
    const momeet = open('#/', oldSessionKeys);

    expect(momeet.hasSession).toBe(false);
    expect(momeet.isLanding).toBe(true);
  });

  it('로그인 콜백 주소로 열면 세션이 없어도 랜딩 대신 앱을 연다', () => {
    expect(open('#/oauth/callback?code=c1&state=s1', []).isLanding).toBe(false);
  });

  it('세션이 있어도 /#/landing으로 열면 랜딩을 보인다', () => {
    expect(open('#/landing', [sessionKey]).isLanding).toBe(true);
    expect(open('#/landing/', [sessionKey]).isLanding).toBe(true);
  });

  it('앱 화면 주소로 열면 세션이 없어도 랜딩을 보이지 않는다', () => {
    expect(open('#/login', []).isLanding).toBe(false);
    expect(open('#/landingpage', []).isLanding).toBe(false);
  });

  it('처음에는 앱이 아직 뜨지 않은 상태다', () => {
    expect(open('', []).flutterReady).toBe(false);
  });

  it('주소가 바뀐 뒤 랜딩 여부를 같은 기준으로 다시 판단한다', () => {
    const momeet = open('#/login', []);

    expect(momeet.isLandingHash('')).toBe(true);
    expect(momeet.isLandingHash('#/mypage')).toBe(false);
  });
});
