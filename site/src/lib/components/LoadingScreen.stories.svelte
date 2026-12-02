<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import LoadingScreen from './LoadingScreen.svelte';

  const { Story } = defineMeta({
    title: 'Components/LoadingScreen',
    component: LoadingScreen,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story name="앱을 여는 중" exportName="App" args={{ text: '잠시만 기다려 주세요' }} />

<Story
  name="체험하기"
  exportName="Demo"
  args={{ title: '가입 없이 체험하기', text: '일정을 할 일로 바꾸고 타이머로 집중해 보세요.' }}
/>
