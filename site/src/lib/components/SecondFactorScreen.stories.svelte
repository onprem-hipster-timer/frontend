<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { createRawSnippet } from 'svelte';
  import { fn } from 'storybook/test';
  import SecondFactorScreen from './SecondFactorScreen.svelte';

  // 로그인의 2차 인증 단계. 2차 인증을 등록한 계정이 비밀번호를 마치면 나온다(/account/login).
  // 사람 확인 상자는 눌러야 할 때만 자리를 차지하므로 여기서는 비워 둔다(실제 상자는 TurnstileBox)
  const turnstileBox = createRawSnippet(() => ({ render: () => '<div></div>' }));

  const { Story } = defineMeta({
    title: 'Components/SecondFactorScreen',
    component: SecondFactorScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      method: 'totp',
      code: '',
      turnstileBox,
      onswitch: fn(),
      onsubmit: fn()
    }
  });
</script>

<Story name="인증 앱 코드" exportName="Totp" />

<Story
  name="인증 앱 코드가 틀림"
  exportName="TotpWrong"
  args={{ code: '123456', notice: { text: '코드가 올바르지 않습니다', tone: 'error' } }}
/>

<Story name="코드 확인하는 중" exportName="Submitting" args={{ code: '482915', disabled: true }} />

<!-- 인증 앱을 쓸 수 없어 '복구 코드로 로그인'을 눌렀다 -->
<Story name="복구 코드" exportName="RecoveryCode" args={{ method: 'lookup_secret' }} />

<Story
  name="이미 쓴 복구 코드"
  exportName="RecoveryCodeUsed"
  args={{
    method: 'lookup_secret',
    code: 'dofv46as',
    notice: { text: '이미 사용한 복구 코드입니다', tone: 'error' }
  }}
/>

<!-- 인증 앱 없이 복구 코드만 남은 계정은 바꿀 방법이 없다 -->
<Story
  name="복구 코드만 남은 계정"
  exportName="RecoveryCodeOnly"
  args={{ method: 'lookup_secret', onswitch: undefined }}
/>
