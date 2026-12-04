<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn, userEvent, within } from 'storybook/test';
  import NewPasswordScreen from './NewPasswordScreen.svelte';

  // 비밀번호 변경 화면(/account/settings). 비밀번호 재설정에서 코드를 확인하면 이 화면으로 온다
  const { Story } = defineMeta({
    title: 'Components/NewPasswordScreen',
    component: NewPasswordScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      account: 'haneul@example.com',
      password: '',
      loginHref: '/account/login',
      recoveryHref: '/account/recovery',
      onsubmit: fn()
    }
  });
</script>

<!-- 비밀번호 재설정에서 코드를 확인한 직후 -->
<Story name="코드를 확인함" exportName="Verified" />

<!-- 확인 칸을 비우고 누르면 보내지 않고 다시 입력하라고 알린다 -->
<Story
  name="확인 칸을 비움"
  exportName="ConfirmEmpty"
  args={{ password: 'momeet-2027' }}
  play={async ({ canvasElement }) => {
    await userEvent.click(within(canvasElement).getByRole('button', { name: '비밀번호 변경' }));
  }}
/>

<Story
  name="이메일과 비슷한 비밀번호"
  exportName="SimilarToEmail"
  args={{
    password: 'haneul2026',
    fieldErrors: { password: ['이메일과 비슷한 비밀번호는 쓸 수 없습니다'] }
  }}
/>

<Story
  name="바꾸는 중"
  exportName="Submitting"
  args={{ password: 'momeet-2026', disabled: true }}
/>

<Story name="바꿈" exportName="Done" args={{ done: true }} />

<!-- 이 브라우저의 앱이 로그인되어 있으면 앱으로 돌아가게 한다 -->
<Story
  name="앱에 로그인한 채 바꿈"
  exportName="DoneAppSignedIn"
  args={{ done: true, appSignedIn: true }}
/>

<!-- 코드 확인 없이 이 화면을 열었거나 확인한 지 오래되었다 -->
<Story
  name="본인 확인이 필요함"
  exportName="NeedsRecovery"
  args={{
    needsRecovery: true,
    notice: {
      text: '비밀번호를 바꾸려면 메일로 받은 코드로 본인을 확인해주세요',
      tone: 'error'
    }
  }}
/>
