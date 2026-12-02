<script lang="ts">
  import { jsonLdScript } from '#lib/landing/json-ld.js';
  import CardSection from '#lib/components/CardSection.svelte';
  import ConsentBanner from '#lib/components/ConsentBanner.svelte';
  import CtaBand from '#lib/components/CtaBand.svelte';
  import FeatureCard from '#lib/components/FeatureCard.svelte';
  import HowItWorks from '#lib/components/HowItWorks.svelte';
  import LoadingScreen from '#lib/components/LoadingScreen.svelte';
  import PageHero from '#lib/components/PageHero.svelte';
  import SiteFooter from '#lib/components/SiteFooter.svelte';
  import SiteNav from '#lib/components/SiteNav.svelte';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebSite",
        "@id": "https://mo.momeet.date/#website",
        "name": "모모밋",
        "alternateName": "mo.momeet",
        "url": "https://mo.momeet.date/",
        "inLanguage": "ko"
      },
      {
        "@type": "WebApplication",
        "name": "모모밋",
        "url": "https://mo.momeet.date/",
        "applicationCategory": "ProductivityApplication",
        "operatingSystem": "Web",
        "inLanguage": "ko",
        "description": "투두리스트, 일정 관리, 집중 타이머, 모임 일정 조율을 한곳에서 쓰는 생산성 앱",
        "image": "https://mo.momeet.date/preview.webp",
        "featureList": [
          "일정 관리",
          "할 일(투두리스트)",
          "타이머",
          "모임 일정 조율"
        ]
      }
    ]
  }
  `;
</script>

<svelte:head>
  <base href="/" />
  <meta content="IE=Edge" http-equiv="x-ua-compatible" />
  <meta
    name="description"
    content="투두리스트, 일정 관리, 집중 타이머, 모임 일정 조율을 한곳에서 쓰는 생산성 앱"
  />

  <meta property="og:type" content="website" />
  <meta property="og:url" content="https://mo.momeet.date/" />
  <meta property="og:title" content="모두의 생산성 앱 모모밋" />
  <meta
    property="og:description"
    content="투두리스트, 일정 관리, 집중 타이머, 모임 일정 조율을 한곳에서 쓰는 생산성 앱"
  />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/" />
  <meta name="twitter:title" content="모두의 생산성 앱 모모밋" />
  <meta
    name="twitter:description"
    content="투두리스트, 일정 관리, 집중 타이머, 모임 일정 조율을 한곳에서 쓰는 생산성 앱"
  />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <meta name="mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black" />
  <meta name="apple-mobile-web-app-title" content="모모밋" />
  <link rel="apple-touch-icon" href="gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="gwiyeowo.webp" />

  <title>모두의 생산성 앱 모모밋</title>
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

<div id="landing">
  <SiteNav current="landing" actionHref="/#/login" actionLabel="로그인" />

  <main>
    <PageHero
      badge="캘린더 + 투두 + 타이머"
      description="일정은 캘린더에, 할 일은 노트앱에, 집중은 또 다른 앱에. 매일 세 개의 앱을 오가는 대신, 모모밋 하나로 끝내세요."
    >
      {#snippet title()}흩어진 하루,<br /><span>한 곳에서</span> 모으세요{/snippet}
      {#snippet actions()}
        <a href="/demo" class="btn-primary btn-enter-app disabled" data-ready-text="체험하기">
          모모밋을 가져오는 중...
        </a>
        <a href="#features" class="btn-ghost">어떻게 다른가요? ↓</a>
      {/snippet}
    </PageHero>

    <CardSection label="Features" id="features">
      {#snippet title()}각각 따로 쓰던 도구,<br />이제 하나로.{/snippet}
      <div class="bento-grid">
        <FeatureCard
          title="캘린더"
          text="월간, 주간 뷰를 자유롭게. 일정 추가는 탭 한 번이면 충분합니다."
        >
          {#snippet media()}
            <div class="bento-card-icon cal">
              <img src="/landing/svg/icon-calendar.svg" alt="" width="24" height="24" />
            </div>
          {/snippet}
          <figure class="bento-preview">
            <picture>
              <source
                media="(max-width: 640px)"
                srcset="/landing/previews/calendar-narrow.webp"
                data-preview="calendar"
                width="304"
                height="220"
              />
              <img
                src="/landing/previews/calendar.webp"
                data-preview="calendar"
                width="360"
                height="230"
                alt="어학 시험과 저녁 약속이 놓인 두 주의 달력"
                loading="lazy"
                decoding="async"
              />
            </picture>
            <figcaption>시험과 약속이 한 달력에 있어 겹치는 날을 미리 압니다.</figcaption>
          </figure>
          <p><a href="/demo">체험하기 →</a></p>
        </FeatureCard>
        <FeatureCard title="투두리스트" text="태그로 분류해서 놓치는 일 없이.">
          {#snippet media()}
            <div class="bento-card-icon todo">
              <img src="/landing/svg/icon-todo.svg" alt="" width="24" height="24" />
            </div>
          {/snippet}
          <figure class="bento-preview">
            <picture>
              <source
                media="(max-width: 640px)"
                srcset="/landing/previews/todo-narrow.webp"
                data-preview="todo"
                width="304"
                height="134"
              />
              <img
                src="/landing/previews/todo.webp"
                data-preview="todo"
                width="360"
                height="134"
                alt="수험표 출력하기 할 일과 10분째 돌아가는 타이머"
                loading="lazy"
                decoding="async"
              />
            </picture>
            <figcaption>얼마나 준비했는지 세지 않아도 압니다.</figcaption>
          </figure>
          <p><a href="/demo">체험하기 →</a></p>
        </FeatureCard>
        <FeatureCard
          title="집중 타이머"
          text="할 일 옆 재생 버튼으로 바로 시작하고, 얼마나 했는지 기록으로 남깁니다. 다른 기기에서도 실시간으로 같이 흐르고, 곧 친구에게도 보여 줄 수 있습니다."
          wide
        >
          {#snippet media()}
            <div class="bento-card-icon tmr">
              <img src="/landing/svg/icon-timer.svg" alt="" width="24" height="24" />
            </div>
          {/snippet}
          <figure class="bento-preview">
            <picture>
              <source
                media="(max-width: 640px)"
                srcset="/landing/previews/timer-narrow.webp"
                data-preview="timer"
                width="304"
                height="440"
              />
              <img
                src="/landing/previews/timer.webp"
                data-preview="timer"
                width="360"
                height="440"
                alt="어학 시험 할 일로 돌아가는 집중 타이머"
                loading="lazy"
                decoding="async"
              />
            </picture>
            <figcaption>할 일에서 바로 시작해, 앱을 오가다 흐름을 놓치지 않습니다.</figcaption>
          </figure>
          <div class="bento-card-links">
            <p><a href="/timer">타이머 알아보기 →</a></p>
            <p><a href="/demo">체험하기 →</a></p>
          </div>
        </FeatureCard>
      </div>
    </CardSection>

    <HowItWorks
      title="3분이면 오늘 하루가 정리됩니다"
      steps={[
        { title: '오늘 일정 확인', text: '캘린더를 열면 오늘의 약속이 한눈에 보입니다.' },
        { title: '할 일 정리', text: '빈 시간에 해야 할 일을 투두리스트에 추가하세요.' },
        { title: '하나씩 실행', text: '타이머를 켜고 집중하세요. 완료하면 다음 할 일로.' }
      ]}
    />

    <section class="meet">
      <div class="meet-inner meet-split">
        <div>
          <p class="bento-label">Meeting</p>
          <h2 class="bento-title">모임 시간은 링크 하나로 맞추세요</h2>
          <p class="meet-desc">
            날짜를 고르고 링크를 보내면 각자 되는 시간을 칠하고, 모두가 되는 시간이 한눈에 보입니다.
          </p>
          <a href="/meet" class="btn-primary">모임 만들기</a>
        </div>
        <figure class="phone-preview">
          <picture>
            <source
              media="(max-width: 640px)"
              srcset="/landing/previews/meeting-narrow.webp"
              data-preview="meeting"
              width="304"
              height="760"
            />
            <img
              src="/landing/previews/meeting.webp"
              data-preview="meeting"
              width="360"
              height="900"
              alt="네 사람이 되는 시간을 칠하고, 모두 되는 시간이 추천으로 뜬 모임 화면"
              loading="lazy"
              decoding="async"
            />
          </picture>
          <figcaption>단톡방에서 '언제 돼?'를 몇 번씩 묻지 않습니다.</figcaption>
        </figure>
      </div>
    </section>

    <CtaBand title="오늘부터 써보세요">
      {#snippet text()}가입은 30초. 복잡한 설정 없이 바로 시작할 수 있습니다.{/snippet}
      {#snippet action()}
        <a
          href="/#/signup"
          class="btn-primary btn-enter-app disabled"
          data-ready-text="무료로 시작하기"
        >
          모모밋을 가져오는 중...
        </a>
      {/snippet}
    </CtaBand>
  </main>

  <SiteFooter />

  <div class="loading-strip">
    <div class="loading-strip-bar"></div>
    <span class="dot"></span>모모밋을 가져오는 중이에요 <span class="loading-pct">0%</span>
  </div>
</div>

<div id="flutter-host" style="position:fixed;inset:0;z-index:50;"></div>

<LoadingScreen text="잠시만 기다려 주세요" />

<svelte:element this={'script'} src="/landing/kratos-paths.js"></svelte:element>

<svelte:element this={'script'} src="/landing/state.js"></svelte:element>

<svelte:element this={'script'} src="/landing/previews.js"></svelte:element>

<svelte:element this={'script'} src="/landing/script.js"></svelte:element>

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>

<svelte:element this={'script'} src="flutter_bootstrap.js"></svelte:element>
