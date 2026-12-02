<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import CardSection from './CardSection.svelte';
  import FeatureCard from './FeatureCard.svelte';

  const { Story } = defineMeta({
    title: 'Components/CardSection',
    component: CardSection,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story name="한 줄에 셋(타이머 안내)" exportName="Row" asChild>
  <CardSection label="Features">
    {#snippet title()}타이머로 할 수 있는 것{/snippet}
    <div class="bento-row">
      <FeatureCard
        title="어디서나 같은 타이머"
        text="컴퓨터에서 시작한 타이머가 휴대폰에서도 실시간으로 같이 흐릅니다."
      />
      <FeatureCard title="휴식" text="집중이 끝나면 5분 쉬고 다시 시작합니다." />
      <FeatureCard
        title="친구와 함께 (준비 중)"
        text="곧 친구에게 내 타이머를 보여 줄 수 있습니다."
      />
    </div>
  </CardSection>
</Story>

<Story name="둘씩, 넓은 카드 하나(랜딩)" exportName="Grid" asChild>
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
        <p><a href="/demo">체험하기 →</a></p>
      </FeatureCard>
      <FeatureCard title="투두리스트" text="태그로 분류해서 놓치는 일 없이.">
        {#snippet media()}
          <div class="bento-card-icon todo">
            <img src="/landing/svg/icon-todo.svg" alt="" width="24" height="24" />
          </div>
        {/snippet}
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
        <div class="bento-card-links">
          <p><a href="/timer">타이머 알아보기 →</a></p>
          <p><a href="/demo">체험하기 →</a></p>
        </div>
      </FeatureCard>
    </div>
  </CardSection>
</Story>

<Story
  name="좁은 화면(휴대폰)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
  asChild
>
  <CardSection label="Features">
    {#snippet title()}타이머로 할 수 있는 것{/snippet}
    <div class="bento-row">
      <FeatureCard
        title="어디서나 같은 타이머"
        text="컴퓨터에서 시작한 타이머가 휴대폰에서도 실시간으로 같이 흐릅니다."
      />
      <FeatureCard title="휴식" text="집중이 끝나면 5분 쉬고 다시 시작합니다." />
      <FeatureCard
        title="친구와 함께 (준비 중)"
        text="곧 친구에게 내 타이머를 보여 줄 수 있습니다."
      />
    </div>
  </CardSection>
</Story>
