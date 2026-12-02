// 빌드한 페이지(build/)를 확인한다. pnpm build가 빌드 뒤에 실행한다.
//
//   node --test tools/build-output.test.ts
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, it } from 'node:test';

const build = path.resolve(import.meta.dirname, '../build');

const accountPages = readdirSync(path.join(build, 'account')).map((file) => `account/${file}`);

const otherPages = readdirSync(build).filter((file) => file.endsWith('.html'));

const csp = /<meta http-equiv="Content-Security-Policy" content="([^"]*)"/;

const noindex = '<meta name="robots" content="noindex"';

function read(page: string): string {
  return readFileSync(path.join(build, page), 'utf8');
}

describe('계정 화면', () => {
  it('일곱 화면을 모두 만든다', () => {
    assert.deepEqual(accountPages.toSorted(), [
      'account/consent.html',
      'account/error.html',
      'account/login.html',
      'account/recovery.html',
      'account/registration.html',
      'account/settings.html',
      'account/verification.html'
    ]);
  });

  for (const page of accountPages) {
    it(`${page}에는 Content-Security-Policy와 noindex가 있다`, () => {
      const html = read(page);

      const policy = csp.exec(html)?.[1] ?? '';

      assert.match(policy, /default-src 'none'/);
      assert.match(policy, /connect-src https?:\/\/[^;]+;/);
      assert.doesNotMatch(policy, /unsafe-inline/);
      assert.ok(html.includes(noindex));
    });
  }
});

describe('계정 화면이 아닌 페이지', () => {
  it('랜딩과 약관 페이지를 찾는다', () => {
    assert.ok(otherPages.includes('index.html') && otherPages.includes('privacy.html'));
  });

  for (const page of otherPages) {
    it(`${page}에는 Content-Security-Policy와 noindex가 없다`, () => {
      const html = read(page);

      assert.doesNotMatch(html, csp);
      assert.ok(!html.includes(noindex));
    });
  }
});
