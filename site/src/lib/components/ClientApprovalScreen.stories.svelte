<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import ClientApprovalScreen from './ClientApprovalScreen.svelte';

  // 클라이언트 승인 화면(/account/consent). 다른 서비스가 momeet 계정으로 로그인하려 할 때 계속할지 묻는다
  const { Story } = defineMeta({
    title: 'Components/ClientApprovalScreen',
    component: ClientApprovalScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      client: '스터디 플래너',
      grants: ['내 이메일 주소와 이름 보기'],
      onaccept: fn(),
      ondeny: fn()
    }
  });
</script>

<Story name="로그인만 요청" exportName="SignInOnly" />

<Story
  name="로그인 상태 유지도 요청"
  exportName="StaySignedIn"
  args={{
    grants: ['내 이메일 주소와 이름 보기', '다시 로그인하지 않아도 로그인 상태 유지하기']
  }}
/>

<!-- 설명을 정하지 않은 권한은 이름을 그대로 보인다 -->
<Story
  name="설명 없는 권한"
  exportName="UnknownScope"
  args={{ grants: ['내 이메일 주소와 이름 보기', 'calendar.read'] }}
/>

<Story
  name="긴 서비스 이름"
  exportName="LongName"
  args={{ client: 'Weekly Planner for Study Groups and Teams International Edition' }}
/>

<Story name="보내는 중" exportName="Submitting" args={{ disabled: true }} />

<Story
  name="요청이 만료됨"
  exportName="Expired"
  args={{
    client: '',
    grants: [],
    notice: { text: '요청 시간이 지났습니다.\n처음부터 다시 시도해주세요', tone: 'error' }
  }}
/>
