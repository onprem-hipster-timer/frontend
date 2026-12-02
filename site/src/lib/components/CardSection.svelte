<script lang="ts">
  import type { Snippet } from 'svelte';

  type Props = {
    // 제목 위의 작은 영문 이름표(Features, FAQ 등)
    label: string;
    title: Snippet;
    // 다른 곳의 링크(#features)가 가리키는 이름
    id?: string;
    // 카드를 담은 칸(.bento-grid, .bento-row, .faq-list)
    children: Snippet;
  };

  let { label, title, id, children }: Props = $props();
</script>

<section class="bento" {id}>
  <p class="bento-label">{label}</p>
  <h2 class="bento-title">{@render title()}</h2>
  {@render children()}
</section>
