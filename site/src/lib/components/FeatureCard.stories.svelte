<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import '#lib/landing/meet.css';
  import { landingBody } from './landing-body.js';
  import FeatureCard from './FeatureCard.svelte';

  const { Story } = defineMeta({
    title: 'Components/FeatureCard',
    component: FeatureCard,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story
  name="글만"
  exportName="TextOnly"
  args={{ title: '휴식', text: '집중이 끝나면 5분 쉬고 다시 시작합니다.' }}
/>

<Story name="아이콘과 링크(랜딩)" exportName="IconAndLink" asChild>
  <div style="max-width: 460px">
    <FeatureCard title="투두리스트" text="태그로 분류해서 놓치는 일 없이.">
      {#snippet media()}
        <div class="bento-card-icon todo">
          <img src="/landing/svg/icon-todo.svg" alt="" width="24" height="24" />
        </div>
      {/snippet}
      <p><a href="/demo">체험하기 →</a></p>
    </FeatureCard>
  </div>
</Story>

<Story name="그림(모임 소개의 받는 방식)" exportName="Art" asChild>
  <div style="max-width: 300px">
    <FeatureCard title="요일별" text="매주 모일 때, 한 주 중 어느 요일이 되는지 맞춥니다.">
      {#snippet media()}
        <svg class="meet-mode-art" viewBox="0 0 120 64" width="120" height="64" aria-hidden="true">
          <g fill="#2563eb">
            <rect x="2" y="22" width="14" height="22" rx="3" opacity="0.15" />
            <rect x="19" y="22" width="14" height="22" rx="3" opacity="0.55" />
            <rect x="36" y="22" width="14" height="22" rx="3" />
            <rect x="53" y="22" width="14" height="22" rx="3" opacity="0.15" />
            <rect x="70" y="22" width="14" height="22" rx="3" />
            <rect x="87" y="22" width="14" height="22" rx="3" opacity="0.55" />
            <rect x="104" y="22" width="14" height="22" rx="3" opacity="0.15" />
          </g>
        </svg>
      {/snippet}
    </FeatureCard>
  </div>
</Story>

<Story name="넓은 카드(긴 글과 링크 둘)" exportName="Wide" asChild>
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
</Story>
