<script lang="ts">
  import type { Snippet } from 'svelte';

  type Props = {
    badge: string;
    // 강조할 낱말은 <span>으로 감싼다(강조색)
    title: Snippet;
    description: string;
    // 첫 번째가 주 동작(.btn-primary), 다음은 .btn-ghost
    actions: Snippet;
    // 넓은 화면에서 글 오른쪽에, 좁으면 버튼 아래에 두는 그림
    figure?: Snippet;
  };

  let { badge, title, description, actions, figure }: Props = $props();
</script>

{#snippet text()}
  <div class="hero-badge">{badge}</div>
  <h1>{@render title()}</h1>
  <p class="hero-desc">{description}</p>
  <div class="hero-actions">{@render actions()}</div>
{/snippet}

{#if figure}
  <section class="hero hero-split">
    <div class="hero-text">{@render text()}</div>
    {@render figure()}
  </section>
{:else}
  <section class="hero">{@render text()}</section>
{/if}
