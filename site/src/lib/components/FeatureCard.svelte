<script lang="ts">
  import type { Snippet } from 'svelte';

  type Props = {
    title: string;
    text: string;
    // 가로 한 줄을 다 쓰는 카드. 넓은 화면에서 글은 왼쪽, 미리보기(.bento-preview)는 오른쪽에 둔다
    wide?: boolean;
    // 제목 위의 아이콘이나 그림
    media?: Snippet;
    // 글 아래의 미리보기와 링크. 넓은 카드의 링크는 .bento-card-links로 감싼다
    children?: Snippet;
  };

  let { title, text, wide = false, media, children }: Props = $props();
</script>

<article class={['bento-card', wide && 'wide']}>
  <div class="bento-card-text">
    {@render media?.()}
    <h3>{title}</h3>
    <p>{text}</p>
  </div>
  {@render children?.()}
</article>
