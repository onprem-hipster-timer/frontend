<script lang="ts">
  import pretendard from '../../../../assets/fonts/Pretendard-Regular.subset.woff2?url';
  import { onMount } from 'svelte';
  import '../layout.css';
  import LocaleSwitch from '#lib/components/LocaleSwitch.svelte';
  import { chooseLocale } from '#lib/account/locale.svelte.js';
  import { baseLocale, getLocale } from '#lib/paraglide/runtime.js';
  import type { LayoutProps } from './$types';

  let { children }: LayoutProps = $props();

  // 빌드한 HTML은 기본 언어(ko)다. 브라우저나 언어 선택에서 고른 언어로 바꾸고, 계정 화면을 떠나면 되돌린다
  $effect(() => {
    document.documentElement.lang = getLocale();
  });

  onMount(() => () => {
    document.documentElement.lang = baseLocale;
  });
</script>

<svelte:head>
  <!-- 계정 화면은 검색 결과에 넣지 않는다 -->
  <meta name="robots" content="noindex" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />
  <!-- 보통(400) 굵기를 먼저 받는다. 나머지 굵기는 쓰일 때 받는다 -->
  <link rel="preload" as="font" type="font/woff2" href={pretendard} crossorigin="anonymous" />
</svelte:head>

<!-- 화면 맨 위 여백(py-10) 안에 두어 화면의 글과 버튼을 가리지 않는다 -->
<div class="absolute top-1.5 right-2 z-10 md:top-4 md:right-4">
  <LocaleSwitch locale={getLocale()} onchange={chooseLocale} />
</div>

{@render children()}
