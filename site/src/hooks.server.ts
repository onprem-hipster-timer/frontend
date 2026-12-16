import type { Handle } from '@sveltejs/kit/hooks';

// 모임 소개 스타일(landing/meet.css의 body.meet-page)을 쓰는 페이지
const meetPages = new Set(['/meet', '/timer', '/mcp']);

export const handle: Handle = ({ event, resolve }) =>
  resolve(event, {
    transformPageChunk: ({ html }) =>
      meetPages.has(event.url.pathname) ? html.replace('<body ', '<body class="meet-page" ') : html
  });
