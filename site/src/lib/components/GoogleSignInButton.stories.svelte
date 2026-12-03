<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import GoogleSignInButton from './GoogleSignInButton.svelte';

  // 로그인·회원가입 화면의 Google 로그인 버튼. 앱의 버튼과 같고, 색은 Google 브랜딩 가이드라인의 밝은·어두운 테마다
  const { Story } = defineMeta({
    title: 'Components/GoogleSignInButton',
    component: GoogleSignInButton,
    tags: ['autodocs'],
    args: { onclick: fn() }
  });
</script>

<Story name="누를 수 있음" exportName="Idle" />

<Story name="누를 수 있음, 어두운 화면" exportName="IdleDark" globals={{ theme: 'dark' }} />

<!-- auth가 Google 로그인을 켰는지 묻는 동안 -->
<Story name="켰는지 묻는 중" exportName="Waiting" args={{ state: 'waiting' }} />

<Story
  name="켰는지 묻는 중, 어두운 화면"
  exportName="WaitingDark"
  globals={{ theme: 'dark' }}
  args={{ state: 'waiting' }}
/>

<!-- 누른 뒤 Google로 넘어가는 중 -->
<Story name="Google로 넘어가는 중" exportName="Starting" args={{ state: 'starting' }} />

<Story
  name="Google로 넘어가는 중, 어두운 화면"
  exportName="StartingDark"
  globals={{ theme: 'dark' }}
  args={{ state: 'starting' }}
/>
