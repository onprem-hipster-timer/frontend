<script lang="ts">
  import IconAlertCircle from '@tabler/icons-svelte/icons/alert-circle';
  import IconInfoCircle from '@tabler/icons-svelte/icons/info-circle';
  import type { Snippet } from 'svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import type { Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  type Props = {
    title: string;
    // 제목 앞에 칩으로 구분해 보이는 이름(클라이언트 이름처럼 auth가 준 값). 바뀌는 값임이 보이게 감싼다
    name?: string;
    lead?: string;
    notice?: Notice | null;
    children: Snippet;
    // 화면 아래의 다른 화면으로 가는 링크
    footer?: Snippet;
    // 개인정보를 넣는 화면(로그인, 게스트 참여, 회원가입)이면 보호 조치 안내 링크를 둔다
    trust?: boolean;
  };

  let { title, name, lead, notice = null, children, footer, trust = false }: Props = $props();
</script>

<main
  class="flex min-h-dvh justify-center bg-background px-6 py-10 text-foreground md:items-center"
>
  <div
    class="flex w-full max-w-sm min-w-0 flex-col gap-6 md:rounded-xl md:border md:bg-card md:p-8 md:shadow-sm"
  >
    <!-- 랜딩의 메뉴(SiteNav)처럼 배지와 mo.momeet, 한국어 화면이면 그 아래 한글 이름. 이름은 브라우저 번역에서 뺀다.
         계정 화면의 CSP에서는 앱이 뜨지 않으므로 앱이 있는 주소로 가는 링크는 페이지를 새로 연다 -->
    <a
      href="/"
      data-sveltekit-reload
      class="mx-auto flex w-fit max-w-full flex-col items-center gap-1 rounded-sm"
    >
      <span class="flex max-w-full items-center gap-2 text-2xl font-bold tracking-tight">
        <img
          src="/landing/img/momo-badge-64.webp"
          srcset="/landing/img/momo-badge-64.webp 64w, /landing/img/momo-badge-128.webp 128w"
          sizes="32px"
          width="32"
          height="32"
          alt=""
          class="size-8"
        /><span class="min-w-0 wrap-anywhere" translate="no">mo.momeet</span>
      </span>
      {#if m.account_frame_brand_name()}
        <span class="text-sm text-muted-foreground" translate="no">
          {m.account_frame_brand_name()}
        </span>
      {/if}
    </a>

    <header class="flex flex-col gap-2 text-center">
      <h1 class="text-2xl font-bold wrap-anywhere break-keep">
        {#if name}<span
            class="rounded-md bg-primary/10 box-decoration-clone px-2 py-0.5 text-primary"
          >
            {name}
          </span>{/if}{title}
      </h1>
      {#if lead}
        <p class="wrap-anywhere break-keep whitespace-pre-line text-muted-foreground">{lead}</p>
      {/if}
    </header>

    {#if notice}
      <Alert variant={notice.tone === 'error' ? 'destructive' : 'default'}>
        {#if notice.tone === 'error'}
          <IconAlertCircle class="size-5" aria-hidden="true" />
        {:else}
          <IconInfoCircle class="size-5" aria-hidden="true" />
        {/if}
        <AlertDescription class="wrap-anywhere break-keep whitespace-pre-line">
          {notice.text}
        </AlertDescription>
      </Alert>
    {/if}

    {@render children()}

    {#if footer}
      <nav class="flex flex-col items-center gap-1 text-sm">
        {@render footer()}
      </nav>
    {/if}

    <!-- 로그인 흐름 밖의 문서는 새 탭으로 열어 이 탭의 인가 요청을 잃지 않는다 -->
    {#if trust}
      <a
        href="/trust"
        target="_blank"
        rel="noopener"
        class="mx-auto w-fit rounded-sm text-sm text-muted-foreground underline underline-offset-4"
      >
        {m.account_frame_trust_link()}
      </a>
    {/if}

    <footer
      class="flex flex-wrap justify-center gap-x-4 text-xs text-muted-foreground *:rounded-sm *:py-1 *:underline-offset-4 *:hover:underline"
    >
      <a href="/terms" target="_blank" rel="noopener">{m.account_frame_terms_link()}</a>
      <a href="/privacy" target="_blank" rel="noopener">
        <strong>{m.account_frame_privacy_link()}</strong>
      </a>
    </footer>
  </div>
</main>
