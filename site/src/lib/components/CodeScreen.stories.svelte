<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import CodeScreen from './CodeScreen.svelte';

  // 메일로 받은 코드를 넣는 화면. 이메일 인증(/account/verification)과 비밀번호 재설정(/account/recovery)이 쓴다
  const { Story } = defineMeta({
    title: 'Components/CodeScreen',
    component: CodeScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      kind: 'verification',
      step: 'sent_email',
      email: '',
      code: '',
      loginHref: '/account/login',
      onsendemail: fn(),
      onsubmitcode: fn(),
      onresend: fn(),
      onlogout: fn()
    }
  });
</script>

<!-- 가입 직후. 메일로 코드를 이미 보냈다 -->
<Story
  name="이메일 인증, 코드를 보냄"
  exportName="VerificationSent"
  args={{ sentTo: 'haneul@example.com' }}
/>

<Story
  name="이메일 인증, 코드가 틀림"
  exportName="VerificationWrongCode"
  args={{
    sentTo: 'haneul@example.com',
    code: '123456',
    notice: { text: '코드가 올바르지 않거나 이미 사용되었습니다', tone: 'error' }
  }}
/>

<!-- 주소를 직접 열면 코드를 받을 이메일부터 묻는다 -->
<Story
  name="이메일 인증, 이메일 입력"
  exportName="VerificationEmail"
  args={{ step: 'choose_method' }}
/>

<Story name="이메일 인증, 마침" exportName="VerificationDone" args={{ step: 'passed_challenge' }} />

<Story
  name="비밀번호 재설정, 이메일 입력"
  exportName="RecoveryEmail"
  args={{ kind: 'recovery', step: 'choose_method', email: 'haneul@example.com' }}
/>

<Story
  name="비밀번호 재설정, 코드 확인하는 중"
  exportName="RecoverySubmitting"
  args={{
    kind: 'recovery',
    sentTo: 'haneul@example.com',
    code: '482915',
    disabled: true
  }}
/>

<Story
  name="비밀번호 재설정, 메일을 보낼 수 없는 주소"
  exportName="RecoveryAddressRejected"
  args={{
    kind: 'recovery',
    step: 'choose_method',
    email: 'haneul@example',
    notice: { text: '이 주소로는 메일을 보낼 수 없습니다. 다른 주소를 입력해주세요', tone: 'error' }
  }}
/>

<Story
  name="비밀번호 재설정, 이미 로그인함"
  exportName="RecoverySignedIn"
  args={{
    kind: 'recovery',
    step: 'choose_method',
    signedIn: true,
    notice: { text: '이미 로그인되어 있습니다', tone: 'error' }
  }}
/>
