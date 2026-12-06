<script lang="ts">
  import { onMount, tick } from 'svelte';
  import { backAction } from '#lib/legal/back.js';
  import { gistPageUrl } from '#lib/legal/documents.js';
  import { readGistMarkdown, type GistMarkdown } from '#lib/legal/gist.js';
  import { renderLegalMarkdown } from '#lib/legal/markdown.js';
  import '#lib/legal/legal.css';
  import type { PageProps } from './$types';

  let { data }: PageProps = $props();

  let doc = $state<GistMarkdown | null>(null);

  let failed = $state(false);

  const gistUrl = $derived(gistPageUrl(data.gist));

  const html = $derived(doc === null ? '' : renderLegalMarkdown(doc.markdown));

  onMount(() => {
    readGistMarkdown(data.gist, fetch).then(
      async (result) => {
        doc = result;

        // 본문이 열린 뒤에 생기는 제목이므로 브라우저 대신 주소의 #이 가리키는 곳으로 옮긴다
        await tick();
        scrollToHash();
      },
      () => (failed = true)
    );
  });

  function scrollToHash() {
    const id = location.hash.slice(1);

    if (id)
      document
        .getElementById('legal-content')
        ?.querySelector(`[id="${CSS.escape(id)}"]`)
        ?.scrollIntoView();
  }

  function back(event: MouseEvent) {
    const action = backAction(
      document.referrer,
      location.origin,
      history.length,
      window.opener !== null
    );

    if (action === 'history') {
      event.preventDefault();
      history.back();
    } else if (action === 'close') {
      window.close();

      // 브라우저가 닫기를 막으면 링크대로 간다
      if (window.closed) event.preventDefault();
    }
  }
</script>

<svelte:head>
  <title>{data.title}</title>
  <meta name="description" content={data.description} />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />
  <link
    rel="stylesheet"
    as="style"
    crossorigin=""
    href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css"
  />
</svelte:head>

<!-- 홈(/#/landing)은 앱이 뜨는 페이지라 링크를 누르면 페이지를 새로 연다 -->
<nav class="legal-nav" data-sveltekit-reload>
  <a
    id="legal-back"
    class="legal-back"
    href="/#/landing"
    aria-label="돌아가기"
    title="돌아가기"
    onclick={back}
  >
    <svg viewBox="0 0 24 24" width="24" height="24" aria-hidden="true" focusable="false">
      <path
        d="M15 5l-7 7 7 7"
        fill="none"
        stroke="currentColor"
        stroke-width="2.25"
        stroke-linecap="round"
        stroke-linejoin="round"
      />
    </svg>
  </a>
  <a href="/#/landing">mo.momeet</a>
</nav>
<main class="legal-article" data-sveltekit-reload>
  <div id="legal-content">
    {#if doc !== null}
      <!-- eslint-disable-next-line svelte/no-at-html-tags -- DOMPurify로 정리한 HTML이다 -->
      {@html html}
    {:else if failed}
      <p>문서를 불러오지 못했습니다. <a href={gistUrl}>원문 보기</a></p>
    {:else}
      <p>불러오는 중...</p>
    {/if}
  </div>
  <p id="legal-meta" class="legal-meta">
    {#if doc === null}
      <a href={gistUrl}>원문 보기</a>
    {:else}
      {doc.updated === null ? '' : `최종 갱신: ${doc.updated} · `}<a
        href="{gistUrl}/revisions"
        target="_blank"
        rel="noopener"
      >
        개정 이력(변경 전후 비교)
      </a>
    {/if}
  </p>
</main>
