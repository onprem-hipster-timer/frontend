import { render } from 'svelte/server';
import { describe, expect, test } from 'vitest';
import Demo from './demo/+page.svelte';
import Landing from './+page.svelte';
import Meet from './meet/+page.svelte';
import Mcp from './mcp/+page.svelte';
import Timer from './timer/+page.svelte';

// 빌드가 정적 HTML로 내보내는 것과 같은 서버 렌더링 결과를 본다
const pages = [
  {
    path: '/',
    page: Landing,
    primaryHref: '/demo',
    sections: ['hero', 'bento', 'how', 'meet', 'cta']
  },
  {
    path: '/meet',
    page: Meet,
    primaryHref: '/meetings',
    sections: ['hero', 'how', 'bento', 'meet', 'bento', 'cta']
  },
  {
    path: '/timer',
    page: Timer,
    primaryHref: '/demo',
    sections: ['hero', 'how', 'bento', 'bento', 'cta']
  },
  {
    path: '/mcp',
    page: Mcp,
    primaryHref: '#connect',
    sections: ['hero', 'how', 'bento', 'bento', 'cta']
  },
  { path: '/demo', page: Demo, primaryHref: null, sections: [] }
];

describe.each(pages)('$path', ({ page, primaryHref, sections }) => {
  const { head, body } = render(page);

  test('그린 본문에 h1이 하나만 있다', () => {
    expect(body.match(/<h1[\s>]/g)).toHaveLength(1);
  });

  test('그린 head의 구조화 데이터(JSON-LD)가 schema.org JSON으로 읽힌다', () => {
    const match = /<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(head);

    expect(JSON.parse(match?.[1] ?? '')).toMatchObject({ '@context': 'https://schema.org' });
  });

  test('본문 섹션이 정한 순서로 놓인다', () => {
    const found = [...body.matchAll(/<section class="([\w-]+)/g)].map((m) => m[1]);

    expect(found).toEqual(sections);
  });

  test('그린 본문의 자주 묻는 질문과 구조화 데이터의 질문이 같은 순서로 같다', () => {
    const match = /<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(head);

    const graph: { '@type': string; mainEntity?: { name: string }[] }[] =
      JSON.parse(match?.[1] ?? '')['@graph'] ?? [];

    const structured =
      graph.find((node) => node['@type'] === 'FAQPage')?.mainEntity?.map((q) => q.name) ?? [];

    const visible = [...body.matchAll(/<dt>([^<]*)<\/dt>/g)].map((m) => m[1]);

    expect(structured).toEqual(visible);
  });

  test.runIf(primaryHref !== null)('첫 화면의 주 동작은 정한 주소로 간다', () => {
    const hero = body.slice(body.indexOf('<section class="hero'));
    const primary = /<a href="([^"]*)" class="btn-primary/.exec(hero);

    expect(primary?.[1]).toBe(primaryHref);
  });
});
