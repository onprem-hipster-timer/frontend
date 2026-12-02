<script lang="ts">
  import IconAlertCircle from '@tabler/icons-svelte/icons/alert-circle';
  import IconInfoCircle from '@tabler/icons-svelte/icons/info-circle';
  import type { Snippet } from 'svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import type { Notice } from '#lib/account/outcome.js';

  type Props = {
    title: string;
    // 제목 앞에 다른 글과 구분해 보이는 이름(클라이언트 이름처럼 auth가 준 값)
    name?: string;
    lead?: string;
    notice?: Notice | null;
    children: Snippet;
    // 화면 아래의 다른 화면으로 가는 링크
    footer?: Snippet;
  };

  let { title, name, lead, notice = null, children, footer }: Props = $props();
</script>

<main
  class="flex min-h-dvh justify-center bg-background px-6 py-10 text-foreground md:items-center"
>
  <div
    class="flex w-full max-w-sm min-w-0 flex-col gap-6 md:rounded-xl md:border md:bg-card md:p-8 md:shadow-sm"
  >
    <!-- 랜딩의 메뉴(SiteNav)처럼 배지와 mo.momeet, 그 아래 한글 이름 -->
    <a href="/" class="mx-auto flex w-fit flex-col items-center gap-1 rounded-sm">
      <span class="flex items-center gap-2 text-2xl font-bold tracking-tight">
        <img
          src="/landing/img/momo-badge-64.webp"
          srcset="/landing/img/momo-badge-64.webp 64w, /landing/img/momo-badge-128.webp 128w"
          sizes="32px"
          width="32"
          height="32"
          alt=""
          class="size-8"
        />mo.momeet
      </span>
      <span class="text-sm text-muted-foreground">모모밋</span>
    </a>

    <header class="flex flex-col gap-2 text-center">
      <h1 class="text-2xl font-bold wrap-anywhere break-keep">
        {#if name}<span class="text-primary">{name}</span>{/if}{title}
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
  </div>
</main>
