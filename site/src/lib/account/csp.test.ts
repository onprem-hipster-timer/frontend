import { createHash } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { withAccountCsp } from './csp';

const page = `<!doctype html>
<html lang="ko">
  <head>
    <meta charset="utf-8" />
  </head>
  <body><div style="display: contents"><script>
    kit.start();
  </script></div></body>
</html>`;

function policyOf(html: string): string {
  return /http-equiv="Content-Security-Policy" content="([^"]*)"/.exec(html)?.[1] ?? '';
}

describe('withAccountCsp', () => {
  it('요청할 수 있는 곳을 auth 주소 하나로 정한다', () => {
    expect(policyOf(withAccountCsp('/account/login', page, 'https://auth.example.com'))).toContain(
      'connect-src https://auth.example.com;'
    );
  });

  it('페이지의 인라인 시작 스크립트는 해시로만 허용한다', () => {
    const hash = createHash('sha256').update('\n    kit.start();\n  ').digest('base64');

    const policy = policyOf(withAccountCsp('/account/login', page, 'https://auth.example.com'));

    expect(policy).toContain(`script-src 'self' 'sha256-${hash}';`);
    expect(policy).not.toContain('unsafe-inline');
  });

  it('정책을 charset 바로 뒤, 스크립트보다 앞에 넣는다', () => {
    const html = withAccountCsp('/account/login', page, 'https://auth.example.com');

    expect(html.indexOf('Content-Security-Policy')).toBeGreaterThan(html.indexOf('charset'));
    expect(html.indexOf('Content-Security-Policy')).toBeLessThan(html.indexOf('<script>'));
  });

  it('인라인 스크립트가 없으면 이 사이트의 파일만 허용한다', () => {
    const policy = policyOf(
      withAccountCsp('/account/login', '<meta charset="utf-8" />', 'https://a.example.com')
    );

    expect(policy).toContain("script-src 'self';");
  });

  it('인라인 style 속성은 페이지에 있는 것과 SvelteKit의 알림 영역 것만 해시로 허용한다', () => {
    const contents = createHash('sha256').update('display: contents').digest('base64');

    const announcer = 'sha256-S8qMpvofolR8Mpjy4kQvEm7m1q8clzU4dfDH0AmvZjo=';

    expect(policyOf(withAccountCsp('/account/login', page, 'https://auth.example.com'))).toContain(
      `style-src 'self' 'unsafe-hashes' 'sha256-${contents}' '${announcer}';`
    );
  });

  it.each([
    '/account/login',
    '/account/registration',
    '/account/recovery',
    '/account/verification',
    '/account/settings',
    '/account/consent',
    '/account/error'
  ])('계정 화면 %s에는 정책을 넣는다', (pathname) => {
    expect(policyOf(withAccountCsp(pathname, page, 'https://auth.example.com'))).toContain(
      "default-src 'none'"
    );
  });

  it.each(['/', '/demo', '/meet', '/timer', '/privacy', '/terms', '/trust', '/accounting'])(
    '계정 화면이 아닌 %s는 바꾸지 않는다',
    (pathname) => {
      expect(withAccountCsp(pathname, page, 'https://auth.example.com')).toBe(page);
    }
  );
});
