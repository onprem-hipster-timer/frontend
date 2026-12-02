<script lang="ts">
  import { jsonLdScript } from '#lib/landing/json-ld.js';
  import ConsentBanner from '#lib/components/ConsentBanner.svelte';
  import LoadingScreen from '#lib/components/LoadingScreen.svelte';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@type": "WebPage",
    "name": "가입 없이 체험하기 | 모모밋",
    "url": "https://mo.momeet.date/demo",
    "description": "투두리스트와 집중 타이머를 가입 없이 바로 써 보는 모모밋 체험. 일정을 할 일로 바꾸고 타이머로 집중해 보세요.",
    "isPartOf": {
      "@type": "WebSite",
      "@id": "https://mo.momeet.date/#website",
      "name": "모모밋",
      "url": "https://mo.momeet.date/"
    },
    "inLanguage": "ko"
  }
  `;
</script>

<svelte:head>
  <base href="/" />
  <meta content="IE=Edge" http-equiv="x-ua-compatible" />
  <meta
    name="description"
    content="투두리스트와 집중 타이머를 가입 없이 바로 써 보는 모모밋 체험. 일정을 할 일로 바꾸고 타이머로 집중해 보세요."
  />

  <meta property="og:type" content="website" />
  <meta property="og:url" content="https://mo.momeet.date/demo" />
  <meta property="og:title" content="가입 없이 체험하기 | 모모밋" />
  <meta
    property="og:description"
    content="투두리스트와 집중 타이머를 가입 없이 바로 써 보는 모모밋 체험. 일정을 할 일로 바꾸고 타이머로 집중해 보세요."
  />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/demo" />
  <meta name="twitter:title" content="가입 없이 체험하기 | 모모밋" />
  <meta
    name="twitter:description"
    content="투두리스트와 집중 타이머를 가입 없이 바로 써 보는 모모밋 체험. 일정을 할 일로 바꾸고 타이머로 집중해 보세요."
  />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/demo" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <meta name="mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black" />
  <meta name="apple-mobile-web-app-title" content="모모밋" />
  <link rel="apple-touch-icon" href="/gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />

  <title>가입 없이 체험하기 | 모모밋</title>
  <link rel="manifest" href="manifest.json" />

  <script src="/landing/analytics.js"></script>

  <script src="/landing/fonts.js"></script>

  <link
    rel="stylesheet"
    as="style"
    crossorigin=""
    href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css"
  />
</svelte:head>

<noscript>
  <div style="text-align: center; margin: 20px; font-family: sans-serif">
    <p><strong>JavaScript가 비활성화되어 있습니다.</strong></p>
    <p>모두의 일상을 위해 브라우저 설정에서 JavaScript를 활성화해주세요.</p>
  </div>
</noscript>

<div id="flutter-host" style="position:fixed;inset:0;z-index:50;"></div>

<LoadingScreen title="가입 없이 체험하기" text="일정을 할 일로 바꾸고 타이머로 집중해 보세요." />

<svelte:element this={'script'} src="/landing/kratos-paths.js"></svelte:element>

<svelte:element this={'script'} src="/landing/state.js"></svelte:element>

<svelte:element this={'script'} src="/landing/script.js"></svelte:element>

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>

<svelte:element this={'script'} src="flutter_bootstrap.js"></svelte:element>
