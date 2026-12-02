import { createHash } from 'node:crypto';

// SvelteKit이 페이지가 뜬 뒤 붙이는 화면 읽기 프로그램용 알림 영역(@sveltejs/kit의 runtime/components/root.svelte)의 style
const announcerStyle =
  'position: absolute; left: 0; top: 0; clip: rect(0 0 0 0); clip-path: inset(50%); overflow: hidden; white-space: nowrap; width: 1px; height: 1px';

function sha256(text: string): string {
  return `'sha256-${createHash('sha256').update(text).digest('base64')}'`;
}

// 계정 화면(/account/…)의 HTML에만 Content-Security-Policy를 <meta>로 넣고, 다른 페이지는 그대로 돌려준다.
// 요청은 auth로만 보내고, 스크립트는 이 사이트의 파일과 SvelteKit이 페이지에 넣는 시작 스크립트(해시로 지정)만 실행한다.
// 인라인 style 속성은 페이지에 있는 것과 SvelteKit의 알림 영역 것만 해시로 허용한다. frame-ancestors는 <meta>로 줄 수 없어 vercel.json의 X-Frame-Options가 맡는다
export function withAccountCsp(pathname: string, html: string, authUrl: string): string {
  if (!pathname.startsWith('/account/')) return html;

  const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(([, code]) =>
    sha256(code)
  );

  const styles = [
    ...[...html.matchAll(/\sstyle="([^"]*)"/g)].map(([, code]) => sha256(code)),
    sha256(announcerStyle)
  ];

  const policy = [
    "default-src 'none'",
    ['script-src', "'self'", ...scripts].join(' '),
    ['style-src', "'self'", "'unsafe-hashes'", ...styles].join(' '),
    "font-src 'self'",
    "img-src 'self'",
    `connect-src ${authUrl}`,
    "base-uri 'none'",
    "form-action 'none'"
  ].join('; ');

  return html.replace(
    '<meta charset="utf-8" />',
    `<meta charset="utf-8" />\n    <meta http-equiv="Content-Security-Policy" content="${policy}" />`
  );
}
