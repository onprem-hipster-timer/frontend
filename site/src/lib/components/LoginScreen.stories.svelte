<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import LoginScreen from './LoginScreen.svelte';

  // 로그인 화면(/account/login). 앱이나 다른 서비스가 로그인을 요청하면 이 화면으로 온다
  const { Story } = defineMeta({
    title: 'Components/LoginScreen',
    component: LoginScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      email: '',
      password: '',
      registrationHref: '/account/registration',
      recoveryHref: '/account/recovery',
      onsubmit: fn()
    }
  });
</script>

<Story name="처음 열었을 때" exportName="Empty" />

<Story
  name="입력함"
  exportName="Filled"
  args={{ email: 'haneul@example.com', password: 'momeet-2026' }}
/>

<Story
  name="이메일이나 비밀번호가 틀림"
  exportName="WrongPassword"
  args={{
    email: 'haneul@example.com',
    password: 'momeet-2025',
    notice: { text: '이메일 또는 비밀번호가 올바르지 않습니다', tone: 'error' }
  }}
/>

<Story
  name="빈 칸으로 제출함"
  exportName="Required"
  args={{
    email: 'haneul@example.com',
    fieldErrors: { password: ['필수 항목을 입력해주세요'] }
  }}
/>

<Story
  name="제출하는 중"
  exportName="Submitting"
  args={{ email: 'haneul@example.com', password: 'momeet-2026', disabled: true }}
/>

<Story
  name="연결할 수 없음"
  exportName="Offline"
  args={{ disabled: true, notice: { text: '네트워크 연결을 확인해주세요', tone: 'error' } }}
/>

<!-- 앱을 거치지 않고 이 화면을 바로 열어 로그인한 경우. 돌아갈 곳이 없어 로그인했다는 것만 알린다 -->
<Story name="로그인함" exportName="SignedIn" args={{ signedIn: true }} />
