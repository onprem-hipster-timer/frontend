<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import AuthErrorScreen from './AuthErrorScreen.svelte';

  // 오류 화면(/account/error). 메일의 링크가 만료되었을 때처럼 Kratos가 진행할 수 없을 때 온다
  const { Story } = defineMeta({
    title: 'Components/AuthErrorScreen',
    component: AuthErrorScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: { errorId: '', detail: '', loginHref: '/account/login' }
  });
</script>

<Story
  name="오류 내용이 있음"
  exportName="WithDetail"
  args={{
    errorId: '9f2c7a1e-4b3d-4c8e-a6f0-2d5b8e1c7a94',
    detail: '403 | The request was rejected to protect you from Cross-Site-Request-Forgery'
  }}
/>

<Story name="오류 내용을 찾지 못함" exportName="NotFound" />
