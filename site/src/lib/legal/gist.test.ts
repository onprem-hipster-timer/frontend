import { describe, expect, it } from 'vitest';
import { readGistMarkdown } from './gist';

type GistJson = {
  files?: Record<string, { filename: string; content: string }>;
  updated_at?: string;
};

function answer(status: number, body: GistJson): typeof fetch {
  return async () => new Response(JSON.stringify(body), { status });
}

describe('readGistMarkdown', () => {
  it('Gist에 여러 파일이 있으면 .md 파일의 내용을 읽는다', async () => {
    const gist = {
      files: {
        'notes.txt': { filename: 'notes.txt', content: '메모' },
        'privacy.md': { filename: 'privacy.md', content: '# 개인정보처리방침' }
      },
      updated_at: '2026-11-20T03:00:00Z'
    };

    const doc = await readGistMarkdown('abc', answer(200, gist));

    expect(doc.markdown).toBe('# 개인정보처리방침');
  });

  it('Gist의 수정 시각을 한국어 날짜로 보인다', async () => {
    const gist = {
      files: { 'a.md': { filename: 'a.md', content: '본문' } },
      updated_at: '2026-11-20T03:00:00Z'
    };

    const doc = await readGistMarkdown('abc', answer(200, gist));

    expect(doc.updated).toBe(new Date('2026-11-20T03:00:00Z').toLocaleDateString('ko-KR'));
  });

  it('수정 시각이 없으면 날짜 없이 본문만 돌려준다', async () => {
    const gist = { files: { 'a.md': { filename: 'a.md', content: '본문' } } };

    const doc = await readGistMarkdown('abc', answer(200, gist));

    expect(doc).toEqual({ markdown: '본문', updated: null });
  });

  it('해당 Gist를 GitHub API 주소로 요청한다', async () => {
    const requested: string[] = [];
    const gist = { files: { 'a.md': { filename: 'a.md', content: '본문' } } };

    await readGistMarkdown('f0ab', async (input) => {
      requested.push(String(input));

      return new Response(JSON.stringify(gist));
    });

    expect(requested).toEqual(['https://api.github.com/gists/f0ab']);
  });

  it('GitHub가 오류로 답하면 실패한다', async () => {
    await expect(readGistMarkdown('abc', answer(404, {}))).rejects.toThrow('404');
  });

  it('.md 파일이 없으면 실패한다', async () => {
    const gist = { files: { 'a.txt': { filename: 'a.txt', content: '본문' } } };

    await expect(readGistMarkdown('abc', answer(200, gist))).rejects.toThrow();
  });

  it('.md 파일이 비어 있으면 실패한다', async () => {
    const gist = { files: { 'a.md': { filename: 'a.md', content: '' } } };

    await expect(readGistMarkdown('abc', answer(200, gist))).rejects.toThrow();
  });
});
