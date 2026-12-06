import DOMPurify from 'dompurify';
import { Marked } from 'marked';

// 제목 앞의 번호(5., 1.5.)로 만든 id(s5, s1-5). 제목 글을 고쳐도 같은 주소로 간다. 번호가 없으면 null
export function sectionId(text: string): string | null {
  const match = /^(\d+(?:\.\d+)*)\.(?!\d)/.exec(text);

  return match ? `s${match[1].replaceAll('.', '-')}` : null;
}

// 법적 문서의 마크다운을 정리한 HTML로 바꾼다. 같은 번호의 제목이 여럿이면 앞의 제목만 id를 받는다
export function renderLegalMarkdown(markdown: string): string {
  const used = new Set<string>();

  const marked = new Marked({
    renderer: {
      heading({ tokens, depth, text }) {
        const id = sectionId(text);
        const body = this.parser.parseInline(tokens);

        if (!id || used.has(id)) return `<h${depth}>${body}</h${depth}>\n`;

        used.add(id);

        return `<h${depth} id="${id}">${body}</h${depth}>\n`;
      }
    }
  });

  // 외부에서 읽은 내용이므로 정리한 HTML만 넣는다
  return DOMPurify.sanitize(marked.parse(markdown, { async: false }));
}
