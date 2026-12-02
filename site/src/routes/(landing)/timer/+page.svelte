<script lang="ts">
  import { jsonLdScript } from '#lib/landing/json-ld.js';
  import ConsentBanner from '#lib/components/ConsentBanner.svelte';
  import PageHero from '#lib/components/PageHero.svelte';
  import SiteFooter from '#lib/components/SiteFooter.svelte';
  import SiteNav from '#lib/components/SiteNav.svelte';
  import '#lib/landing/meet.css';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "name": "할 일과 이어지는 집중 타이머 | 모모밋",
        "url": "https://mo.momeet.date/timer",
        "description": "할 일을 골라 바로 시작하는 집중 타이머. 뽀모도로처럼 25분 집중하고 5분 쉬고, 할 일마다 집중한 시간이 쌓입니다.",
        "isPartOf": {
          "@type": "WebSite",
          "@id": "https://mo.momeet.date/#website",
          "name": "모모밋",
          "url": "https://mo.momeet.date/"
        },
        "inLanguage": "ko"
      },
      {
        "@type": "FAQPage",
        "url": "https://mo.momeet.date/timer",
        "mainEntity": [
          {
            "@type": "Question",
            "name": "가입해야 쓸 수 있나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "가입하지 않아도 체험하기에서 할 일로 타이머를 시작해 볼 수 있습니다. 집중한 시간을 남기려면 무료로 가입합니다."
            }
          },
          {
            "@type": "Question",
            "name": "다른 타이머와 무엇이 다른가요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "타이머가 할 일에 붙어 있습니다. 무엇에 얼마나 집중했는지 할 일마다 쌓여 보이고, 달력의 시험 일정을 할 일로 바꿔 바로 시작합니다."
            }
          },
          {
            "@type": "Question",
            "name": "뽀모도로처럼 쓸 수 있나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "네. 25분 집중하고 5분 쉬는 흐름으로 쓰고, 시간은 원하는 대로 바꿉니다."
            }
          },
          {
            "@type": "Question",
            "name": "휴대폰에서도 되나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "네. 앱을 설치하지 않고 브라우저에서 씁니다. 컴퓨터에서 시작한 타이머가 휴대폰에서도 실시간으로 같이 흐릅니다."
            }
          }
        ]
      }
    ]
  }
  `;
</script>

<svelte:head>
  <meta
    name="description"
    content="할 일을 골라 바로 시작하는 집중 타이머. 뽀모도로처럼 25분 집중하고 5분 쉬고, 할 일마다 집중한 시간이 쌓입니다."
  />

  <meta property="og:type" content="website" />
  <meta property="og:url" content="https://mo.momeet.date/timer" />
  <meta property="og:title" content="할 일과 이어지는 집중 타이머 | 모모밋" />
  <meta
    property="og:description"
    content="할 일을 골라 바로 시작하는 집중 타이머. 뽀모도로처럼 25분 집중하고 5분 쉬고, 할 일마다 집중한 시간이 쌓입니다."
  />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/timer" />
  <meta name="twitter:title" content="할 일과 이어지는 집중 타이머 | 모모밋" />
  <meta
    name="twitter:description"
    content="할 일을 골라 바로 시작하는 집중 타이머. 뽀모도로처럼 25분 집중하고 5분 쉬고, 할 일마다 집중한 시간이 쌓입니다."
  />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/timer" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <link rel="apple-touch-icon" href="/gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />

  <title>할 일과 이어지는 집중 타이머 | 모모밋</title>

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
  <PageHero
    badge="집중 타이머"
    description="할 일 옆 재생 버튼으로 타이머를 시작하면, 집중한 시간이 그 할 일에 쌓입니다."
  >
    {#snippet title()}할 일을 고르고,<br /><span>바로 집중</span>하세요{/snippet}
    {#snippet actions()}
      <a href="/demo" class="btn-primary">체험하기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
  </PageHero>

  <section class="how">
    <div class="how-inner">
      <p class="bento-label">How it works</p>
      <h2 class="bento-title">고르고, 시작하고, 남기세요</h2>
      <ol class="how-list">
        <li class="how-item visible">
          <div>
            <h3>할 일을 고르세요</h3>
            <p>할 일 옆 재생 버튼을 누르면 그 할 일을 고른 채 타이머 창이 열립니다.</p>
          </div>
        </li>
        <li class="how-item visible">
          <div>
            <h3>집중 시간을 정하고 시작하세요</h3>
            <p>15분, 25분, 45분, 60분 중에 고르거나 직접 넣고 시작합니다.</p>
          </div>
        </li>
        <li class="how-item visible">
          <div>
            <h3>집중한 흔적이 남습니다</h3>
            <p>타이머 목록에 시작과 끝 시각이 남고, 할 일마다 집중한 시간이 더해져 보입니다.</p>
          </div>
        </li>
      </ol>
    </div>
  </section>

  <section class="bento">
    <p class="bento-label">Features</p>
    <h2 class="bento-title">타이머로 할 수 있는 것</h2>
    <div class="meet-modes">
      <article class="bento-card visible">
        <h3>어디서나 같은 타이머</h3>
        <p>컴퓨터에서 시작한 타이머가 휴대폰에서도 실시간으로 같이 흐릅니다.</p>
      </article>
      <article class="bento-card visible">
        <h3>휴식</h3>
        <p>집중이 끝나면 5분 쉬고 다시 시작합니다.</p>
      </article>
      <article class="bento-card visible">
        <h3>친구와 함께 (준비 중)</h3>
        <p>곧 친구에게 내 타이머를 보여 줄 수 있습니다.</p>
      </article>
    </div>
  </section>

  <section class="bento">
    <p class="bento-label">FAQ</p>
    <h2 class="bento-title">자주 묻는 질문</h2>
    <dl class="faq-list">
      <div class="faq-item">
        <dt>가입해야 쓸 수 있나요?</dt>
        <dd>
          가입하지 않아도 체험하기에서 할 일로 타이머를 시작해 볼 수 있습니다. 집중한 시간을
          남기려면 무료로 가입합니다.
        </dd>
      </div>
      <div class="faq-item">
        <dt>다른 타이머와 무엇이 다른가요?</dt>
        <dd>
          타이머가 할 일에 붙어 있습니다. 무엇에 얼마나 집중했는지 할 일마다 쌓여 보이고, 달력의
          시험 일정을 할 일로 바꿔 바로 시작합니다.
        </dd>
      </div>
      <div class="faq-item">
        <dt>뽀모도로처럼 쓸 수 있나요?</dt>
        <dd>네. 25분 집중하고 5분 쉬는 흐름으로 쓰고, 시간은 원하는 대로 바꿉니다.</dd>
      </div>
      <div class="faq-item">
        <dt>휴대폰에서도 되나요?</dt>
        <dd>
          네. 앱을 설치하지 않고 브라우저에서 씁니다. 컴퓨터에서 시작한 타이머가 휴대폰에서도
          실시간으로 같이 흐릅니다.
        </dd>
      </div>
    </dl>
  </section>

  <section class="cta">
    <div class="cta-inner">
      <img
        class="meet-mascot"
        src="/landing/img/momo-mascot-320.webp"
        srcset="/landing/img/momo-mascot-320.webp 320w, /landing/img/momo-mascot-640.webp 640w"
        sizes="160px"
        width="160"
        height="128"
        alt=""
        loading="lazy"
        decoding="async"
      />
      <h2>가입 없이 먼저 써 보세요</h2>
      <p>체험하기에서 할 일로 타이머를 시작해 봅니다.</p>
      <a href="/demo" class="btn-primary">체험하기</a>
    </div>
  </section>
</main>

<SiteFooter />

<ConsentBanner />

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>
