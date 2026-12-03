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

<!-- auth가 Google 로그인을 켜지 않았으면 Google 버튼이 없다 -->
<Story name="처음 열었을 때" exportName="Empty" />

<!-- auth가 Google 로그인을 켜면 로그인 버튼 아래에 Google 버튼이 생긴다 -->
<Story
  name="Google 로그인 제공"
  exportName="WithGoogle"
  args={{ google: 'idle', ongoogle: fn() }}
/>

<Story
  name="Google 로그인 제공, 어두운 화면"
  exportName="WithGoogleDark"
  globals={{ theme: 'dark' }}
  args={{ google: 'idle', ongoogle: fn() }}
/>

<!-- auth가 Google 로그인을 켰는지 묻는 동안. 같은 자리·크기의 막힌 버튼을 두어 화면이 움직이지 않게 한다 -->
<Story
  name="Google 로그인을 켰는지 묻는 중"
  exportName="GoogleWaiting"
  args={{ disabled: true, google: 'waiting', ongoogle: fn() }}
/>

<Story
  name="Google 로그인을 켰는지 묻는 중, 어두운 화면"
  exportName="GoogleWaitingDark"
  globals={{ theme: 'dark' }}
  args={{ disabled: true, google: 'waiting', ongoogle: fn() }}
/>

<!-- Google 버튼을 누른 뒤 Google로 넘어가는 중 -->
<Story
  name="Google로 넘어가는 중"
  exportName="GoogleStarting"
  args={{ disabled: true, google: 'starting', ongoogle: fn() }}
/>

<Story
  name="Google로 넘어가는 중, 어두운 화면"
  exportName="GoogleStartingDark"
  globals={{ theme: 'dark' }}
  args={{ disabled: true, google: 'starting', ongoogle: fn() }}
/>

<!-- 게스트를 받는 모임에서 시작한 로그인. 입력 칸 없이 참여 방법부터 고른다. 게스트 참여가 맨 위이고, 계정이 있으면 Google이나 이메일로 로그인한다 -->
<Story
  name="게스트를 받는 모임에서 시작함"
  exportName="WithGuest"
  args={{ google: 'idle', ongoogle: fn(), onguest: fn() }}
/>

<Story name="게스트를 받는 모임, Google 없음" exportName="WithGuestOnly" args={{ onguest: fn() }} />

<!-- 참여 방법에서 이메일로 로그인을 골랐을 때. 돌아가기를 누르면 참여 방법으로 돌아간다 -->
<Story
  name="게스트를 받는 모임, 이메일로 로그인"
  exportName="WithGuestEmail"
  args={{
    google: 'idle',
    ongoogle: fn(),
    onguest: fn(),
    emailOpen: true,
    email: 'haneul@example.com',
    password: 'momeet-2026'
  }}
/>

<Story
  name="게스트를 받는 모임, 이메일이나 비밀번호가 틀림"
  exportName="WithGuestEmailWrongPassword"
  args={{
    google: 'idle',
    ongoogle: fn(),
    onguest: fn(),
    emailOpen: true,
    email: 'haneul@example.com',
    password: 'momeet-2025',
    notice: { text: '이메일 또는 비밀번호가 올바르지 않습니다', tone: 'error' }
  }}
/>

<!-- Google의 이메일로 이미 가입한 계정이 있을 때. 그 계정의 비밀번호로 로그인하면 Google이 연결된다 -->
<Story
  name="Google 계정 연결"
  exportName="AccountLink"
  args={{ linkEmail: 'haneul@example.com', google: 'idle', ongoogle: fn() }}
/>

<Story
  name="Google 계정 연결 중 비밀번호가 틀림"
  exportName="AccountLinkWrongPassword"
  args={{
    linkEmail: 'haneul@example.com',
    password: 'momeet-2025',
    notice: { text: '이메일 또는 비밀번호가 올바르지 않습니다', tone: 'error' }
  }}
/>

<!-- 처음 가입한 방법이 아닌 방법으로 로그인하려 할 때 -->
<Story
  name="다른 방법으로 가입한 이메일"
  exportName="OtherMethod"
  args={{
    google: 'idle',
    ongoogle: fn(),
    notice: {
      text: '이미 가입된 이메일입니다.\n처음 가입한 방법으로 로그인해주세요',
      tone: 'error'
    }
  }}
/>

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

<!-- 인가 요청 없는 플로우로 로그인한 경우. 돌아갈 곳이 없어 로그인했다는 것만 알린다 -->
<Story name="로그인함" exportName="SignedIn" args={{ signedIn: true }} />

<!-- 인가 요청이 만료되었거나 없을 때. 앱에서 로그인을 다시 시작한다 -->
<Story name="요청 시간이 지남" exportName="RequestExpired" args={{ expired: true }} />
