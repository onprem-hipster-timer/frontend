<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import CtaBand from './CtaBand.svelte';

  const { Story } = defineMeta({
    title: 'Components/CtaBand',
    component: CtaBand,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story name="마스코트와 두 줄 글(모임 소개)" exportName="Meet" asChild>
  <CtaBand title="다음 모임은 링크 하나로" mascot>
    {#snippet text()}로그인은 만들 때 한 번이면 됩니다.<br />넣은 내용은 로그인하고 돌아와도
      그대로입니다.{/snippet}
    {#snippet action()}<a href="/meetings" class="btn-primary">모임 만들기</a>{/snippet}
  </CtaBand>
</Story>

<Story name="마스코트 없이(랜딩)" exportName="Landing" asChild>
  <CtaBand title="오늘부터 써보세요">
    {#snippet text()}가입은 30초. 복잡한 설정 없이 바로 시작할 수 있습니다.{/snippet}
    {#snippet action()}<a href="/#/signup" class="btn-primary">무료로 시작하기</a>{/snippet}
  </CtaBand>
</Story>

<!-- 랜딩에서는 앱을 다 받기 전까지 버튼이 흐리게 '가져오는 중'을 보이고, static/landing/script.js가 바꾼다 -->
<Story name="랜딩(앱을 가져오는 중)" exportName="LandingLoading" asChild>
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
</Story>

<Story
  name="좁은 화면(휴대폰, 타이머 안내)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
  asChild
>
  <CtaBand title="가입 없이 먼저 써 보세요" mascot>
    {#snippet text()}체험하기에서 할 일로 타이머를 시작해 봅니다.{/snippet}
    {#snippet action()}<a href="/demo" class="btn-primary">체험하기</a>{/snippet}
  </CtaBand>
</Story>
