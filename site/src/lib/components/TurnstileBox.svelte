<script lang="ts">
  import { untrack } from 'svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import { m } from '#lib/paraglide/messages.js';
  import { minFlexibleWidth, type Turnstile } from '#lib/account/turnstile.svelte.js';

  // Cloudflare Turnstile 확인 상자와 그 아래 안내. 앱(lib/core/turnstile/turnstile_field.dart)과 같다.
  // 상자 안은 Cloudflare가 그린다. 칸이 넓으면 flexible(칸 폭 × 65), 좁으면 compact(150 × 140)이고, 사람이 상자 안에서
  // 할 일이 있을 때만 그 자리를 차지한다. 불러오지 못했으면 빈 상자를 두지 않고 다시 불러오는 버튼을 둔다
  type Props = { turnstile: Turnstile };

  let { turnstile }: Props = $props();

  let compact = $state(false);

  let message = $state<HTMLElement | null>(null);

  // 페이지와 같은 밝기. layout.css처럼 <html>의 .dark·.light가 시스템 설정보다 앞선다
  function theme(): 'light' | 'dark' {
    const root = document.documentElement.classList;

    if (root.contains('dark')) return 'dark';

    if (root.contains('light')) return 'light';

    return matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }

  // 처음 붙을 때 한 번 그린다. 칸의 폭으로 크기를 고른다
  function mount(container: HTMLElement) {
    const narrow = (container.parentElement?.clientWidth ?? 0) < minFlexibleWidth;

    return untrack(() => {
      compact = narrow;

      return turnstile.mount(container, {
        size: narrow ? 'compact' : 'flexible',
        theme: theme()
      });
    });
  }

  // 사람이 상자 안에서 할 일이 생기면 상자가 보이게 한다
  $effect(() => {
    if (turnstile.status === 'interactive') message?.scrollIntoView({ block: 'nearest' });
  });
</script>

<div class="flex flex-col gap-2">
  <div
    class={[
      turnstile.status !== 'interactive'
        ? 'h-0 w-full overflow-hidden'
        : compact
          ? 'mx-auto h-[140px] w-[150px]'
          : 'h-[65px] w-full',
      turnstile.status === 'unavailable' && 'hidden'
    ]}
    {@attach mount}
  ></div>
  {#if turnstile.status === 'interactive'}
    <p bind:this={message} class="text-center text-sm text-primary" aria-live="polite">
      {m.turnstile_prompt()}
    </p>
  {:else if turnstile.status === 'unavailable'}
    <div class="flex flex-col items-start gap-2 text-sm" role="alert">
      <p class="break-keep text-destructive">
        {m.turnstile_load_failed()}
      </p>
      <Button variant="outline" size="sm" onclick={() => turnstile.reset()}>
        {m.turnstile_reload()}
      </Button>
    </div>
  {/if}
</div>
