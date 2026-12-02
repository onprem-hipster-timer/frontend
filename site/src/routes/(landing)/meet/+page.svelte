<script lang="ts">
  import { jsonLdScript } from '#lib/landing/json-ld.js';
  import CardSection from '#lib/components/CardSection.svelte';
  import ConsentBanner from '#lib/components/ConsentBanner.svelte';
  import FeatureCard from '#lib/components/FeatureCard.svelte';
  import HowItWorks from '#lib/components/HowItWorks.svelte';
  import PageHero from '#lib/components/PageHero.svelte';
  import SiteFooter from '#lib/components/SiteFooter.svelte';
  import SiteNav from '#lib/components/SiteNav.svelte';
  import '#lib/landing/meet.css';

  const jsonLd = `
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebApplication",
        "name": "모모밋 모임 일정 조율",
        "url": "https://mo.momeet.date/meet",
        "description": "약속 잡기와 일정 조율을 링크 하나로. 날짜를 고르고 링크를 보내면 모두가 되는 시간이 한눈에 보입니다.",
        "isPartOf": {
          "@type": "WebSite",
          "@id": "https://mo.momeet.date/#website",
          "name": "모모밋",
          "url": "https://mo.momeet.date/"
        },
        "applicationCategory": "ProductivityApplication",
        "operatingSystem": "Web",
        "inLanguage": "ko",
        "featureList": [
          "링크나 QR 코드로 보내기",
          "시간별·날짜별·요일별로 받기",
          "모두 되는 추천 시간",
          "게스트 참여"
        ]
      },
      {
        "@type": "FAQPage",
        "url": "https://mo.momeet.date/meet",
        "mainEntity": [
          {
            "@type": "Question",
            "name": "가입해야 하나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "모임을 만드는 사람은 로그인해야 합니다. 링크로 공유한 모임은 누구나 로그인 없이 볼 수 있고, 만든 사람이 게스트를 허용하면 닉네임과 비밀번호만으로 시간을 칠할 수 있습니다."
            }
          },
          {
            "@type": "Question",
            "name": "휴대폰에서도 되나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "네. 앱을 설치하지 않고 휴대폰 브라우저에서 링크를 열어 만들고 참여합니다."
            }
          },
          {
            "@type": "Question",
            "name": "시간 없이 날짜만 고를 수 있나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "네. 받는 방식을 날짜별로 고르면 되는 날만 받습니다. 매주 모이면 요일별로 받습니다. 시간별은 5일까지 받을 수 있습니다."
            }
          },
          {
            "@type": "Question",
            "name": "만든 뒤에 고칠 수 있나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "만든 사람은 모임 설정에서 제목, 날짜, 받는 방식, 시간, 공개 범위, 게스트 허용을 바꿀 수 있습니다. 참여자는 칠한 시간을 언제든 다시 고칠 수 있습니다."
            }
          },
          {
            "@type": "Question",
            "name": "웬투밋(when2meet)을 써 봤는데 비슷하게 쓰나요?",
            "acceptedAnswer": {
              "@type": "Answer",
              "text": "네. 링크를 받은 사람이 되는 시간을 칠하는 방식으로 씁니다. 날짜만 받거나 요일별로도 받고, 모두 되는 시간은 내 달력에 일정으로 넣습니다."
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
    content="약속 잡기와 일정 조율을 링크 하나로. 날짜를 고르고 링크를 보내면 모두가 되는 시간이 한눈에 보입니다."
  />

  <meta property="og:type" content="website" />
  <meta property="og:url" content="https://mo.momeet.date/meet" />
  <meta property="og:title" content="링크 하나로 모임 일정 조율 | 모모밋" />
  <meta
    property="og:description"
    content="약속 잡기와 일정 조율을 링크 하나로. 날짜를 고르고 링크를 보내면 모두가 되는 시간이 한눈에 보입니다."
  />
  <meta property="og:image" content="https://mo.momeet.date/preview.webp" />

  <meta name="twitter:card" content="summary_large_image" />
  <meta property="twitter:domain" content="mo.momeet.date" />
  <meta property="twitter:url" content="https://mo.momeet.date/meet" />
  <meta name="twitter:title" content="링크 하나로 모임 일정 조율 | 모모밋" />
  <meta
    name="twitter:description"
    content="약속 잡기와 일정 조율을 링크 하나로. 날짜를 고르고 링크를 보내면 모두가 되는 시간이 한눈에 보입니다."
  />
  <meta name="twitter:image" content="https://mo.momeet.date/preview.webp" />

  <link rel="canonical" href="https://mo.momeet.date/meet" />

  <!-- eslint-disable-next-line svelte/no-at-html-tags -- 이 파일에 적은 구조화 데이터다 -->
  {@html jsonLdScript(jsonLd)}

  <link rel="apple-touch-icon" href="/gwiyeowo.webp" />
  <link rel="icon" type="image/webp" href="/gwiyeowo.webp" />

  <title>링크 하나로 모임 일정 조율 | 모모밋</title>

  <script src="/landing/analytics.js"></script>

  <link
    rel="stylesheet"
    as="style"
    crossorigin=""
    href="https://cdn.jsdelivr.net/gh/orioncactus/pretendard@v1.3.9/dist/web/variable/pretendardvariable-dynamic-subset.min.css"
  />
</svelte:head>

<SiteNav current="meet" actionHref="/meetings" actionLabel="모임 만들기" />

<main>
  <PageHero
    badge="모임 일정 조율"
    description="날짜를 고르고 링크를 보내면 각자 되는 시간을 칠하고, 모두가 되는 시간이 추천 시간으로 바로 보입니다."
  >
    {#snippet title()}모두 되는 시간,<br /><span>링크 하나로</span> 찾으세요{/snippet}
    {#snippet actions()}
      <a href="/meetings" class="btn-primary">모임 만들기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
    {#snippet figure()}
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
      </figure>
    {/snippet}
  </PageHero>

  <HowItWorks
    title="만들고, 보내고, 확인하세요"
    steps={[
      {
        title: '날짜를 고르고 모임을 만드세요',
        text: '후보 날짜와 받는 방식을 고르면 모임 링크가 생깁니다.'
      },
      {
        title: '링크나 QR로 보내세요',
        text: '링크를 복사해 단톡방에 붙이거나, 만나서 QR 코드를 보여 주세요.'
      },
      {
        title: '모두 되는 시간을 확인하세요',
        text: '각자 되는 시간을 칠하면 많이 되는 시간부터 추천 시간에 모입니다.'
      }
    ]}
  />

  <CardSection label="Modes">
    {#snippet title()}모임에 맞게 세 가지로 받습니다{/snippet}
    <div class="bento-row">
      <FeatureCard title="시간별" text="5일 이내의 날짜에서 몇 시에 되는지 맞춥니다.">
        {#snippet media()}
          <svg
            class="meet-mode-art"
            viewBox="0 0 120 64"
            width="120"
            height="64"
            aria-hidden="true"
          >
            <g fill="#2563eb">
              <rect x="4" y="4" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="4" y="16" width="34" height="10" rx="2" />
              <rect x="4" y="28" width="34" height="10" rx="2" />
              <rect x="4" y="40" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="4" y="52" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="43" y="4" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="43" y="16" width="34" height="10" rx="2" opacity="0.55" />
              <rect x="43" y="28" width="34" height="10" rx="2" />
              <rect x="43" y="40" width="34" height="10" rx="2" />
              <rect x="43" y="52" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="82" y="4" width="34" height="10" rx="2" opacity="0.55" />
              <rect x="82" y="16" width="34" height="10" rx="2" opacity="0.15" />
              <rect x="82" y="28" width="34" height="10" rx="2" />
              <rect x="82" y="40" width="34" height="10" rx="2" opacity="0.55" />
              <rect x="82" y="52" width="34" height="10" rx="2" opacity="0.15" />
            </g>
          </svg>
        {/snippet}
      </FeatureCard>
      <FeatureCard title="날짜별" text="시간은 빼고 어느 날이 되는지만 맞춥니다.">
        {#snippet media()}
          <svg
            class="meet-mode-art"
            viewBox="0 0 120 64"
            width="120"
            height="64"
            aria-hidden="true"
          >
            <g fill="#2563eb">
              <rect x="2" y="4" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="19" y="4" width="14" height="14" rx="3" />
              <rect x="36" y="4" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="53" y="4" width="14" height="14" rx="3" opacity="0.55" />
              <rect x="70" y="4" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="87" y="4" width="14" height="14" rx="3" />
              <rect x="104" y="4" width="14" height="14" rx="3" />
              <rect x="2" y="25" width="14" height="14" rx="3" />
              <rect x="19" y="25" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="36" y="25" width="14" height="14" rx="3" opacity="0.55" />
              <rect x="53" y="25" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="70" y="25" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="87" y="25" width="14" height="14" rx="3" opacity="0.55" />
              <rect x="104" y="25" width="14" height="14" rx="3" />
              <rect x="2" y="46" width="14" height="14" rx="3" opacity="0.55" />
              <rect x="19" y="46" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="36" y="46" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="53" y="46" width="14" height="14" rx="3" />
              <rect x="70" y="46" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="87" y="46" width="14" height="14" rx="3" opacity="0.15" />
              <rect x="104" y="46" width="14" height="14" rx="3" opacity="0.55" />
            </g>
          </svg>
        {/snippet}
      </FeatureCard>
      <FeatureCard title="요일별" text="매주 모일 때, 한 주 중 어느 요일이 되는지 맞춥니다.">
        {#snippet media()}
          <svg
            class="meet-mode-art"
            viewBox="0 0 120 64"
            width="120"
            height="64"
            aria-hidden="true"
          >
            <g fill="#2563eb">
              <rect x="2" y="22" width="14" height="22" rx="3" opacity="0.15" />
              <rect x="19" y="22" width="14" height="22" rx="3" opacity="0.55" />
              <rect x="36" y="22" width="14" height="22" rx="3" />
              <rect x="53" y="22" width="14" height="22" rx="3" opacity="0.15" />
              <rect x="70" y="22" width="14" height="22" rx="3" />
              <rect x="87" y="22" width="14" height="22" rx="3" opacity="0.55" />
              <rect x="104" y="22" width="14" height="22" rx="3" opacity="0.15" />
            </g>
            <g fill="#777" font-size="11" font-family="inherit" text-anchor="middle">
              <text x="9" y="15">월</text>
              <text x="26" y="15">화</text>
              <text x="43" y="15">수</text>
              <text x="60" y="15">목</text>
              <text x="77" y="15">금</text>
              <text x="94" y="15">토</text>
              <text x="111" y="15">일</text>
            </g>
          </svg>
        {/snippet}
      </FeatureCard>
    </div>
  </CardSection>

  <section class="meet meet-guest">
    <div class="meet-inner">
      <p class="bento-label">Guest</p>
      <h2 class="bento-title">가입하지 않은 사람도 함께</h2>
      <p class="meet-desc">
        만든 사람이 게스트 참여를 켜 두면, 닉네임과 비밀번호만으로 들어와 시간을 칠할 수 있습니다.
      </p>
      <p class="meet-note">
        게스트 비밀번호는 바꾸거나 찾을 수 없습니다. 잊을까 걱정되면 로그인해서 참여하는 편이
        안전합니다.
      </p>
    </div>
  </section>

  <section class="bento">
    <p class="bento-label">FAQ</p>
    <h2 class="bento-title">자주 묻는 질문</h2>
    <dl class="faq-list">
      <div class="faq-item">
        <dt>가입해야 하나요?</dt>
        <dd>
          모임을 만드는 사람은 로그인해야 합니다. 링크로 공유한 모임은 누구나 로그인 없이 볼 수
          있고, 만든 사람이 게스트를 허용하면 닉네임과 비밀번호만으로 시간을 칠할 수 있습니다.
        </dd>
      </div>
      <div class="faq-item">
        <dt>휴대폰에서도 되나요?</dt>
        <dd>네. 앱을 설치하지 않고 휴대폰 브라우저에서 링크를 열어 만들고 참여합니다.</dd>
      </div>
      <div class="faq-item">
        <dt>시간 없이 날짜만 고를 수 있나요?</dt>
        <dd>
          네. 받는 방식을 날짜별로 고르면 되는 날만 받습니다. 매주 모이면 요일별로 받습니다.
          시간별은 5일까지 받을 수 있습니다.
        </dd>
      </div>
      <div class="faq-item">
        <dt>만든 뒤에 고칠 수 있나요?</dt>
        <dd>
          만든 사람은 모임 설정에서 제목, 날짜, 받는 방식, 시간, 공개 범위, 게스트 허용을 바꿀 수
          있습니다. 참여자는 칠한 시간을 언제든 다시 고칠 수 있습니다.
        </dd>
      </div>
      <div class="faq-item">
        <dt>웬투밋(when2meet)을 써 봤는데 비슷하게 쓰나요?</dt>
        <dd>
          네. 링크를 받은 사람이 되는 시간을 칠하는 방식으로 씁니다. 날짜만 받거나 요일별로도 받고,
          모두 되는 시간은 내 달력에 일정으로 넣습니다.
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
      <h2>다음 모임은 링크 하나로</h2>
      <p>로그인은 만들 때 한 번이면 됩니다.<br />넣은 내용은 로그인하고 돌아와도 그대로입니다.</p>
      <a href="/meetings" class="btn-primary">모임 만들기</a>
    </div>
  </section>
</main>

<SiteFooter />

<ConsentBanner />

<svelte:element this={'script'} src="/landing/previews.js"></svelte:element>

<svelte:element this={'script'} src="/landing/consent-banner.js"></svelte:element>
