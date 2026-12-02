<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn, userEvent, within } from 'storybook/test';
  import RegistrationScreen from './RegistrationScreen.svelte';

  // 회원가입 화면(/account/registration). 가입하면 이메일 인증 화면으로 간다
  const { Story } = defineMeta({
    title: 'Components/RegistrationScreen',
    component: RegistrationScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      email: '',
      password: '',
      loginHref: '/account/login',
      onsubmit: fn(),
      onlogout: fn()
    }
  });
</script>

<Story name="처음 열었을 때" exportName="Empty" />

<!-- auth가 Google 로그인을 켜면 회원가입 버튼 아래에 Google 버튼이 생긴다 -->
<Story
  name="Google 로그인 제공"
  exportName="WithGoogle"
  args={{ google: 'idle', ongoogle: fn() }}
/>

<Story
  name="입력함"
  exportName="Filled"
  args={{ email: 'haneul@example.com', password: 'momeet-2026' }}
/>

<!-- 확인 칸은 이 화면에서만 맞춰 보고, 다르면 보내지 않는다 -->
<Story
  name="비밀번호 확인이 다름"
  exportName="ConfirmMismatch"
  args={{ email: 'haneul@example.com', password: 'momeet-2026' }}
  play={async ({ canvasElement }) => {
    const canvas = within(canvasElement);

    await userEvent.type(canvas.getByLabelText('비밀번호 확인'), 'momeet-2025');
    await userEvent.click(canvas.getByRole('button', { name: '회원가입' }));
  }}
/>

<Story
  name="이미 가입된 이메일"
  exportName="AlreadyRegistered"
  args={{
    email: 'haneul@example.com',
    password: 'momeet-2026',
    notice: { text: '이미 가입된 이메일입니다', tone: 'error' }
  }}
/>

<Story
  name="쓸 수 없는 비밀번호"
  exportName="WeakPassword"
  args={{
    email: 'haneul@example.com',
    password: 'password',
    fieldErrors: { password: ['유출된 적이 있는 비밀번호입니다.\n다른 비밀번호를 사용해주세요'] }
  }}
/>

<Story
  name="가입하는 중"
  exportName="Submitting"
  args={{ email: 'haneul@example.com', password: 'momeet-2026', disabled: true }}
/>

<!-- 이 브라우저에 로그인한 계정이 있으면 가입을 시작할 수 없다 -->
<Story
  name="이미 로그인함"
  exportName="SignedIn"
  args={{ signedIn: true, notice: { text: '이미 로그인되어 있습니다', tone: 'error' } }}
/>
