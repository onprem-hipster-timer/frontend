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
      question: '어떤 앱에서 쓸 수 있나요?',
      answer:
        'Claude에서 씁니다. ChatGPT, VS Code처럼 MCP 커넥터를 지원하는 다른 앱도 같은 주소로 연결합니다.'
    },
    {
      question: 'Claude가 내 일정을 마음대로 바꾸나요?',
      answer:
        '아니요. 연결할 때 보기만 허락하는 것이 기본입니다. 일정과 할 일을 만들고 고치게 하려면 승인 화면에서 직접 켭니다.'
    },
    {
      question: '2차 인증은 왜 필요한가요?',
      answer:
        '연결한 앱은 내 계정의 일정과 할 일을 읽습니다. 그래서 연결은 2차 인증을 켠 계정에서만 됩니다. 아직 켜지 않았다면 처음 연결할 때 바로 설정합니다.'
    },
    {
      question: '친구가 공유한 일정도 바꿀 수 있나요?',
      answer: '아니요. 공유받은 일정과 할 일은 보기만 합니다.'
    },
    {
      question: '연결을 끊으려면 어떻게 하나요?',
      answer:
        '모모밋 설정의 연결된 앱에서 끊습니다. 끊으면 늦어도 10분 안에 그 앱이 내 정보에 닿지 못합니다.'
    }
  ];

  const description =
    'Claude에 모모밋을 연결하면 대화로 일정과 할 일을 확인하고 정리합니다. 주소 하나만 넣으면 됩니다.';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "name": "Claude에서 쓰는 모모밋 | 모모밋",
        "url": "https://mo.momeet.date/mcp",
        "description": "${description}",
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
  <meta property="og:title" content="Claude에서 쓰는 모모밋 | 모모밋" />
  <meta property="og:description" content={description} />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/mcp" />
  <meta name="twitter:title" content="Claude에서 쓰는 모모밋 | 모모밋" />
  <meta name="twitter:description" content={description} />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/mcp" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <link rel="apple-touch-icon" href="/gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />

  <title>Claude에서 쓰는 모모밋 | 모모밋</title>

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
  <PageHero badge="Claude 커넥터" {description}>
    {#snippet title()}일정과 할 일을<br /><span>Claude에게 물어보세요</span>{/snippet}
    {#snippet actions()}
      <a href="#connect" class="btn-primary">연결 방법 보기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
  </PageHero>

  <div id="connect">
    <HowItWorks
      title="주소를 넣고, 로그인하고, 허락하세요"
      steps={[
        {
          title: 'Claude에 주소를 넣으세요',
          text: 'Claude 설정의 커넥터에서 커스텀 커넥터를 추가하고, 주소에 https://mcp.momeet.date 를 넣습니다.'
        },
        {
          title: '모모밋 계정으로 로그인하세요',
          text: '연결을 누르면 모모밋 로그인 화면이 열립니다. 2차 인증을 켜지 않았다면 이때 설정합니다.'
        },
        {
          title: '줄 권한을 고르세요',
          text: '승인 화면에서 보기만 허락할지, 만들고 고치는 것까지 허락할지 고릅니다. 고르면 바로 대화에서 씁니다.'
        }
      ]}
    />
  </div>

  <CardSection label="Examples">
    {#snippet title()}이렇게 물어보세요{/snippet}
    <div class="bento-row">
      <FeatureCard
        title="“이번 주 일정 정리해 줘”"
        text="달력을 열지 않아도 남은 일정을 날짜순으로 받아 봅니다."
      />
      <FeatureCard
        title="“금요일 오후 3시에 치과 넣어 줘”"
        text="말한 그대로 일정이 달력에 들어갑니다. 만들기를 허락한 경우에만 합니다."
      />
      <FeatureCard
        title="“오늘 끝낼 할 일 골라 줘”"
        text="할 일 목록을 보고 마감이 가까운 것부터 추려 줍니다."
      />
    </div>
  </CardSection>

  <FaqSection items={faq} />

  <CtaBand title="아직 모모밋 계정이 없다면" mascot>
    {#snippet text()}가입하지 않아도 체험하기에서 먼저 써 봅니다.{/snippet}
    {#snippet action()}<a href="/demo" class="btn-primary">체험하기</a>{/snippet}
  </CtaBand>
</main>

<SiteFooter />

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>
