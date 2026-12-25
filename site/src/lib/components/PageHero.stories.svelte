<script module lang="ts">
  import { defineMeta } from '@storybook/sveltekit';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import meetingPreview from './meeting-preview.svg';
  import PageHero from './PageHero.svelte';

  const { Story } = defineMeta({
    title: 'Components/PageHero',
    component: PageHero,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story name="집중 타이머 안내" exportName="Timer" asChild>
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
</Story>

<!-- 랜딩의 주 동작은 앱을 다 받기 전까지 흐리게 '가져오는 중'을 보이고, static/landing/script.js가 '체험하기'로 바꾼다 -->
<Story name="랜딩(앱을 가져오는 중)" exportName="Landing" asChild>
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
</Story>

<!-- 모임 화면 미리보기는 배포 때 찍으므로 같은 크기(360×900)의 자리 표시 그림을 쓴다 -->
<Story name="그림이 있는 첫 화면(모임 소개)" exportName="WithFigure" asChild>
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
        <img
          src={meetingPreview}
          width="360"
          height="900"
          alt="네 사람이 되는 시간을 칠하고, 모두 되는 시간이 추천으로 뜬 모임 화면"
        />
      </figure>
    {/snippet}
  </PageHero>
</Story>

<Story name="동작 하나" exportName="OneAction" asChild>
  <PageHero
    badge="모임 일정 조율"
    description="날짜를 고르고 링크를 보내면 각자 되는 시간을 칠하고, 모두가 되는 시간이 추천 시간으로 바로 보입니다."
  >
    {#snippet title()}모두 되는 시간,<br /><span>링크 하나로</span> 찾으세요{/snippet}
    {#snippet actions()}
      <a href="/meetings" class="btn-primary">모임 만들기</a>
    {/snippet}
  </PageHero>
</Story>

<Story name="긴 제목" exportName="LongTitle" asChild>
  <PageHero
    badge="모임 일정 조율"
    description="후보 날짜와 받는 방식을 고르면 모임 링크가 생깁니다. 링크를 복사해 단톡방에 붙이거나, 만나서 QR 코드를 보여 주세요."
  >
    {#snippet title()}단톡방에서 '언제 돼?'를<br /><span>몇 번씩 묻지 않고</span> 모두 되는 시간을 찾으세요{/snippet}
    {#snippet actions()}
      <a href="/meetings" class="btn-primary">모임 만들기</a>
      <a href="/#/landing" class="btn-ghost">모모밋 둘러보기 →</a>
    {/snippet}
  </PageHero>
</Story>

<Story
  name="좁은 화면(휴대폰)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
  asChild
>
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
</Story>
