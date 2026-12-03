<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { createRawSnippet } from 'svelte';
  import { fn } from 'storybook/test';
  import GuestLoginScreen from './GuestLoginScreen.svelte';

  // 게스트로 참여하는 화면. 게스트를 받는 모임에서 시작한 로그인의 '게스트로 참여'를 누르면 나온다.
  // 사람 확인 상자는 Cloudflare가 그리므로 여기서는 그 자리만 보인다(실제 상자는 TurnstileBox)
  const turnstileBox = createRawSnippet(() => ({
    render: () =>
      '<div class="flex h-[65px] items-center justify-center rounded-md border border-dashed text-sm text-muted-foreground">Cloudflare 확인 상자</div>'
  }));

  const { Story } = defineMeta({
    title: 'Components/GuestLoginScreen',
    component: GuestLoginScreen,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' },
    args: {
      name: '',
      password: '',
      turnstileBox,
      onnameblur: fn(),
      onsubmit: fn(),
      onlogin: fn()
    }
  });
</script>

<Story name="처음 열었을 때" exportName="Empty" />

<!-- 닉네임 칸을 벗어나면 그 닉네임을 찾는다. 처음 쓰는 닉네임이면 비밀번호를 잊으면 안 된다고 알린다 -->
<Story
  name="처음 쓰는 닉네임"
  exportName="NewName"
  args={{ name: '민수', password: '1234', kind: 'new' }}
/>

<Story
  name="이미 참여한 닉네임"
  exportName="KnownName"
  args={{ name: '민수', password: '1234', kind: 'known' }}
/>

<Story
  name="닉네임을 비움"
  exportName="NameEmpty"
  args={{ nameErrors: ['닉네임을 입력해 주세요'] }}
/>

<Story
  name="닉네임에 쓸 수 없는 글자"
  exportName="NameInvalid"
  args={{ name: '민수​', password: '1234', message: '닉네임에 쓸 수 없는 글자가 있습니다' }}
/>

<Story
  name="새 비밀번호가 짧음"
  exportName="PasswordTooShort"
  args={{
    name: '민수',
    password: '12',
    kind: 'new',
    passwordErrors: ['비밀번호는 4글자 이상이어야 해요']
  }}
/>

<Story
  name="비밀번호가 틀림"
  exportName="WrongPassword"
  args={{
    name: '민수',
    password: '4321',
    kind: 'known',
    passwordErrors: ['비밀번호가 맞지 않습니다']
  }}
/>

<Story
  name="사람인지 확인하지 못함"
  exportName="VerificationFailed"
  args={{
    name: '민수',
    password: '1234',
    kind: 'new',
    message: '사람인지 확인하지 못했습니다. 다시 시도해 주세요'
  }}
/>

<Story
  name="지금 확인할 수 없음"
  exportName="VerificationUnavailable"
  args={{
    name: '민수',
    password: '1234',
    message: '지금은 확인할 수 없습니다. 잠시 뒤 다시 시도해 주세요'
  }}
/>

<Story
  name="게스트가 가득 참"
  exportName="Full"
  args={{
    name: '민수',
    password: '1234',
    kind: 'new',
    message: '이 모임은 게스트가 100명이라 더 들어올 수 없습니다'
  }}
/>

<!-- 모임 주인이 게스트 참여나 공개를 껐거나, 게스트 기간이 끝났다 -->
<Story
  name="지금 게스트를 받지 않음"
  exportName="Closed"
  args={{
    name: '민수',
    password: '1234',
    message: '지금은 이 모임에 게스트로 들어갈 수 없습니다'
  }}
/>

<Story
  name="들어가는 중"
  exportName="Submitting"
  args={{ name: '민수', password: '1234', kind: 'known', disabled: true }}
/>
