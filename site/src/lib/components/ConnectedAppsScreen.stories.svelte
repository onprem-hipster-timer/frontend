<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import type { ConnectedApp, Grant } from '#lib/account/steps.js';
  import ConnectedAppsScreen from './ConnectedAppsScreen.svelte';

  // approvalGrants가 내는 값. steps.ts는 SvelteKit 환경 값을 읽어 Storybook에서 가져올 수 없다
  const profile: Grant = { kind: 'profile', text: '내 이메일 주소와 이름 확인하기' };

  const read: Grant = { kind: 'read', text: '내 일정, 할 일, 약속을 보고 알려 주기' };

  const write: Grant = { kind: 'write', text: '내 일정, 할 일, 약속을 대신 적고 고쳐 주기' };

  const stay: Grant = { kind: 'stay', text: '다시 로그인하지 않아도 계속 도와주기' };

  // 이름을 확인한 도구. 일정, 할 일, 약속을 보고 수정한다
  const trusted: ConnectedApp = {
    clientId: 'https://planner.example.com/oauth/client.json',
    name: '스터디 플래너 AI',
    unverified: false,
    declaredName: '',
    grants: [read, write, stay],
    date: '2026. 12. 5.'
  };

  // 확인되지 않은 도구. 일정, 할 일, 약속을 보기만 한다
  const untrusted: ConnectedApp = {
    clientId: 'https://tool.example.net/oauth/client.json',
    name: 'tool.example.net',
    unverified: true,
    declaredName: '일정 정리 도우미',
    grants: [read, stay],
    date: '2026. 12. 3.'
  };

  // 운영자가 등록한 서비스
  const partner: ConnectedApp = {
    clientId: 'partner-app',
    name: '캠퍼스 시간표',
    unverified: false,
    declaredName: '',
    grants: [profile, stay],
    date: '2026. 11. 20.'
  };

  // 연결된 앱(/account/connected-apps). 내 계정으로 로그인한 앱을 보이고 연결을 끊는다
  const { Story } = defineMeta({
    title: 'Components/ConnectedAppsScreen',
    component: ConnectedAppsScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      apps: [trusted, untrusted, partner],
      ondisconnect: fn(),
      onretry: fn()
    }
  });
</script>

<Story name="목록" exportName="List" />

<!-- 앱의 설정에서 열었다 -->
<Story
  name="앱으로 돌아갈 주소"
  exportName="WithReturn"
  args={{ returnHref: 'https://mo.momeet.date/#/mypage' }}
/>

<Story name="빈 목록" exportName="Empty" args={{ apps: [] }} />

<Story
  name="이름을 밝히지 않은 확인되지 않은 앱"
  exportName="UntrustedWithoutName"
  args={{ apps: [{ ...untrusted, declaredName: '' }] }}
/>

<Story
  name="끊었다고 알림"
  exportName="Disconnected"
  args={{
    apps: [trusted, partner],
    notice: {
      text: 'tool.example.net 연결을 끊었어요.\n몇 분 동안은 끊기 전처럼 동작할 수 있어요.',
      tone: 'info'
    }
  }}
/>

<Story
  name="끊지 못함"
  exportName="DisconnectFailed"
  args={{ notice: { text: '오류가 발생했습니다. 잠시 후 다시 시도해주세요', tone: 'error' } }}
/>

<Story
  name="목록을 읽지 못함"
  exportName="LoadFailed"
  args={{
    apps: null,
    notice: { text: '오류가 발생했습니다. 잠시 후 다시 시도해주세요', tone: 'error' }
  }}
/>
