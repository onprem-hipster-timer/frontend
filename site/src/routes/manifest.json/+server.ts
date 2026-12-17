import manifest from '../../../../web/manifest.json?raw';
import type { RequestHandler } from './$types';

// 랜딩과 체험하기가 링크하는 앱(Flutter)의 매니페스트(web/manifest.json)를 같은 주소로 내보낸다
export const prerender = true;

export const GET: RequestHandler = () =>
  new Response(manifest, { headers: { 'content-type': 'application/manifest+json' } });
