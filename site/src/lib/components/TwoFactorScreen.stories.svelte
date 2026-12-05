<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { createRawSnippet } from 'svelte';
  import { fn } from 'storybook/test';
  import TwoFactorScreen from './TwoFactorScreen.svelte';

  // 2차 인증 화면(/account/two-factor). 인증 앱 등록, 새로 만든 복구 코드, 등록한 계정의 관리를 보인다.
  // 사람 확인 상자는 눌러야 할 때만 자리를 차지하므로 여기서는 비워 둔다(실제 상자는 TurnstileBox)
  const turnstileBox = createRawSnippet(() => ({ render: () => '<div></div>' }));

  // Kratos가 주는 것과 같은 모양의 QR 코드(시험용 계정 haneul@example.com)
  const setup = {
    qr: 'data:image/png;base64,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',
    secret: 'V4A2LMDBGGRRGYX27WDG25RVD3AZ437W'
  };

  const codes = [
    'dofv46as',
    '18ysupgr',
    '679kahlg',
    'w5u9bslb',
    'mvool9sz',
    '0yio5a0q',
    '2fqqq027',
    'tpzpxpqi',
    'h40rk8v9',
    '53lcfd4o',
    'rxbnvfdn',
    '3lwt02dt'
  ];

  const { Story } = defineMeta({
    title: 'Components/TwoFactorScreen',
    component: TwoFactorScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      view: 'enrol',
      setup,
      code: '',
      turnstileBox,
      onenrol: fn(),
      onconfirmcodes: fn(),
      onreplace: fn(),
      onregenerate: fn(),
      onturnoff: fn()
    }
  });
</script>

<!-- 앱의 설정에서 열었다 -->
<Story name="등록" exportName="Enrol" />

<!-- 2차 인증을 요구하는 클라이언트의 로그인 중에 등록하지 않은 계정이 왔다 -->
<Story name="로그인 중 등록" exportName="EnrolDuringLogin" args={{ reason: 'login' }} />

<Story name="새 기기에 등록" exportName="EnrolReplace" args={{ reason: 'replace' }} />

<Story
  name="등록 코드가 틀림"
  exportName="EnrolWrongCode"
  args={{ code: '123456', fieldErrors: { totp_code: ['코드가 올바르지 않습니다'] } }}
/>

<Story name="복구 코드" exportName="Codes" args={{ view: 'codes', codes }} />

<Story name="관리" exportName="Manage" args={{ view: 'manage', setup: null }} />

<!-- 등록을 마치고 앱의 설정으로 돌아갈 주소가 있다 -->
<Story
  name="관리, 켰다고 알림"
  exportName="ManageEnabled"
  args={{
    view: 'manage',
    setup: null,
    notice: { text: '2차 인증을 켰습니다', tone: 'info' },
    returnHref: 'https://mo.momeet.date/#/settings'
  }}
/>
