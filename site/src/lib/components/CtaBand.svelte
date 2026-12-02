<script lang="ts">
  import type { Snippet } from 'svelte';

  type Props = {
    title: string;
    // 제목 위에 모모 마스코트를 둔다
    mascot?: boolean;
    text: Snippet;
    // 주 동작 하나(.btn-primary)
    action: Snippet;
  };

  let { title, mascot = false, text, action }: Props = $props();
</script>

<section class="cta">
  <div class="cta-inner">
    {#if mascot}
      <img
        class="cta-mascot"
        src="/landing/img/momo-mascot-320.webp"
        srcset="/landing/img/momo-mascot-320.webp 320w, /landing/img/momo-mascot-640.webp 640w"
        sizes="160px"
        width="160"
        height="128"
        alt=""
        loading="lazy"
        decoding="async"
      />
    {/if}
    <h2>{title}</h2>
    <p>{@render text()}</p>
    {@render action()}
  </div>
</section>
