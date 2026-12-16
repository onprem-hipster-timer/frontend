<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import type { ClientIdMetadata } from '#lib/account/auth.js';
  import type { Grant, OptInGrant } from '#lib/account/steps.js';
  import ClientApprovalScreen from './ClientApprovalScreen.svelte';

  // 주소로 된 클라이언트(client_id가 https 주소인 앱. 일정을 다루는 외부 도구 등)의 기본값. 확인되지 않은 앱이다
  const tool: ClientIdMetadata = {
    trusted: false,
    client_id_host: 'planner-tools.example.net',
    declared_name: '일정 정리 도우미',
    redirect_host: 'planner-tools.example.net',
    loopback_redirect: false,
    new_domain: 'no',
    read_requested: true,
    write_requested: true
  };

  // consentGrants, urlClientGrants가 내는 값. steps.ts는 SvelteKit 환경 값을 읽어 Storybook에서 가져올 수 없다
  const profile: Grant = { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' };

  const read: Grant = { kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' };

  const stay: Grant = { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' };

  // optInGrant가 내는 값
  const visibility: OptInGrant = {
    kind: 'visibility',
    scope: 'mcp:visibility',
    text: '공개 범위를 대신 바꿔 주기',
    description: '켜면 이 앱이 일정, 할 일, 약속을 누구에게 보일지 바꿀 수 있어요.'
  };

  // 주소로 된 클라이언트의 이름과 할 일. 이 클라이언트의 토큰에는 계정의 이메일 주소와 이름이 들어가지 않아 profile을 넣지 않는다
  const toolArgs = (metadata: ClientIdMetadata, grants = [read, stay]) => ({
    client: metadata.trusted ? '일정 정리 도우미' : metadata.client_id_host,
    grants,
    metadata
  });

  // 클라이언트 승인 화면(/account/consent). 다른 서비스가 모모밋 계정으로 로그인하려 할 때 계속할지 묻는다
  const { Story } = defineMeta({
    title: 'Components/ClientApprovalScreen',
    component: ClientApprovalScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      client: '스터디 플래너',
      grants: [profile],
      onaccept: fn(),
      ondeny: fn()
    }
  });
</script>

<Story name="로그인만 요청" exportName="SignInOnly" />

<Story
  name="로그인 상태 유지도 요청"
  exportName="StaySignedIn"
  args={{ grants: [profile, stay] }}
/>

<!-- 설명을 정하지 않은 권한은 이름을 그대로 보인다 -->
<Story
  name="설명 없는 권한"
  exportName="UnknownScope"
  args={{ grants: [profile, { kind: 'scope', text: 'calendar.read' }] }}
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

<Story
  name="이름을 확인한 도구"
  exportName="TrustedTool"
  args={toolArgs({ ...tool, trusted: true })}
/>

<Story name="확인되지 않은 도구" exportName="UnverifiedTool" args={toolArgs(tool)} />

<!-- 이 기기에서 실행한 도구(데스크톱 앱 등)가 결과를 받는다 -->
<Story
  name="이 기기의 도구"
  exportName="LoopbackTool"
  args={toolArgs({ ...tool, redirect_host: 'localhost', loopback_redirect: true })}
/>

<Story
  name="최근 등록된 도메인의 도구"
  exportName="NewDomainTool"
  args={toolArgs({ ...tool, new_domain: 'yes' })}
/>

<Story
  name="확인할 점이 모두 있는 도구"
  exportName="AllCautionsTool"
  args={toolArgs({
    ...tool,
    redirect_host: 'localhost',
    loopback_redirect: true,
    new_domain: 'yes'
  })}
/>

<Story
  name="일정 보기만 요청한 도구"
  exportName="ReadOnlyTool"
  args={toolArgs({ ...tool, write_requested: false }, [read])}
/>

<Story
  name="일정 수정을 켠 도구"
  exportName="WriteOnTool"
  args={{ ...toolArgs(tool), write: true }}
/>

<!-- 일정 보기를 요청하지 않았으면 수정하는 권한을 켜야 계속할 수 있다 -->
<Story
  name="일정 수정만 요청한 도구"
  exportName="WriteOnlyTool"
  args={toolArgs({ ...tool, read_requested: false }, [stay])}
/>

<!-- 하나씩 켜는 권한은 수정하는 권한과 같은 모양의 스위치로 둔다 -->
<Story
  name="공개 범위 바꾸기를 요청한 도구"
  exportName="VisibilityTool"
  args={{
    ...toolArgs({ ...tool, write_requested: false, opt_in_requested: [visibility.scope] }),
    optIns: [visibility]
  }}
/>

<Story
  name="수정과 공개 범위 바꾸기를 요청한 도구"
  exportName="WriteAndVisibilityTool"
  args={{
    ...toolArgs({ ...tool, opt_in_requested: [visibility.scope] }),
    optIns: [visibility]
  }}
/>

<!-- 일정 보기를 요청하지 않았으면 하나 이상 켜야 계속할 수 있다 -->
<Story
  name="공개 범위 바꾸기만 요청한 도구"
  exportName="VisibilityOnlyTool"
  args={{
    ...toolArgs(
      {
        ...tool,
        read_requested: false,
        write_requested: false,
        opt_in_requested: [visibility.scope]
      },
      []
    ),
    optIns: [visibility]
  }}
/>

<Story
  name="보기 없이 수정과 공개 범위 바꾸기를 요청한 도구"
  exportName="WriteAndVisibilityWithoutReadTool"
  args={{
    ...toolArgs({ ...tool, read_requested: false, opt_in_requested: [visibility.scope] }, [stay]),
    optIns: [visibility]
  }}
/>

<!-- 설명을 정하지 않은 하나씩 켜는 권한은 이름만 보인다 -->
<Story
  name="설명 없는 켜는 권한을 요청한 도구"
  exportName="UnknownOptInTool"
  args={{
    ...toolArgs({ ...tool, write_requested: false, opt_in_requested: ['mcp:export'] }),
    optIns: [{ kind: 'scope', scope: 'mcp:export', text: 'mcp:export', description: '' }]
  }}
/>
