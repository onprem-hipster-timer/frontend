<script lang="ts">
  import pretendard from '../../../../assets/fonts/Pretendard-Regular.subset.woff2?url';
  import { onMount } from 'svelte';
  import '../layout.css';
  import { baseLocale, getLocale } from '#lib/paraglide/runtime.js';
  import type { LayoutProps } from './$types';

  let { children }: LayoutProps = $props();

  // 빌드한 HTML은 기본 언어(ko)다. 브라우저에서 고른 언어로 바꾸고, 계정 화면을 떠나면 되돌린다
  onMount(() => {
    document.documentElement.lang = getLocale();

    return () => {
      document.documentElement.lang = baseLocale;
    };
  });
</script>

<svelte:head>
  <!-- 계정 화면은 검색 결과에 넣지 않는다 -->
  <meta name="robots" content="noindex" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />
  <!-- 보통(400) 굵기를 먼저 받는다. 나머지 굵기는 쓰일 때 받는다 -->
  <link rel="preload" as="font" type="font/woff2" href={pretendard} crossorigin="anonymous" />
</svelte:head>

{@render children()}
