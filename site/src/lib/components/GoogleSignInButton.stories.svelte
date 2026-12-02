<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import GoogleSignInButton from './GoogleSignInButton.svelte';

  // 로그인·회원가입 화면의 Google 로그인 버튼. auth가 Google 로그인을 켰을 때만 화면에 나온다
  const { Story } = defineMeta({
    title: 'Components/GoogleSignInButton',
    component: GoogleSignInButton,
    tags: ['autodocs'],
    args: { onclick: fn() }
  });
</script>

<Story name="누를 수 있음" exportName="Default" />

<!-- 화면이 플로우를 받기 전이거나, 누른 뒤 Google로 넘어가는 중 -->
<Story name="누를 수 없음" exportName="Disabled" args={{ disabled: true }} />
