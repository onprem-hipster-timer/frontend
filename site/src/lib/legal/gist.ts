export type GistMarkdown = {
  markdown: string;
  // 마지막 수정일(ko-KR). Gist가 준 날짜를 읽지 못하면 null
  updated: string | null;
};

type GistFile = { filename: string; content?: string };

type GistResponse = { files?: Record<string, GistFile>; updated_at?: string };

// Gist에서 첫 번째 .md 파일을 읽는다. 받지 못했거나 .md 파일이 비었으면 예외를 던진다
export async function readGistMarkdown(
  gist: string,
  fetchGist: typeof fetch
): Promise<GistMarkdown> {
  const response = await fetchGist(`https://api.github.com/gists/${gist}`, {
    headers: { Accept: 'application/vnd.github+json' }
  });

  if (!response.ok) throw new Error(String(response.status));

  // SAFETY: GitHub Gist API 응답이다. 쓰는 필드는 아래에서 모두 있는지 확인한다
  const body = (await response.json()) as GistResponse;
  const file = Object.values(body.files ?? {}).find((f) => f.filename.endsWith('.md'));

  if (!file?.content) throw new Error('no markdown');

  const updated = new Date(body.updated_at ?? '');

  return {
    markdown: file.content,
    updated: Number.isNaN(updated.getTime()) ? null : updated.toLocaleDateString('ko-KR')
  };
}
