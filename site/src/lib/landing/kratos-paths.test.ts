import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import { describe, expect, it } from 'vitest';

// 페이지가 그대로 싣는 static/landing/kratos-paths.js를 브라우저 대신 빈 전역에서 돌린다
const source = readFileSync(
  new URL('../../../static/landing/kratos-paths.js', import.meta.url),
  'utf8'
);

type Visit = {
  // history.replaceState로 바꾼 주소
  rewritten: string | null;
  // location.replace로 옮겨 간 주소
  left: string | null;
};

function open(pathname: string, search: string, hash: string): Visit {
  const visit: Visit = { rewritten: null, left: null };

  const window = {
    location: {
      pathname,
      search,
      hash,
      replace: (url: string) => {
        visit.left = url;
      }
    },
    addEventListener: () => {}
  };

  const history = {
    replaceState: (_state: null, _title: string, url: string) => {
      visit.rewritten = url;
    }
  };

  runInNewContext(source, { window, history });

  return visit;
}

describe('static/landing/kratos-paths.js', () => {
  it('/login 주소를 쿼리째 앱의 해시 주소로 바꾼다', () => {
    expect(open('/login', '?redirect=%2Ftodo', '').rewritten).toBe('/#/login?redirect=%2Ftodo');
  });

  it('인증 서버가 돌려보낸 로그인 콜백을 쿼리째 앱의 해시 주소로 바꿔 앱이 뜨게 한다', () => {
    expect(open('/oauth/callback', '?code=c1&state=s1', '').rewritten).toBe(
      '/#/oauth/callback?code=c1&state=s1'
    );
    expect(open('/oauth/callback', '?error=access_denied&state=s1', '').rewritten).toBe(
      '/#/oauth/callback?error=access_denied&state=s1'
    );
  });

  it('콜백과 비슷하지만 다른 경로는 바꾸지 않는다', () => {
    expect(open('/oauth/callback/x', '?code=c1', '').rewritten).toBeNull();
    expect(open('/oauth', '?code=c1', '').rewritten).toBeNull();
  });

  it('앱에 없는 로그인 관련 경로와 계정 화면 경로는 그대로 둔다', () => {
    for (const path of ['/signup', '/verification', '/forgot-password', '/auth-error']) {
      expect(open(path, '?flow=abc', '').rewritten).toBeNull();
    }

    expect(open('/account/login', '?login_challenge=x', '').rewritten).toBeNull();
  });

  it('모임 공유 링크를 앱의 모임 화면 주소로 바꾼다', () => {
    expect(open('/meetings/42', '', '').rewritten).toBe('/#/meetings/42');
  });

  it('끝에 /가 붙은 /demo/로 와도 체험하기 화면 주소로 바꾼다', () => {
    expect(open('/demo/', '', '').rewritten).toBe('/#/demo');
  });

  it('해시가 이미 있으면 주소를 바꾸지 않는다', () => {
    expect(open('/login', '', '#/signup').rewritten).toBeNull();
  });

  it('앱이 모르는 경로는 그대로 둔다', () => {
    expect(open('/meetings/42/edit', '', '').rewritten).toBeNull();
    expect(open('/', '', '').rewritten).toBeNull();
  });

  it('해시로 쓴 모임 소개 주소는 쿼리째 정적 페이지 /meet로 보낸다', () => {
    expect(open('/', '', '#/meet?ref=kakao').left).toBe('/meet?ref=kakao');
    expect(open('/', '?ref=qr', '#/meet/').left).toBe('/meet?ref=qr');
  });

  it('모임 화면 해시 주소는 모임 소개로 보내지 않는다', () => {
    const visit = open('/', '', '#/meetings');

    expect(visit.left).toBeNull();
    expect(visit.rewritten).toBeNull();
  });
});
