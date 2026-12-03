<script lang="ts">
  import pretendard from '../../../../assets/fonts/Pretendard-Regular.subset.woff2?url';
  import '../layout.css';
  import type { LayoutProps } from './$types';

  let { children }: LayoutProps = $props();
</script>

<svelte:head>
  <!-- 계정 화면은 검색 결과에 넣지 않는다 -->
  <meta name="robots" content="noindex" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />
  <!-- 보통(400) 굵기를 먼저 받는다. 나머지 굵기는 쓰일 때 받는다 -->
  <link rel="preload" as="font" type="font/woff2" href={pretendard} crossorigin="anonymous" />
</svelte:head>

{@render children()}
