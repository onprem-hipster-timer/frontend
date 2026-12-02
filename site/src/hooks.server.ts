import type { Handle } from '@sveltejs/kit/hooks';
import { building } from '$app/env';
import { AUTH_PUBLIC_URL } from '$app/env/public';
import { withAccountCsp } from '#lib/account/csp.js';

// 모임 소개 스타일(landing/meet.css의 body.meet-page)을 쓰는 페이지
const meetPages = new Set(['/meet', '/timer']);

export const handle: Handle = ({ event, resolve }) =>
  resolve(event, {
    transformPageChunk: ({ html }) => {
      if (meetPages.has(event.url.pathname))
        return html.replace('<body ', '<body class="meet-page" ');

      // 빌드한 페이지에만 넣는다. 개발 서버는 인라인 스크립트와 웹소켓을 쓴다
      return building ? withAccountCsp(event.url.pathname, html, AUTH_PUBLIC_URL) : html;
    }
  });
