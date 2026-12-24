<script module lang="ts">
  import { defineMeta } from '@storybook/sveltekit';
  import { fn } from 'storybook/test';
  import LogoutApprovalScreen from './LogoutApprovalScreen.svelte';

  // 로그아웃 승인 화면(/account/consent의 logout_challenge). 다른 앱이 모모밋 로그아웃을 요청했을 때 로그아웃할지 묻는다
  const { Story } = defineMeta({
    title: 'Components/LogoutApprovalScreen',
    component: LogoutApprovalScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      client: '일정 정리 도우미',
      onaccept: fn(),
      ondeny: fn()
    }
  });
</script>

<Story name="이름을 확인한 앱" exportName="Trusted" />

<!-- 확인되지 않은 앱은 주소의 호스트로 부른다 -->
<Story
  name="확인되지 않은 앱"
  exportName="Unverified"
  args={{
    client: 'planner-tools.example.net',
    unverified: true,
    declaredName: '일정 정리 도우미'
  }}
/>

<Story
  name="이름을 밝히지 않은 앱"
  exportName="NoDeclaredName"
  args={{ client: 'planner-tools.example.net', unverified: true }}
/>

<Story name="보내는 중" exportName="Submitting" args={{ disabled: true }} />

<Story
  name="요청을 읽지 못함"
  exportName="Invalid"
  args={{
    client: '',
    notice: {
      text: '이 화면에서는 로그아웃할 수 없으니, 모모밋 홈에서 다시 시도해 주세요.',
      tone: 'error'
    }
  }}
/>
