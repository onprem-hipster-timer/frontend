import { describe, expect, it } from 'vitest';
import { moveStartScript } from './csp';

const page = `<!doctype html>
<html lang="ko">
  <body><div style="display: contents"><main></main>
    <script>
      const element = document.currentScript.parentElement;
    </script>
  </div></body>
</html>`;

describe('moveStartScript', () => {
  it('인라인 시작 스크립트를 같은 자리의 src 스크립트로 바꾼다', () => {
    const { html } = moveStartScript(page, '/account/login.start.js');

    expect(html).toContain(
      '<main></main>\n    <script src="/account/login.start.js"></script>\n  </div>'
    );
    expect(html).not.toMatch(/<script>/);
  });

  it('옮긴 스크립트의 내용을 그대로 돌려준다', () => {
    expect(moveStartScript(page, '/account/login.start.js').script).toBe(
      '\n      const element = document.currentScript.parentElement;\n    '
    );
  });

  it('src 스크립트는 모듈로 바꾸지 않는다', () => {
    expect(moveStartScript(page, '/account/login.start.js').html).not.toContain('type=');
  });

  it('인라인 스크립트가 없으면 오류를 낸다', () => {
    expect(() => moveStartScript('<body></body>', '/account/login.start.js')).toThrow();
  });

  it('인라인 스크립트가 둘이면 오류를 낸다', () => {
    expect(() =>
      moveStartScript(`${page}<script>other()</script>`, '/account/login.start.js')
    ).toThrow();
  });
});
