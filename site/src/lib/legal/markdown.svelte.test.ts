import { afterEach, describe, expect, it, vi } from 'vitest';
import { render } from 'vitest-browser-svelte';
import DocPage from '../../routes/[doc]/+page.svelte';
import { renderLegalMarkdown } from './markdown';

// 문자열 HTML을 요소로 읽는다
function parse(html: string) {
  const box = document.createElement('div');

  box.innerHTML = html;

  return box;
}

describe('renderLegalMarkdown', () => {
  it('번호로 시작하는 제목에 번호로 만든 id를 주고, 번호가 없는 제목에는 주지 않는다', () => {
    const box = parse(
      renderLegalMarkdown(
        '# 개인정보처리방침\n\n## 5. 제3자 제공\n\n### 1.5. 다른 앱\n\n## 제4조 (목적)'
      )
    );

    expect(
      [...box.querySelectorAll('h1, h2, h3')].map((h) => [h.tagName, h.id, h.textContent])
    ).toEqual([
      ['H1', '', '개인정보처리방침'],
      ['H2', 's5', '5. 제3자 제공'],
      ['H3', 's1-5', '1.5. 다른 앱'],
      ['H2', '', '제4조 (목적)']
    ]);
  });

  it('같은 번호의 제목이 둘이면 앞의 제목에만 id를 준다', () => {
    const box = parse(renderLegalMarkdown('## 5. 앞\n\n## 5. 뒤'));

    expect([...box.querySelectorAll('h2')].map((h) => h.id)).toEqual(['s5', '']);
  });

  it('렌더할 때마다 같은 번호를 처음부터 다시 센다', () => {
    renderLegalMarkdown('## 5. 앞');

    expect(parse(renderLegalMarkdown('## 5. 앞')).querySelector('h2')?.id).toBe('s5');
  });

  it('제목 안의 서식은 그대로 두고 id는 번호로만 만든다', () => {
    const h2 = parse(renderLegalMarkdown('## 5. **제3자** 제공')).querySelector('h2');

    expect(h2?.id).toBe('s5');
    expect(h2?.innerHTML).toBe('5. <strong>제3자</strong> 제공');
  });

  it('제목 끝에 {#이름}을 적어도 id로 쓰지 않고 글자로 둔다', () => {
    const h2 = parse(renderLegalMarkdown('## 개인정보 {#custom}')).querySelector('h2');

    expect(h2?.id).toBe('');
    expect(h2?.textContent).toBe('개인정보 {#custom}');
  });

  it('본문에 직접 쓴 HTML은 정리기를 거쳐 스크립트와 javascript: 주소를 빼고, 문서 속성과 겹치는 id를 뺀다', () => {
    const box = parse(
      renderLegalMarkdown(
        '<a id="s5" href="javascript:alert(1)" onclick="x()">앞</a>\n\n<h2 id="cookie">겹침</h2>\n\n<script>x()</script>'
      )
    );

    const link = box.querySelector('a');

    expect(link?.id).toBe('s5');
    expect(link?.getAttribute('href')).toBeNull();
    expect(link?.getAttribute('onclick')).toBeNull();
    expect(box.querySelector('h2')?.id).toBe('');
    expect(box.querySelector('script')).toBeNull();
  });
});

describe('법적 문서 화면', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
    history.replaceState(null, '', location.pathname);
  });

  function serveGist(markdown: string) {
    vi.stubGlobal(
      'fetch',
      async () =>
        new Response(
          JSON.stringify({
            files: { 'privacy.md': { filename: 'privacy.md', content: markdown } },
            updated_at: '2026-12-01T00:00:00Z'
          })
        )
    );
  }

  const data = { title: '개인정보처리방침', description: '', gist: 'g1' };

  it('주소의 #s5가 가리키는 제목을 문서를 읽은 뒤 화면으로 가져온다', async () => {
    serveGist('# 방침\n\n## 1. 처음\n\n## 5. 제3자 제공\n\n본문');
    history.replaceState(null, '', `${location.pathname}#s5`);

    const scrolled = vi.spyOn(Element.prototype, 'scrollIntoView');

    // SAFETY: 이 화면이 읽는 data 필드만 준다
    const screen = await render(DocPage, { data } as never);

    const heading = screen.getByRole('heading', { name: '5. 제3자 제공' });

    await expect.element(heading).toHaveAttribute('id', 's5');
    await vi.waitFor(() => expect(scrolled.mock.contexts).toContain(heading.element()));
  });

  it('주소의 #이 깨진 글자여도 문서를 보이고 움직이지 않는다', async () => {
    serveGist('# 방침\n\n## 1. 처음');
    history.replaceState(null, '', `${location.pathname}#%E0"]`);

    const scrolled = vi.spyOn(Element.prototype, 'scrollIntoView');

    // SAFETY: 이 화면이 읽는 data 필드만 준다
    const screen = await render(DocPage, { data } as never);

    await expect.element(screen.getByRole('heading', { name: '1. 처음' })).toBeVisible();
    expect(scrolled).not.toHaveBeenCalled();
  });

  it('주소의 #이 문서 안의 요소를 가리키지 않으면 움직이지 않는다', async () => {
    serveGist('# 방침\n\n## 1. 처음');
    history.replaceState(null, '', `${location.pathname}#s9`);

    const scrolled = vi.spyOn(Element.prototype, 'scrollIntoView');

    // SAFETY: 이 화면이 읽는 data 필드만 준다
    const screen = await render(DocPage, { data } as never);

    await expect.element(screen.getByRole('heading', { name: '1. 처음' })).toBeVisible();
    expect(scrolled).not.toHaveBeenCalled();
  });
});
