<script lang="ts">
  import { faqPage, jsonLdScript, type FaqItem } from '#lib/landing/json-ld.js';
  import AssistantChatFigure from '#lib/components/AssistantChatFigure.svelte';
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
        'MCP를 지원하는 AI 비서면 됩니다. 주소만 추가하면 되고, 따로 등록하거나 발급받을 것은 없습니다.'
    },
    {
      question: 'AI가 내 일정을 고칠 수도 있나요?',
      answer:
        '사용자가 허가하는 권한에 따라 다릅니다. 줄 수 있는 권한에는 보기, 고치기, 공개 범위 바꾸기 등이 있습니다. 맡긴 뒤의 일은',
      link: { text: '이용약관에서 확인하세요.', href: '/terms' }
    },
    {
      question: '2차 인증이 없는데 연결되나요?',
      answer:
        '연결하는 도중에 설정합니다. 인증 앱 2차 인증을 켠 회원 계정만 연결되고, 게스트 계정은 안 됩니다.'
    },
    {
      question: 'AI 비서에 넘어간 내 일정은 어떻게 되나요?',
      answer: '개인정보처리방침과 이용약관에 적어 두었습니다. 연결하기 전에 읽어 보세요.'
    },
    {
      question: '그만 쓰고 싶으면요?',
      answer: '모모밋 설정의 연결된 앱에서 끊으세요.'
    }
  ];

  const chatScene = {
    label:
      'AI 비서에게 말로 저녁 약속을, 글로 식당 예약을 부탁하자 모모밋에 일정과 할 일이 생기는 대화 화면',
    assistant: 'AI 비서',
    placeholder: '부탁할 일을 적어 보세요',
    voice: '금요일 7시에 길동이랑 저녁 약속 넣어 줘',
    reply: '금요일 저녁 7시로 넣어 뒀어요.',
    schedule: { title: '길동이랑 저녁', when: '12월 18일(금) 오후 7:00' },
    typed: '식당 예약은 목요일까지 할 일로 넣어 줘',
    followUp: '목요일까지 할 일에 올려 뒀어요.',
    todo: { title: '식당 예약하기', when: '12월 17일(목)까지' }
  };

  // 도움말 링크는 지금 열리고, 배지는 아직 목록에 오르지 않아 누를 수 없다
  const providers = [
    {
      name: 'Claude',
      helpHref: 'https://support.claude.com/ko/articles/11175166',
      top: 'Claude 커넥터에서',
      big: '모모밋 추가하기',
      chip: '심의 중'
    },
    {
      name: 'ChatGPT',
      helpHref:
        'https://help.openai.com/ko-kr/articles/12584461-connecting-custom-mcp-servers-in-chatgpt',
      top: 'ChatGPT 앱에서',
      big: '모모밋 추가하기',
      chip: '심의 중'
    }
  ];

  const pageTitle = 'AI 비서에게 맡기는 일정과 할 일 | 모모밋';

  const description = 'AI 비서에게 말하면 모모밋 일정과 할 일을 대신 찾아보고 적어 둡니다.';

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

<SiteNav current="mcp" actionHref="/#/login" actionLabel="로그인" />

<main>
  <PageHero badge="AI 에이전트 연결" {description}>
    {#snippet title()}일정과 할 일,<br /><span>AI 비서에게 말로</span> 맡기세요{/snippet}
    {#snippet actions()}
      <a href="#connect" class="btn-primary">연결 방법 보기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
    {#snippet figure()}<AssistantChatFigure {...chatScene} />{/snippet}
  </PageHero>

  <div id="connect">
    <HowItWorks
      title="주소 하나로 연결합니다"
      steps={[
        {
          title: '모모밋 주소를 AI 비서에 넣으세요',
          text: 'AI 비서 설정에서 MCP를 추가할 때 아래 주소를 넣으세요.',
          copy: {
            value: 'https://mcp.momeet.date',
            label: '모모밋 MCP 주소 복사, https://mcp.momeet.date',
            done: '복사했어요',
            failed: '복사하지 못했어요. 주소를 직접 선택해 복사하세요.'
          }
        },
        {
          title: '모모밋에 로그인하세요',
          text: '연결한 AI 비서 솔루션에서 로그인 화면이 열립니다. 로그인하고 서비스를 이용하세요.'
        },
        {
          title: '어디까지 맡길지 고르세요',
          text: '자유롭게 여러분의 복잡한 일정을 AI 비서와 처리하세요.'
        }
      ]}
    />
    <div class="providers">
      <div class="how-inner">
        <h3>AI 비서별 추가 방법</h3>
        <p class="providers-lead">주소를 넣는 곳은 각 AI 비서의 도움말에 나와 있습니다.</p>
        <ul class="provider-list">
          {#each providers as provider (provider.name)}
            <li class="bento-card provider">
              <div class="provider-head">
                <h4>{provider.name}</h4>
                <a
                  href={provider.helpHref}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="{provider.name} 도움말에서 체험판 추가 방법 보기 (새 창)"
                >
                  체험판 추가 방법 보기 <span aria-hidden="true">↗</span>
                </a>
              </div>
              <span
                class="store-badge"
                role="img"
                aria-label="{provider.top} {provider.big}, {provider.chip}"
              >
                <span class="store-badge-text" aria-hidden="true">
                  <small>{provider.top}</small>
                  <strong>{provider.big}</strong>
                </span>
                <span class="store-badge-chip" aria-hidden="true">{provider.chip}</span>
              </span>
            </li>
          {/each}
        </ul>
      </div>
    </div>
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

<svelte:element this={'script'} src="/landing/copy.js"></svelte:element>

<style>
  /* 단계 띠(.how)와 같은 배경·같은 글 칸에 이어 붙여 한 덩어리로 보이게 한다 */
  #connect :global(.how) {
    display: flow-root;
    padding-bottom: 0;
  }

  .providers {
    padding: 1rem 2rem 6rem;
    background: var(--surface-alt);
  }

  .providers h3 {
    font-size: 1.1rem;
    font-weight: 700;
    margin: 0 0 0.25rem;
  }

  .providers-lead {
    font-size: 0.9rem;
    color: var(--ink-light);
    margin: 0 0 1.25rem;
    word-break: keep-all;
  }

  .provider-list {
    list-style: none;
    margin: 0;
    padding: 0;
    display: grid;
    gap: 1rem;
  }

  @media (min-width: 641px) {
    .provider-list {
      grid-template-columns: 1fr 1fr;
    }
  }

  /* 위에서부터 누구(이름), 지금 할 일(도움말 링크), 곧 생길 것(배지) 차례다 */
  .provider {
    display: grid;
    gap: 1rem;
    padding: 1.25rem;
  }

  .provider-head {
    display: flex;
    align-items: baseline;
    justify-content: space-between;
    gap: 0.75rem;
  }

  .provider h4 {
    font-size: 1.25rem;
    font-weight: 700;
    margin: 0;
  }

  .provider a {
    flex: none;
    font-size: 0.9375rem;
    font-weight: 600;
    color: var(--accent);
    text-decoration: none;
  }

  .provider a:hover {
    color: var(--accent-hover);
    text-decoration: underline;
  }

  /* 앱 장터 내려받기 배지 모양. 아직 누를 수 없어 테두리를 점선으로 둔다 */
  .store-badge {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 0.75rem;
    padding: 0.625rem 0.875rem;
    border: 1px dashed rgba(0, 0, 0, 0.25);
    border-radius: var(--radius-md);
    cursor: default;
  }

  .store-badge-text {
    display: grid;
    line-height: 1.35;
  }

  .store-badge-text small {
    font-size: 0.75rem;
    color: var(--ink-light);
  }

  .store-badge-text strong {
    font-size: 1rem;
    font-weight: 700;
    color: var(--ink-light);
  }

  .store-badge-chip {
    flex: none;
    font-size: 0.75rem;
    font-weight: 600;
    padding: 0.2rem 0.6rem;
    border-radius: 50px;
    background: var(--surface-alt);
    color: var(--ink-light);
  }

  @media (max-width: 640px) {
    .providers {
      padding: 1rem 1.5rem 4rem;
    }
  }
</style>
