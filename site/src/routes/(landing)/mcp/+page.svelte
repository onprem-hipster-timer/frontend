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
      question: '모모밋 계정이 있어야 하나요?',
      answer:
        '네. 모모밋 회원 계정으로 로그인해 연결합니다. 가입은 무료입니다. 게스트 계정으로는 연결할 수 없습니다.'
    },
    {
      question: 'Claude가 내 일정을 마음대로 바꾸지 않나요?',
      answer:
        '수정하기를 켜지 않으면 Claude는 보기만 합니다. 수정하기와 공개 범위 바꾸기는 연결할 때 따로 켜는 스위치이고, 둘 다 꺼진 채로 시작합니다.'
    },
    {
      question: '왜 2차 인증이 필요한가요?',
      answer:
        '내 일정과 할 일을 다른 앱에 맡기는 일이라, 연결할 때 인증 앱으로 본인인지 한 번 더 확인합니다. 아직 설정하지 않았다면 연결하는 도중에 설정합니다.'
    },
    {
      question: '쓸 때마다 로그인해야 하나요?',
      answer: '아니요. 한 번 연결하면 다시 로그인하지 않고 이어서 씁니다.'
    },
    {
      question: 'Claude에 전달된 내용은 어떻게 되나요?',
      answer:
        'Claude가 받은 내용은 Claude의 정책에 따라 보관되고, 해외에서 처리될 수 있습니다. 연결할 때 승인 화면에서 한 번 더 안내합니다.'
    },
    {
      question: '연결은 어떻게 끊나요?',
      answer:
        '모모밋 설정의 연결된 앱에서 언제든 끊습니다. 끊고 나면 늦어도 10분 안에 Claude가 내 일정과 할 일을 볼 수 없게 됩니다.'
    }
  ];

  const pageTitle = 'Claude에게 맡기는 일정과 할 일 | 모모밋';

  const description =
    '모모밋을 Claude에 연결하면 일정, 할 일, 약속 잡기를 대화로 확인하고 정리합니다. 주소 하나만 붙여 넣으면 연결됩니다.';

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
  <PageHero badge="Claude 커넥터" {description}>
    {#snippet title()}일정과 할 일,<br /><span>Claude에게 말로</span> 맡기세요{/snippet}
    {#snippet actions()}
      <a href="#connect" class="btn-primary">연결 방법 보기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
  </PageHero>

  <div id="connect">
    <HowItWorks
      title="붙여 넣고, 로그인하고, 고르세요"
      steps={[
        {
          title: 'Claude에 모모밋 주소를 붙여 넣으세요',
          text: 'Claude 설정의 커넥터에서 커스텀 커넥터를 추가하고 이 주소를 넣습니다. https://mcp.momeet.date'
        },
        {
          title: '모모밋에 로그인하세요',
          text: '모모밋 로그인 화면이 열립니다. 인증 앱으로 2차 인증을 하고, 아직 없다면 그 자리에서 설정합니다.'
        },
        {
          title: '맡길 범위를 고르세요',
          text: '보기는 기본입니다. 수정하기와 공개 범위 바꾸기는 꺼진 채로 시작하니 맡기고 싶을 때만 켜세요.'
        }
      ]}
    />
  </div>

  <CardSection label="With Claude">
    {#snippet title()}이렇게 말하면 됩니다{/snippet}
    <div class="bento-row">
      <FeatureCard
        title="“오늘 뭐부터 하면 돼?”"
        text="일정과 할 일이 한곳에 있어, Claude가 둘을 같이 보고 하루 순서를 잡아 줍니다."
      />
      <FeatureCard
        title="“이번 주 일정 알려 줘”"
        text="달력을 열지 않아도 반복 일정까지 한 주가 대화에 정리됩니다."
      />
      <FeatureCard
        title="“금요일까지 보고서 초안, 할 일에 넣어 줘”"
        text="떠오른 순간 말하면 마감과 함께 할 일이 됩니다. 옮겨 적다 잊을 일이 없습니다."
      />
      <FeatureCard
        title="“내일 오후 비는 시간에 운동 넣어 줘”"
        text="비는 시간을 찾는 일도, 일정으로 넣는 일도 한마디에 끝납니다."
      />
      <FeatureCard
        title="“밀린 할 일은 내일로 미뤄 줘”"
        text="하나씩 열어 고치던 마감을 한 번에 옮깁니다."
      />
      <FeatureCard
        title="“다음 주 저녁 모임, 되는 시간 받아 줘”"
        text="약속 잡기를 만들고, 내가 되는 시간을 넣고, 모인 결과까지 대화에서 확인합니다."
      />
    </div>
  </CardSection>

  <FaqSection items={faq} />

  <CtaBand title="모모밋이 처음이라면" mascot>
    {#snippet text()}가입 없이 먼저 써 보세요.<br />마음에 들면 그때 Claude에 연결하면 됩니다.{/snippet}
    {#snippet action()}<a href="/demo" class="btn-primary">체험하기</a>{/snippet}
  </CtaBand>
</main>

<SiteFooter />

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>
