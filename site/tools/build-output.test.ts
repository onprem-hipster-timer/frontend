// 빌드한 페이지(build/)와 그 응답 헤더(../vercel.json)를 확인한다. pnpm build가 빌드 뒤에 실행한다.
//
//   node --test tools/build-output.test.ts
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, it } from 'node:test';
import { variables } from '../src/env.ts';

const build = path.resolve(import.meta.dirname, '../build');

const accountPages = readdirSync(path.join(build, 'account')).filter((file) =>
  file.endsWith('.html')
);

const otherPages = readdirSync(build).filter((file) => file.endsWith('.html'));

const noindex = '<meta name="robots" content="noindex"';

// SvelteKit이 페이지가 뜬 뒤 붙이는 화면 읽기 프로그램용 알림 영역의 style. 설치한 SvelteKit의 파일에서 읽는다
const announcerStyle =
  /<div[^>]*id="svelte-announcer"[\s\S]*?style="([^"]+)"/.exec(
    readFileSync(
      path.resolve(
        import.meta.dirname,
        '../node_modules/@sveltejs/kit/src/runtime/components/root.svelte'
      ),
      'utf8'
    )
  )?.[1] ?? '';

// Turnstile 위젯의 스크립트와 프레임(Cloudflare 문서의 Content-Security-Policy)
const turnstile = 'https://challenges.cloudflare.com';

type Route = { src?: string; headers?: Record<string, string> };

const routes: Route[] = JSON.parse(
  readFileSync(path.resolve(import.meta.dirname, '../../vercel.json'), 'utf8')
).routes;

const cspRoutes = routes.filter((route) => route.headers?.['Content-Security-Policy']);

// 계정 화면의 정책과, 인증 앱 QR 코드(data: 그림)를 보이는 2차 인증 화면의 정책
const [accountRoute, twoFactorRoute] = cspRoutes;

const policy = accountRoute?.headers?.['Content-Security-Policy'] ?? '';

const twoFactorPolicy = twoFactorRoute?.headers?.['Content-Security-Policy'] ?? '';

// Vercel은 src를 주소 전체에 맞춰 본다
function matches(route: Route, pathname: string): boolean {
  return new RegExp(`^${route.src}$`).test(pathname);
}

function directive(name: string, from = policy): string[] {
  const found = from
    .split(';')
    .map((part) => part.trim().split(/\s+/))
    .find(([key]) => key === name);

  return found?.slice(1) ?? [];
}

function read(page: string): string {
  return readFileSync(path.join(build, page), 'utf8');
}

function sha256(text: string): string {
  return `'sha256-${createHash('sha256').update(text).digest('base64')}'`;
}

async function configured(name: keyof typeof variables): Promise<string> {
  const result = await variables[name].schema['~standard'].validate(process.env[name]);

  assert.ok('value' in result);

  return String(result.value);
}

describe('계정 화면', () => {
  it('아홉 화면을 모두 만든다', () => {
    assert.deepEqual(
      accountPages.toSorted(),
      [
        'connected-apps.html',
        'consent.html',
        'error.html',
        'login.html',
        'registration.html',
        'recovery.html',
        'settings.html',
        'two-factor.html',
        'verification.html'
      ].toSorted()
    );
  });

  for (const page of accountPages) {
    it(`account/${page}에는 인라인 스크립트가 없고 시작 스크립트 파일과 noindex가 있다`, () => {
      const html = read(`account/${page}`);

      const name = path.basename(page, '.html');

      assert.doesNotMatch(html, /<script(?![^>]*\ssrc=)[^>]*>/);
      assert.ok(html.includes(`<script src="/account/${name}.start.js"></script>`));
      assert.ok(existsSync(path.join(build, 'account', `${name}.start.js`)));
      assert.ok(html.includes(noindex));
      assert.doesNotMatch(html, /http-equiv="Content-Security-Policy"/);
    });
  }
});

describe('계정 화면의 스타일', () => {
  it('계정 화면이 싣는 CSS는 data: 주소로 글꼴이나 그림을 넣지 않는다', () => {
    const sheets = new Set(
      accountPages.flatMap((page) =>
        [...read(`account/${page}`).matchAll(/href="(\/_app\/[^"]+\.css)"/g)].map(
          ([, href]) => href
        )
      )
    );

    assert.ok(sheets.size > 0);

    for (const sheet of sheets) assert.doesNotMatch(read(sheet), /url\(\s*["']?data:/);
  });
});

describe('계정 화면이 아닌 페이지', () => {
  it('랜딩과 약관 페이지를 찾는다', () => {
    assert.ok(otherPages.includes('index.html') && otherPages.includes('privacy.html'));
  });

  for (const page of otherPages) {
    it(`${page}에는 noindex와 시작 스크립트 파일이 없다`, () => {
      const html = read(page);

      assert.ok(!html.includes(noindex));
      assert.ok(!html.includes('.start.js'));
      assert.doesNotMatch(html, /http-equiv="Content-Security-Policy"/);
    });
  }
});

// href·src·srcset 가운데 /, #, 스킴으로 시작하지 않는 주소와 그 위치
function relativeUrls(html: string): { at: number; url: string }[] {
  return [...html.matchAll(/\s(href|src|srcset)="([^"]*)"/g)].flatMap((match) =>
    (match[1] === 'srcset' ? (match[2] ?? '').split(',') : [match[2] ?? ''])
      .map((candidate) => candidate.trim().split(/\s+/)[0] ?? '')
      .filter((url) => url !== '' && !/^([a-z][a-z\d+.-]*:|[/#])/i.test(url))
      .map((url) => ({ at: match.index, url }))
  );
}

// 랜딩은 앱 주소(/meetings/42 등)로, 다른 페이지는 끝에 /가 붙은 주소(/demo/ 등)로도 열린다(../vercel.json)
describe('상대 주소', () => {
  it('랜딩이 상대 주소로 부르는 파일을 찾는다', () => {
    assert.ok(relativeUrls(read('index.html')).length > 0);
  });

  for (const page of [...otherPages, ...accountPages.map((file) => `account/${file}`)]) {
    it(`어느 주소로 열어도 ${page}의 상대 주소는 사이트 맨 위(/)에서 찾는다`, () => {
      const html = read(page);

      const base = html.indexOf('<base href="/"');

      for (const { at, url } of relativeUrls(html)) {
        assert.ok(base !== -1 && base < at, `${url} 앞에 <base href="/">가 없다`);
      }
    });
  }
});

describe('계정 화면의 Content-Security-Policy 헤더(vercel.json)', () => {
  it('정책을 붙이는 규칙은 계정 화면과 2차 인증 화면 둘이고, 2차 인증 화면만 data: 그림을 더 받는다', () => {
    assert.equal(cspRoutes.length, 2);
    assert.deepEqual(directive('img-src'), ["'self'"]);
    assert.deepEqual(directive('img-src', twoFactorPolicy), ["'self'", 'data:']);
    assert.equal(twoFactorPolicy, policy.replace("img-src 'self';", "img-src 'self' data:;"));
  });

  it('계정 화면과 그 시작 스크립트에는 정책이 하나씩 붙고, data: 그림은 2차 인증 화면에만 허용한다', () => {
    for (const page of accountPages) {
      const name = path.basename(page, '.html');

      for (const pathname of [`/account/${name}`, `/account/${name}/`]) {
        const matched = cspRoutes.filter((route) => matches(route, pathname));

        assert.deepEqual(
          matched,
          [name === 'two-factor' ? twoFactorRoute : accountRoute],
          pathname
        );
      }

      assert.deepEqual(
        cspRoutes.filter((route) => matches(route, `/account/${name}.start.js`)),
        [accountRoute]
      );
    }

    for (const pathname of ['/', '/demo', '/meet', '/privacy', '/accounting', '/x/account/login']) {
      assert.ok(!cspRoutes.some((route) => matches(route, pathname)), pathname);
    }
  });

  it('스크립트는 이 사이트의 파일과 Turnstile 위젯만 허용한다', () => {
    assert.deepEqual(directive('default-src'), ["'none'"]);
    assert.deepEqual(directive('script-src'), ["'self'", turnstile]);
    assert.doesNotMatch(policy, /unsafe-inline|unsafe-eval/);
  });

  it('프레임은 Turnstile 위젯만 허용한다', () => {
    assert.deepEqual(directive('frame-src'), [turnstile]);
  });

  it('인라인 style 속성은 계정 화면에 있는 것과 SvelteKit의 알림 영역 것만 해시로 허용한다', () => {
    const styles = new Set<string>();

    for (const page of accountPages) {
      for (const [, style] of read(`account/${page}`).matchAll(/\sstyle="([^"]*)"/g)) {
        styles.add(sha256(style));
      }
    }

    styles.add(sha256(announcerStyle));

    assert.deepEqual(directive('style-src'), ["'self'", "'unsafe-hashes'", ...styles]);
  });

  it('요청은 빌드한 계정 화면이 쓰는 auth 주소와 backend 주소로만 보낸다', async () => {
    assert.deepEqual(directive('connect-src'), [
      await configured('AUTH_PUBLIC_URL'),
      await configured('API_BASE_URL')
    ]);
  });

  it('다른 사이트의 프레임 안에 표시되지 않는다', () => {
    assert.deepEqual(directive('frame-ancestors'), ["'none'"]);
  });
});
