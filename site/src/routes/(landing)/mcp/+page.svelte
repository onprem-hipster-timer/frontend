<script lang="ts">
  import { faqPage, jsonLdScript, type FaqItem } from '#lib/landing/json-ld.js';
  import CardSection from '#lib/components/CardSection.svelte';
  import ConsentBanner from '#lib/components/ConsentBanner.svelte';
  import CtaBand from '#lib/components/CtaBand.svelte';
  import FaqSection from '#lib/components/FaqSection.svelte';
  import FeatureCard from '#lib/components/FeatureCard.svelte';
  import HowItWorks from '#lib/components/HowItWorks.svelte';
  import PageHero from '#lib/components/PageHero.svelte';
  import SiteFooter from '#lib/components/SiteFooter.svelte';
  import SiteNav from '#lib/components/SiteNav.svelte';
  import '#lib/landing/meet.css';

  const faq: FaqItem[] = [
    {
      question: '어떤 AI 비서에서 되나요?',
      answer:
        'MCP를 지원하는 AI 비서면 됩니다. 주소만 추가하면 연결되고, 따로 등록하거나 발급받을 것은 없습니다.'
    },
    {
      question: 'AI가 내 일정을 멋대로 지우면 어떡하죠?',
      answer:
        '처음에는 볼 수만 있습니다. 만들기, 고치기, 지우기는 연결할 때 수정하기를 켜야 가능하고, 공개 범위는 그와 별개의 스위치입니다.'
    },
    {
      question: '2차 인증이 없는데 연결되나요?',
      answer:
        '연결하는 도중에 설정 화면이 나옵니다. 인증 앱 2차 인증을 켠 회원 계정만 연결되고, 게스트 계정은 안 됩니다. 가입은 무료입니다.'
    },
    {
      question: '쓸 때마다 로그인해야 하나요?',
      answer: '한 번 연결하면 다시 로그인하지 않습니다.'
    },
    {
      question: 'AI 비서에 넘어간 내 일정은 어디에 남나요?',
      answer:
        '연결한 AI 서비스가 자체 정책에 따라 보관하고, 해외에서 처리할 수 있습니다. 승인 화면에도 적혀 있습니다.'
    },
    {
      question: '그만 쓰고 싶으면요?',
      answer:
        '모모밋 설정의 연결된 앱에서 끊으세요. 길어도 10분 뒤에는 AI 비서가 내 일정과 할 일을 볼 수 없습니다.'
    }
  ];

  const pageTitle = 'AI 비서에게 맡기는 일정과 할 일 | 모모밋';

  const description =
    'AI 비서에게 말하면 모모밋 일정과 할 일을 대신 찾아보고 적어 둡니다. 연결은 주소 하나를 붙여 넣으면 끝납니다.';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "name": ${JSON.stringify(pageTitle)},
        "url": "https://mo.momeet.date/mcp",
        "description": ${JSON.stringify(description)},
        "isPartOf": {
          "@type": "WebSite",
          "@id": "https://mo.momeet.date/#website",
          "name": "모모밋",
          "url": "https://mo.momeet.date/"
        },
        "inLanguage": "ko"
      },
      ${JSON.stringify(faqPage('https://mo.momeet.date/mcp', faq))}
    ]
  }
  `;
</script>

<svelte:head>
  <meta name="description" content={description} />

  <meta property="og:type" content="website" />
  <meta property="og:url" content="https://mo.momeet.date/mcp" />
  <meta property="og:title" content={pageTitle} />
  <meta property="og:description" content={description} />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/mcp" />
  <meta name="twitter:title" content={pageTitle} />
  <meta name="twitter:description" content={description} />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/mcp" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <link rel="apple-touch-icon" href="/gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />

  <title>{pageTitle}</title>

  <script src="/landing/analytics.js"></script>

  <link
    rel="stylesheet"
    as="style"
    crossorigin=""
    href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css"
  />
</svelte:head>

<SiteNav current={null} actionHref="/meetings" actionLabel="모임 만들기" />

<main>
  <PageHero badge="AI 에이전트 연결" {description}>
    {#snippet title()}일정과 할 일,<br /><span>AI 비서에게 말로</span> 맡기세요{/snippet}
    {#snippet actions()}
      <a href="#connect" class="btn-primary">연결 방법 보기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
  </PageHero>

  <div id="connect">
    <HowItWorks
      title="주소 하나로 연결합니다"
      steps={[
        {
          title: '모모밋 주소를 AI 비서에 넣으세요',
          text: 'AI 비서 설정에서 MCP를 추가할 때 이 주소를 넣습니다. https://mcp.momeet.date'
        },
        {
          title: '모모밋에 로그인하세요',
          text: '로그인 화면이 열립니다. 인증 앱 2차 인증이 없으면 여기서 설정하고 넘어갑니다.'
        },
        {
          title: '어디까지 맡길지 고르세요',
          text: '처음에는 보기만 합니다. 일정을 만들고 고치게 하려면 수정하기를, 공개 범위까지 맡기려면 공개 범위 바꾸기를 켜세요.'
        }
      ]}
    />
  </div>

  <CardSection label="With AI">
    {#snippet title()}이렇게 말하면 됩니다{/snippet}
    <div class="bento-row">
      <FeatureCard
        title="“오늘 뭐부터 하면 돼?”"
        text="일정과 할 일을 같이 보고 답합니다. 둘이 한 앱에 있어서 됩니다."
      />
      <FeatureCard title="“이번 주 일정 알려 줘”" text="매주 반복되는 일정도 빠지지 않습니다." />
      <FeatureCard
        title="“금요일까지 보고서 초안, 할 일에 넣어 줘”"
        text="마감일까지 같이 들어갑니다."
      />
      <FeatureCard
        title="“내일 오후 비는 시간에 운동 넣어 줘”"
        text="있는 일정을 먼저 보고, 겹치지 않는 시간에 넣습니다."
      />
      <FeatureCard title="“밀린 할 일은 내일로 미뤄 줘”" text="여러 개여도 한 번에 옮깁니다." />
      <FeatureCard
        title="“다음 주 저녁 모임, 되는 시간 받아 줘”"
        text="약속 잡기가 만들어집니다. 다들 칠하고 나면 언제가 좋은지도 물어보세요."
      />
    </div>
  </CardSection>

  <FaqSection items={faq} />

  <CtaBand title="모모밋이 처음이라면" mascot>
    {#snippet text()}연결하려면 모모밋 계정이 있어야 합니다.<br />가입하기 전에 앱부터 써 보세요.{/snippet}
    {#snippet action()}<a href="/demo" class="btn-primary">체험하기</a>{/snippet}
  </CtaBand>
</main>

<SiteFooter />

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>
